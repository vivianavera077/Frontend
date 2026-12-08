import 'package:flutter/foundation.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/wardrobe/data/color_normalizer.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/data/photo_compressor.dart';
import 'package:stylemate/features/wardrobe/data/photo_validator.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/models/subcategoria_catalog.dart';

/// Estados del formulario P14 (RF-204/205/206), anunciables en la interfaz.
enum RegisterState { form, validando, comprimiendo, guardando, exito, error }

/// MVVM de «Registrar prenda» y P14B (RF-204/205/206/207/209).
///
/// La foto ya está subida al confirmar cámara/galería: aquí solo se valida el
/// formulario, se preparan los bytes disponibles y se inserta la fila con la
/// `storagePath` recibida. El color se elige manualmente (sin detección
/// automática); el UID siempre es el de la sesión inyectada.
class RegisterViewModel extends ChangeNotifier {
  RegisterViewModel({
    required this.garmentService,
    required this.uid,
    required this.photo,
    this.photoBytes,
    this.validator,
    this.compressor,
    this.photoBytesLoader,
    this.uploadedInThisFlow = false,
    this.garment,
    this.onMutated,
  }) : _form = garment == null
           ? GarmentFormState(photo: photo)
           : GarmentFormState.fromGarment(garment);

  /// P16 (RF-210): reutiliza el mismo ViewModel con la prenda existente. La
  /// foto actual se envuelve como [PreparedPhoto] solo para la vista previa;
  /// no se vuelve a subir ni se registra una prenda nueva.
  factory RegisterViewModel.forEdit({
    required GarmentService garmentService,
    required String uid,
    required Garment garment,
    PhotoCompressor? compressor,
    VoidCallback? onMutated,
  }) {
    return RegisterViewModel(
      garmentService: garmentService,
      uid: uid,
      onMutated: onMutated,
      photo: PreparedPhoto(
        localPath: '',
        storagePath: garment.photoPath,
        signedUrl: garment.photoUrl ?? '',
      ),
      garment: garment,
      compressor: compressor,
    );
  }

  /// Presente solo en modo edición (P16); `null` en registro (P14B).
  final Garment? garment;

  /// TASK-016: se invoca solo tras un INSERT/UPDATE confirmado para marcar el
  /// inventario compartido como desactualizado. Opcional para pruebas.
  final VoidCallback? onMutated;

  final GarmentService garmentService;
  final String uid;
  final PreparedPhoto photo;
  final Uint8List? photoBytes;
  final PhotoValidator? validator;
  final PhotoCompressor? compressor;

  /// En Android la subida es por ruta y `photoBytes` puede ser nulo; esta
  /// función lee una copia de los bytes comprimidos sin modificar el archivo.
  final Future<Uint8List> Function()? photoBytesLoader;

  /// Solo cuando la foto se subió en este mismo flujo se permite compensar
  /// borrándola. Las fotos pendientes reutilizadas NUNCA se borran aquí.
  final bool uploadedInThisFlow;

  GarmentFormState _form;
  RegisterState _status = RegisterState.form;
  String? _errorMessage;
  Garment? _registered;
  Uint8List? _preparedBytes;
  bool _rollbackFailed = false;
  bool _orphanCleanupPending = false;
  bool _disposed = false;

  /// Foto nueva ya subida con `_objectPath` desde cámara/galería. En edición,
  /// reemplaza la actual solo si el UPDATE de metadatos termina con éxito.
  PreparedPhoto? _newPhoto;

  String? _customColorError;

  GarmentFormState get form => _form;
  RegisterState get status => _status;
  String? get errorMessage => _errorMessage;
  Garment? get registeredGarment => _registered;
  Uint8List? get preparedBytes => _preparedBytes;
  bool get rollbackFailed => _rollbackFailed;
  bool get orphanCleanupPending => _orphanCleanupPending;
  bool get isEditing => garment != null;

  /// Foto que debe verse en la vista previa: la nueva si se eligió; si no, la
  /// original de la prenda (o la pendiente en registro).
  PreparedPhoto get previewPhoto => _newPhoto ?? form.photo;
  PreparedPhoto? get newPhoto => _newPhoto;

  bool get isBusy =>
      _status == RegisterState.validando ||
      _status == RegisterState.comprimiendo ||
      _status == RegisterState.guardando;

  /// Error breve del color escrito a mano; `null` cuando no hay nada que
  /// mostrar. La interfaz solo lo dibuja bajo el campo «Otro color».
  String? get customColorError => _customColorError;

  void _emit() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void setCategoria(String value) {
    if (isBusy) {
      return;
    }
    _form = _form.copyWith(categoria: value);
    _emit();
  }

  void setSubcategoria(String? value) {
    if (isBusy) {
      return;
    }
    final id = value == null || value.trim().isEmpty
        ? null
        : SubcategoriaCatalog.canonico(value);
    _form = _form.copyWith(subcategoria: id);
    _emit();
  }

  /// TASK-143: alterna un accesorio dentro del valor múltiple guardado como IDs
  /// canónicos separados por coma en la misma columna.
  void alternarSubcategoria(String id) {
    if (isBusy) {
      return;
    }
    final actuales = SubcategoriaCatalog.separar(_form.subcategoria);
    final canonico = SubcategoriaCatalog.canonico(id);
    final siguientes = actuales.contains(canonico)
        ? actuales.where((valor) => valor != canonico).toList()
        : <String>[...actuales, canonico];
    _form = _form.copyWith(
      subcategoria: siguientes.isEmpty
          ? null
          : SubcategoriaCatalog.unir(siguientes),
    );
    _emit();
  }

  /// TASK-143: el cabello es una sola pieza. Si ya hay una opción de cabello se
  /// quita; si no, se conserva el ID histórico existente o se guarda el valor
  /// general `cabello`.
  void alternarCabello() {
    if (isBusy) {
      return;
    }
    final actuales = SubcategoriaCatalog.separar(_form.subcategoria);
    final hayCabello = actuales.any(SubcategoriaCatalog.esCabello);
    final resto = actuales
        .where((valor) => !SubcategoriaCatalog.esCabello(valor))
        .toList();
    final siguientes = hayCabello
        ? resto
        : <String>[...resto, SubcategoriaCatalog.grupoCabello];
    _form = _form.copyWith(
      subcategoria: siguientes.isEmpty
          ? null
          : SubcategoriaCatalog.unir(siguientes),
    );
    _emit();
  }

  void setNombreEtiqueta(String value) {
    if (isBusy) {
      return;
    }
    _form = _form.copyWith(nombreEtiqueta: value);
    _emit();
  }

  void setColor(String value) {
    if (isBusy) {
      return;
    }
    _customColorError = null;
    _form = _form.copyWith(color: value);
    _emit();
  }

  /// Elige o limpia el ID de la paleta de 11. Elegirlo equivale a confirmar:
  /// `color` toma el nombre legible del catálogo y `colorId`, su ID estable.
  void setColorId(String? value) {
    if (isBusy) {
      return;
    }
    final valid =
        value != null && ProfilePreferenceCatalog.colorIds.contains(value);
    _customColorError = null;
    _form = _form.copyWith(
      colorId: valid ? value : null,
      color: valid
          ? (ProfilePreferenceCatalog.colorLabels[value] ?? value)
          : '',
    );
    _emit();
  }

  /// Acepta un color escrito a mano. `color` conserva el nombre exacto y
  /// `colorId` guarda el slug determinista. inválido → no toca el formulario.
  void setCustomColor(String nombre) {
    if (isBusy) {
      return;
    }
    final error = validarColorPersonalizado(nombre);
    if (error != null) {
      _customColorError = error;
      _emit();
      return;
    }
    final text = nombre.trim();
    _customColorError = null;
    _form = _form.copyWith(color: text, colorId: slugColor(text));
    _emit();
  }

  /// Acepta cualquier texto no vacío como color libre (TASK-152).
  ///
  /// Conserva el nombre exacto y su slug, igual que la paleta deja `color` y
  /// `colorId` coherentes. Se usa cuando el texto no pasa la captura guiada
  /// pero la usuaria lo confirmó: nunca se pierde lo escrito.
  void setColorLibre(String nombre) {
    if (isBusy) {
      return;
    }
    final text = nombre.trim();
    if (text.isEmpty) {
      return;
    }
    _customColorError = null;
    _form = _form.copyWith(color: text, colorId: slugColor(text));
    _emit();
  }

  /// Quita el color elegido (paleta o personalizado) sin tocar la foto.
  void limpiarColor() {
    if (isBusy) {
      return;
    }
    _customColorError = null;
    _form = _form.copyWith(color: '', colorId: null);
    _emit();
  }

  /// Compatibilidad con la llamada antigua de un solo estilo.
  void setEstilo(String value) {
    if (isBusy) {
      return;
    }
    final valid = ProfilePreferenceCatalog.estiloIds.contains(value);
    _form = _form.copyWith(estilo: valid ? value : '');
    _emit();
  }

  bool estiloSeleccionado(String id) => _form.estiloIds.contains(id);

  /// TASK-044: multi-estilo sin migración. `estilo` guarda los IDs válidos
  /// separados por coma (única columna real); el agente los recibe como lista.
  void toggleEstilo(String id) {
    if (isBusy || !ProfilePreferenceCatalog.estiloIds.contains(id)) {
      return;
    }
    final next = List<String>.from(_form.estiloIds);
    if (!next.remove(id)) {
      next.add(id);
    }
    _form = _form.copyWith(
      estilos: ProfilePreferenceCatalog.normalizeEstilos(next),
    );
    _emit();
  }

  void setMarca(String value) {
    if (isBusy) {
      return;
    }
    _form = _form.copyWith(marca: value);
    _emit();
  }

  void setClima(Set<String> values) {
    if (isBusy) {
      return;
    }
    _form = _form.copyWith(clima: values);
    _emit();
  }

  void toggleClima(String value) {
    final next = Set<String>.from(_form.clima);
    next.contains(value) ? next.remove(value) : next.add(value);
    setClima(next);
  }

  void setOcasiones(Set<String> values) {
    if (isBusy) {
      return;
    }
    _form = _form.copyWith(ocasiones: values);
    _emit();
  }

  void toggleOcasiones(String value) {
    final next = Set<String>.from(_form.ocasiones);
    next.contains(value) ? next.remove(value) : next.add(value);
    setOcasiones(next);
  }

  /// TASK-040: un chip canónico aparece seleccionado cuando el formulario
  /// conserva su ID o cualquiera de sus alias históricos de solo lectura.
  bool ocasionSeleccionada(String id) {
    final grupo = GarmentFormState.grupoOcasion(id);
    return _form.ocasiones.any(grupo.contains);
  }

  /// Alterna la ocasión canónica del catálogo 6.1. Al seleccionar se añade el
  /// ID oficial (sin borrar texto histórico); al deseleccionar se retiran sus
  /// equivalentes para no dejar un valor oculto duplicado.
  void toggleOcasionCanonica(String id) {
    if (isBusy || !GenerationOptions.esOcasionValida(id)) {
      return;
    }
    final grupo = GarmentFormState.grupoOcasion(id);
    final next = Set<String>.from(_form.ocasiones);
    final activa = next.any(grupo.contains);
    next.removeWhere(grupo.contains);
    if (!activa) {
      next.add(id);
    }
    setOcasiones(next);
  }

  void setFavorita(bool value) {
    if (isBusy) {
      return;
    }
    _form = _form.copyWith(esFavorita: value);
    _emit();
  }

  /// P16 «Cambiar foto»: la foto ya fue subida por cámara/galería con el
  /// `_objectPath` del servicio. Cambiarla no guarda por sí solo.
  void setNewPhoto(PreparedPhoto value) {
    if (isBusy || !isEditing) {
      return;
    }
    _newPhoto = value;
    _emit();
  }

  /// P16 «Conservar la foto actual»: descarta la nueva sin tocar Storage en
  /// este punto (la limpieza de huérfanos queda fuera de este lote).
  void clearNewPhoto() {
    if (isBusy || !isEditing) {
      return;
    }
    _newPhoto = null;
    _emit();
  }

  /// Ejecuta validar → comprimir → guardar. Devuelve `true` solo si hay fila
  /// y foto vinculadas. Nunca duplica una prenda ya guardada: el INSERT es
  /// atómico y el reintento solo se permite tras un fallo confirmado.
  Future<bool> save() async {
    if (isBusy) {
      return false;
    }
    _errorMessage = null;
    _rollbackFailed = false;
    _orphanCleanupPending = false;

    final formError = _form.validationError;
    if (formError != null) {
      _status = RegisterState.error;
      _errorMessage = formError;
      _emit();
      return false;
    }
    if (uid.isEmpty) {
      _status = RegisterState.error;
      _errorMessage = WardrobeMessages.noSession;
      _emit();
      return false;
    }
    if (isEditing) {
      return _saveEdit();
    }
    if (photo.storagePath.isEmpty) {
      _status = RegisterState.error;
      _errorMessage = WardrobeMessages.registerMissingPhoto;
      _emit();
      return false;
    }

    _status = RegisterState.validando;
    _emit();
    final bytes = photoBytes;
    final activeValidator = validator;
    if (bytes != null && activeValidator != null) {
      final result = activeValidator.validate(bytes);
      if (!result.isValid) {
        _status = RegisterState.error;
        _errorMessage = result.message ?? WardrobeMessages.unsupportedImage;
        _emit();
        return false;
      }
    }
    if (_disposed) {
      return false;
    }

    _status = RegisterState.comprimiendo;
    _emit();
    final activeCompressor = compressor;
    if (bytes != null && activeCompressor != null) {
      try {
        _preparedBytes = await activeCompressor.compress(
          bytes,
          extension: photo.extension,
        );
      } on PhotoCompressionException catch (error) {
        _fail(error.message);
        return false;
      } catch (_) {
        _fail(WardrobeMessages.compressionError);
        return false;
      }
    }
    if (_disposed) {
      return false;
    }

    _status = RegisterState.guardando;
    _emit();
    try {
      final created = await garmentService.insertGarment(
        uid: uid,
        photoPath: photo.storagePath,
        categoria: _form.categoria,
        color: _form.colorValue,
        estilo: _form.estiloValue,
        marca: _form.marcaValue,
        esFavorita: _form.esFavorita,
        nombreEtiqueta: _form.nombreEtiquetaValue,
        subcategoria: _form.subcategoria,
        clima: _form.climaValue,
        ocasiones: _form.ocasionesValue,
        colorId: _form.colorDominante,
      );
      if (_disposed) {
        return false;
      }
      if (created.id.isEmpty || created.photoPath.isEmpty) {
        _fail(WardrobeMessages.registerError);
        return false;
      }
      _registered = created;
      _status = RegisterState.exito;
      onMutated?.call();
      _emit();
      return true;
    } on GarmentServiceException catch (error) {
      await _rollbackIfNeeded();
      _fail(_withRollbackWarning(error.message));
      return false;
    } catch (_) {
      await _rollbackIfNeeded();
      _fail(_withRollbackWarning(WardrobeMessages.registerError));
      return false;
    }
  }

  /// P16 (RF-210): UPDATE de la misma fila por `id` + UID de sesión. Con foto
  /// nueva se vincula en el mismo UPDATE; solo con éxito se borra la anterior.
  /// Si el UPDATE falla, se borra la nueva por compensación y la original sigue
  /// intacta. Nunca hay INSERT, por lo que no se crean duplicados.
  Future<bool> _saveEdit() async {
    final current = garment!;
    final fields = <String, dynamic>{
      'categoria': _form.categoria,
      'color': _form.colorValue,
      // RF-210: `garments` solo tiene `estilo`. Los IDs van separados por
      // coma; enviar `estilos` rompe el UPDATE porque esa columna no existe.
      'estilo': _form.estiloValue,
      'marca': _form.marcaValue,
      'es_favorita': _form.esFavorita,
      'nombre_etiqueta': _form.nombreEtiquetaValue,
      'subcategoria': _form.subcategoria,
      'clima': _form.climaValue,
      'ocasiones': _form.ocasionesValue,
      'color_dominante': _form.colorDominante,
    };
    final incoming = _newPhoto;
    final photoChanged =
        incoming != null &&
        incoming.storagePath.isNotEmpty &&
        incoming.storagePath != current.photoPath;
    if (photoChanged) {
      fields['photo_path'] = incoming.storagePath;
    }

    _status = RegisterState.guardando;
    _emit();
    try {
      final updated = await garmentService.updateGarment(
        uid: uid,
        id: current.id,
        campos: fields,
      );
      if (_disposed) {
        return false;
      }
      if (photoChanged && current.photoPath.isNotEmpty) {
        try {
          await garmentService.removeStoredPhoto(current.photoPath);
        } catch (_) {
          // Conservamos fila y foto nueva; se reporta el huérfano.
          _orphanCleanupPending = true;
        }
      }
      _registered = updated.copyWith(
        photoPath: photoChanged ? incoming.storagePath : updated.photoPath,
        photoUrl: photoChanged
            ? incoming.signedUrl
            : updated.photoUrl ?? current.photoUrl,
      );
      _status = RegisterState.exito;
      onMutated?.call();
      _emit();
      return true;
    } on GarmentServiceException catch (error) {
      await _rollbackPhotoIfNeeded(photoChanged ? incoming.storagePath : null);
      _fail(_editWarningWith(error.message));
      return false;
    } catch (_) {
      await _rollbackPhotoIfNeeded(photoChanged ? incoming.storagePath : null);
      _fail(_editWarningWith(WardrobeMessages.editError));
      return false;
    }
  }

  Future<void> _rollbackPhotoIfNeeded(String? path) async {
    if (path == null || path.isEmpty) {
      return;
    }
    try {
      await garmentService.removeStoredPhoto(path);
    } catch (_) {
      _rollbackFailed = true;
    }
  }

  String _editWarningWith(String message) {
    final buffer = StringBuffer(message);
    if (_rollbackFailed) {
      buffer.write(' ${WardrobeMessages.rollbackError}');
    }
    if (_orphanCleanupPending) {
      buffer.write(
        ' No pudimos limpiar la foto anterior; quedó pendiente de '
        'limpieza manual.',
      );
    }
    return buffer.toString();
  }

  Future<void> _rollbackIfNeeded() async {
    if (!uploadedInThisFlow) {
      // Foto pendiente reutilizada: no se subió aquí, no se toca.
      return;
    }
    try {
      await garmentService.removeStoredPhoto(photo.storagePath);
    } catch (_) {
      // Se registra la ruta implicada sin simular éxito; se informa abajo.
      _rollbackFailed = true;
    }
  }

  String _withRollbackWarning(String message) =>
      _rollbackFailed ? '$message ${WardrobeMessages.rollbackError}' : message;

  void _fail(String message) {
    if (_disposed) {
      return;
    }
    _errorMessage = message;
    _status = RegisterState.error;
    _emit();
  }

  /// Reintento idempotente: vuelve a ejecutar el mismo formulario y la misma
  /// ruta de Storage, sin duplicar una prenda confirmada.
  Future<bool> retry() => save();
}
