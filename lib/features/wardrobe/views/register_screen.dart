// P14B — Registrar prenda en una sola pantalla (RF-204/205/206/207/208/209)
// y P16 — Editar prenda existente (RF-210).
//
// TASK-125-FE: la misma ruta y el mismo [RegisterViewModel] presentan UNA
// pantalla con logo, foto, categoría manual, color manual y «Guardar», más la
// confirmación que aparece solo cuando el ViewModel publica
// `RegisterState.exito` tras un INSERT/UPDATE real. La edición muestra
// únicamente la foto y «Cambiar foto»: el resto del formulario no se ve.
//
// Estándar visual:
//  - Paleta institucional sobre StyleMateTheme; sin ThemeData global.
//  - Entrada directa, sin ventana emergente inicial ni selectores duplicados.
//  - Controles reales; logo oficial; sin indicador de pasos.
//  - Sin validaciones nuevas; categoría sigue siendo el único dato obligatorio.
//
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_app_bar.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/core/widgets/stylemate_change_button.dart';
import 'package:stylemate/core/widgets/stylemate_error_state.dart';
import 'package:stylemate/core/widgets/stylemate_loading.dart';
import 'package:stylemate/features/auth/widgets/auth_card.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/wardrobe/data/background_removal.dart';
import 'package:stylemate/features/wardrobe/data/native_cutout_remover.dart';
import 'package:stylemate/features/wardrobe/data/native_file_stub.dart'
    if (dart.library.io) 'package:stylemate/features/wardrobe/data/native_file_io.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/models/subcategoria_catalog.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart'
    show PendingPhoto, PendingPhotoStore;
import 'package:stylemate/features/wardrobe/views/register/register_motifs.dart';
import 'package:stylemate/features/wardrobe/views/register/register_parts.dart';
import 'package:stylemate/features/wardrobe/widgets/garment_color_view.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

/// P14B / P16: pantalla única de registro con confirmación.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.viewModel,
    this.onRegistrarOtra,
    this.picker,
    this.backgroundRemover = const NativeCutoutRemover(),
    this.backgroundRemoval = const LocalBackgroundRemoval(),
  });

  final RegisterViewModel viewModel;

  /// TASK-040: inyectable en pruebas de navegación. Sobrescribe el flujo
  //  predeterminado de «Añadir otra prenda».
  final VoidCallback? onRegistrarOtra;

  /// TASK-106: cámara/galería nativas con solicitud de permiso. Inyectable en
  /// pruebas; en la app se pasa la implementación del dispositivo.
  final PhotoPickerPort? picker;

  /// TASK-125: recorte de fondo nativo (ML Kit) al elegir/tomar foto.
  /// Inyectable en pruebas.
  final BackgroundRemover backgroundRemover;

  /// TASK-133: respaldo local (segmentación por color) cuando el recorte
  /// nativo no entrega imagen. Inyectable en pruebas.
  final BackgroundRemovalPort backgroundRemoval;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _customColor = TextEditingController();
  final ScrollController _scroll = ScrollController();
  bool _editandoColor = false;
  bool _mostrandoColorPersonalizado = false;

  /// Mensaje local cuando el color escrito no se reconoce.
  String? _errorColorManual;

  /// Intento de guardar sin categoría: el formulario se conserva y se señala
  /// la sección obligatoria en lugar de reemplazarlo por un error genérico.
  bool _intentoGuardarSinCategoria = false;

  /// Ancla de «Categoría de la prenda» para desplazar la vista hasta ella.
  final GlobalKey _seccionCategoria = GlobalKey();

  /// Ancla de la tarjeta de color confirmada para mantenerla a la vista.
  final GlobalKey _tarjetaColor = GlobalKey();

  /// Mientras se quita el fondo de la foto elegida.
  bool _procesandoFoto = false;

  /// Accesorios con chip directo. Son IDs existentes de
  /// [SubcategoriaCatalog]: no se crea ningún valor nuevo.
  static const List<String> _subtiposAccesorio = <String>[
    SubcategoriaCatalog.reloj,
    SubcategoriaCatalog.cadena,
    SubcategoriaCatalog.aretes,
    SubcategoriaCatalog.pulsera,
    SubcategoriaCatalog.cinturon,
  ];

  /// Subtipos que la interfaz representa con la opción general «Cabello».
  static const List<String> _subtiposCabello = <String>[
    SubcategoriaCatalog.vincha,
    SubcategoriaCatalog.lazo,
    SubcategoriaCatalog.mono,
    SubcategoriaCatalog.pinza,
    SubcategoriaCatalog.brocheCabello,
    SubcategoriaCatalog.coletero,
  ];

  @override
  void initState() {
    super.initState();
    final form = widget.viewModel.form;
    if (widget.viewModel.isEditing && form.colorId == null) {
      _customColor.text = form.color;
    }
    // TASK-044: el color es 100 % manual. No se invoca la detección automática.
  }

  @override
  void dispose() {
    _customColor.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Elegir un chip de la paleta descarta el texto personalizado pendiente y
  /// cierra el editor manual.
  void _selectPaletteColor(String? id) {
    _customColor.clear();
    widget.viewModel.setColorId(id);
    if (!mounted) {
      return;
    }
    setState(() {
      _editandoColor = false;
      _mostrandoColorPersonalizado = false;
      _errorColorManual = null;
    });
    _mostrarTarjetaColor();
  }

  /// Cierra el teclado y deja a la vista la tarjeta del color confirmado.
  ///
  /// El color ya está en el formulario; esto solo evita que el teclado o el
  /// desplazamiento oculten la confirmación en el celular.
  void _mostrarTarjetaColor() {
    FocusScope.of(context).unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final contexto = _tarjetaColor.currentContext;
      if (!mounted || contexto == null) {
        return;
      }
      Scrollable.ensureVisible(
        contexto,
        alignment: 0.2,
        duration: StyleMateTheme.motionStandard,
        curve: Curves.easeOut,
      );
    });
  }

  /// Cierra el editor manual sin borrar el texto escrito: si el mismo gesto
  /// dispara dos veces (acción del teclado y botón), la segunda invocación
  /// sigue viendo el color y es idempotente. El texto se limpia al abrir de
  /// nuevo el editor.
  void _cerrarEditorManual() {
    if (!mounted) {
      return;
    }
    setState(() {
      _mostrandoColorPersonalizado = false;
      _editandoColor = false;
      _errorColorManual = null;
    });
  }

  /// ID de catálogo cuyo nombre visible coincide con [nombre], si existe.
  static String? _idPaletaDe(String nombre) {
    final buscado = normalizarNombreColor(nombre);
    if (buscado.isEmpty) {
      return null;
    }
    for (final entrada in ProfilePreferenceCatalog.colorLabels.entries) {
      if (normalizarNombreColor(entrada.value) == buscado) {
        return entrada.key;
      }
    }
    return null;
  }

  /// «Agregar color» acepta cualquier texto no vacío.
  ///
  /// Si coincide con la paleta se guarda su ID estable; si es un HEX se usa
  /// solo para calcular la muestra y se guarda un nombre legible; cualquier
  /// otro nombre («verde agua», «vino», «12345») se conserva tal cual. Nunca
  /// se muestra el código HEX.
  ///
  /// Es idempotente: una segunda invocación del mismo gesto (teclado + botón)
  /// no hace nada porque el editor ya se cerró. [valorEnviado] es el texto que
  /// entrega la acción «Listo» del teclado.
  void _applyCustomColor([String? valorEnviado]) {
    if (!_mostrandoColorPersonalizado) {
      return;
    }
    final enviado = (valorEnviado ?? '').trim();
    final texto = enviado.isNotEmpty ? enviado : _customColor.text.trim();
    if (texto.isEmpty) {
      setState(() => _errorColorManual = 'Escribe un color para agregarlo');
      return;
    }
    final muestra = muestraColorPrenda(texto);
    final visible = nombreColorVisible(texto);
    final nombre = visible.isEmpty ? nombreColorAproximado(muestra) : visible;
    final idPaleta = _idPaletaDe(nombre);
    if (idPaleta != null) {
      _selectPaletteColor(idPaleta);
      return;
    }
    widget.viewModel.setCustomColor(nombre);
    if (widget.viewModel.customColorError != null) {
      // El ViewModel limita longitud o exige letras; esta pantalla acepta
      // todo texto no vacío, así que se conserva con su slug coherente.
      widget.viewModel.setColorLibre(nombre);
    }
    if (widget.viewModel.form.color.trim().isEmpty) {
      // No se confirmó (p. ej. el ViewModel está ocupado): se conserva el
      // texto y el editor abierto para reintentar, sin rebotar.
      setState(
        () => _errorColorManual =
            'No se pudo agregar el color. Inténtalo de nuevo.',
      );
      return;
    }
    _cerrarEditorManual();
    _mostrarTarjetaColor();
  }

  Future<void> _save() async {
    final vm = widget.viewModel;
    // La categoría es obligatoria: se bloquea aquí, conservando el formulario
    // y guiando a la sección. El ViewModel mantiene su validación como última
    // barrera antes de cualquier INSERT/UPDATE.
    if (vm.form.categoria.trim().isEmpty) {
      setState(() => _intentoGuardarSinCategoria = true);
      _desplazarACategoria();
      return;
    }
    setState(() => _intentoGuardarSinCategoria = false);
    final guardado = await vm.save();
    if (guardado && !vm.isEditing) {
      // La foto ya es una prenda registrada: deja de ser borrador pendiente.
      await const PendingPhotoStore().remove(vm.photo.storagePath);
    }
  }

  /// Lleva la vista a la categoría sin perder nada de lo ya escrito.
  void _desplazarACategoria() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final contexto = _seccionCategoria.currentContext;
      if (!mounted || contexto == null) {
        return;
      }
      Scrollable.ensureVisible(
        contexto,
        alignment: 0.1,
        duration: StyleMateTheme.motionStandard,
        curve: Curves.easeOut,
      );
    });
  }

  /// Sale con `true`: el armario recarga `listMine` y retira la foto vinculada
  /// de pendientes.
  void _finish() => Navigator.of(context).pop<bool>(true);

  void _cancel() => Navigator.of(context).pop<bool>(false);

  /// P16 «Cambiar foto»: abre cámara o galería nativas (con permiso) y vincula
  /// la nueva foto solo al guardar cambios.
  Future<void> _changePhoto() async {
    final accion = await _mostrarEleccionFuenteFoto();
    if (accion == null || !mounted) return;
    final prepared = await _fotoNativa(accion == WardrobeRoutes.camera);
    if (prepared != null && mounted) {
      widget.viewModel.setNewPhoto(prepared);
    }
  }

  /// TASK-106/108: abre directamente la cámara o la galería del dispositivo
  /// con solicitud de permiso y sube la foto elegida a Storage.
  ///
  /// TASK-125: antes de subir se intenta el recorte de fondo conservador. Si
  /// el recorte no es seguro (o falla), se sube la foto original sin romper el
  /// flujo; la categoría nunca se infiere de la imagen.
  Future<PreparedPhoto?> _fotoNativa(bool esCamara) async {
    final picker = widget.picker ?? DevicePhotoPicker();
    final permiso = esCamara
        ? await picker.requestCameraPermission()
        : await picker.requestGalleryPermission();
    if (!mounted) return null;
    if (permiso != PhotoPermission.granted) {
      _avisarPermiso(permiso, esCamara: esCamara, picker: picker);
      return null;
    }
    final resultado = esCamara
        ? await picker.takePhoto()
        : await picker.pickFromGallery();
    if (!mounted) return null;
    if (resultado.status != PhotoPickStatus.picked ||
        resultado.localPath == null ||
        resultado.extension == null) {
      _avisarResultado(resultado);
      return null;
    }
    var extension = resultado.extension!;
    var bytes = resultado.bytes;
    Uint8List? recortada;
    var recorteFallido = false;
    setState(() => _procesandoFoto = true);
    try {
      recortada = await _recortarFondo(resultado.localPath!);
      // TASK-133: el recorte nativo no está disponible, no pudo descargar
      // el modelo, no detectó sujeto o falló. Se intenta el respaldo local
      // sobre los bytes reales de la foto antes de conservar el original.
      recortada ??= await _recortarFondoLocal(
        resultado.localPath!,
        resultado.bytes,
      );
      recorteFallido = recortada == null;
    } finally {
      if (mounted) {
        setState(() => _procesandoFoto = false);
      }
    }
    if (recorteFallido && mounted) {
      _avisarFondoOriginal();
    }
    if (recortada != null) {
      bytes = recortada;
      extension = extensionTrasRecorte(resultado.extension!, recortada);
      if (!kIsWeb) {
        try {
          await writeFileBytes(resultado.localPath!, recortada);
        } catch (_) {
          // Sin escritura no se puede subir el PNG por ruta: se conserva la
          // foto original ya comprimida, con su extensión real.
          extension = resultado.extension!;
          bytes = resultado.bytes;
        }
      }
    }
    try {
      final servicio = widget.viewModel.garmentService;
      final uid = widget.viewModel.uid;
      final localPath = resultado.localPath!;
      final preparada = kIsWeb && bytes != null
          ? await servicio.storePhotoBytes(
              uid: uid,
              localPath: localPath,
              extension: extension,
              bytes: bytes,
            )
          : await servicio.storePhoto(
              uid: uid,
              localPath: localPath,
              extension: extension,
            );
      await _recordarPendiente(preparada);
      return preparada;
    } on GarmentServiceException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
      return null;
    }
  }

  /// TASK-141: recuerda la foto recién subida como borrador persistente hasta
  /// que la prenda se registre o se descarte desde Mi armario.
  Future<void> _recordarPendiente(PreparedPhoto foto) async {
    if (widget.viewModel.isEditing || foto.storagePath.isEmpty) {
      return;
    }
    await const PendingPhotoStore().add(
      PendingPhoto(
        storagePath: foto.storagePath,
        signedUrl: foto.signedUrl,
        localPath: foto.localPath,
      ),
    );
  }

  /// Recorte de fondo on-device. Cualquier fallo devuelve `null` y deja la
  /// foto como estaba; no se muestra error porque es una mejora opcional.
  Future<Uint8List?> _recortarFondo(String imagePath) async {
    try {
      return await widget.backgroundRemover.remove(imagePath);
    } catch (_) {
      return null;
    }
  }

  /// TASK-133: respaldo local cuando el recorte nativo no entrega imagen.
  ///
  /// Usa los bytes reales de la foto elegida; si el picker no los trae, lee la
  /// copia temporal en nativo (en Web no hay `dart:io`). Nunca lanza: una
  /// segmentación no fiable devuelve `null` y se conserva el original.
  Future<Uint8List?> _recortarFondoLocal(
    String imagePath,
    Uint8List? bytes,
  ) async {
    try {
      var entrada = bytes;
      if (entrada == null || entrada.isEmpty) {
        if (kIsWeb) {
          return null;
        }
        entrada = await readFileBytes(imagePath);
      }
      final resultado = await widget.backgroundRemoval.remove(entrada);
      if (resultado == null || !resultado.esConfiable) {
        // Segmentación fuera de rango: no se sustituye la foto por un
        // recorte dudoso.
        return null;
      }
      return resultado.bytes;
    } catch (_) {
      return null;
    }
  }

  /// Aviso discreto: no se pudo recortar el fondo y la foto se conserva tal
  /// cual. El registro continúa normalmente.
  void _avisarFondoOriginal() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('No se pudo quitar el fondo; se guardó la foto original'),
      ),
    );
  }

  /// Registro: sustituye la ruta por un formulario limpio con la nueva foto.
  Future<void> _elegirFotoInicial(String ruta) async {
    final prepared = await _fotoNativa(ruta == WardrobeRoutes.camera);
    if (prepared == null || !mounted) return;
    await Navigator.of(context)
        .pushReplacementNamed(WardrobeRoutes.register, arguments: prepared);
  }

  void _avisarPermiso(
    PhotoPermission permiso, {
    required bool esCamara,
    required PhotoPickerPort picker,
  }) {
    final fuente = esCamara ? 'cámara' : 'galería';
    final messenger = ScaffoldMessenger.of(context);
    if (permiso == PhotoPermission.permanentlyDenied) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'El permiso de $fuente está bloqueado. Ábrelo desde Ajustes.',
          ),
          action: SnackBarAction(
            label: 'Ajustes',
            onPressed: picker.openSettings,
          ),
        ),
      );
      return;
    }
    messenger.showSnackBar(
      SnackBar(content: Text('Necesitamos permiso para usar la $fuente.')),
    );
  }

  void _avisarResultado(PhotoPickResult resultado) {
    if (resultado.status == PhotoPickStatus.cancelled) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          resultado.message ?? 'No se pudo abrir la foto. Inténtalo de nuevo.',
        ),
      ),
    );
  }

  /// «Añadir otra prenda»: mismo destino que el «+» del armario
  /// (`WardrobeRoutes.register`), con formulario limpio.
  Future<void> _registrarOtraPrenda() async {
    final accion = widget.onRegistrarOtra;
    if (accion != null) {
      accion();
      return;
    }
    await Navigator.of(context).pushReplacementNamed(WardrobeRoutes.register);
  }

  /// Hoja de origen compartida: Cámara o Galería; sin selector duplicado.
  Future<String?> _mostrarEleccionFuenteFoto() async {
    return showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: StyleMateButton(
                      icon: Icons.photo_camera,
                      label: 'Cámara',
                      onPressed: () =>
                          Navigator.of(sheetContext).pop(WardrobeRoutes.camera),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StyleMateButton(
                      icon: Icons.photo_library,
                      label: 'Galería',
                      onPressed: () =>
                          Navigator.of(sheetContext)
                              .pop(WardrobeRoutes.gallery),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ctaGuardar(RegisterViewModel vm) => RegisterGradientButton(
    buttonKey: const ValueKey<String>('register-guardar'),
    label: 'Guardar',
    semanticLabel: vm.isBusy ? 'Cargando' : null,
    icon: Icons.checkroom,
    onPressed: vm.isBusy ? null : _save,
  );

  PreferredSizeWidget _buildAppBar(RegisterViewModel vm) {
    return StyleMateAppBar(
      title: vm.isEditing ? 'Editar prenda' : 'Registrar prenda',
      leading: Padding(
        padding: const EdgeInsetsDirectional.only(start: 8),
        child: IconButton(
          key: const ValueKey<String>('volver-registro'),
          tooltip: 'Volver',
          onPressed: _cancel,
          icon: const Icon(Icons.arrow_back),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Pantalla única de registro / edición
  // ---------------------------------------------------------------------------

  /// Registro: logo + «Mi armario / Añade una nueva prenda a tu closet», foto,
  /// categoría manual, color manual y «Guardar». Edición: la prenda, con foto,
  /// categoría y color editables, y el mismo «Guardar» al final del formulario.
  Widget _buildFormulario(RegisterViewModel vm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (!vm.isEditing) ...<Widget>[
          _buildCabecera(),
          const SizedBox(height: 24),
        ],
        _buildFotoProtagonista(vm),
        const SizedBox(height: 18),
        _buildCategoria(vm),
        if (vm.form.categoria == 'accesorios') ...<Widget>[
          const SizedBox(height: 18),
          _buildSubcategoriaAccesorios(vm),
        ],
        const SizedBox(height: 18),
        _buildColorCard(vm),
        // TASK-125: el CTA queda al final del contenido, con aire suficiente
        // para no aparecer pegado a la tarjeta de color al deslizar.
        const SizedBox(height: 44),
        _ctaGuardar(vm),
      ],
    );
  }

  /// Logo oficial arriba y, al lado, el nombre del espacio y su invitación.
  Widget _buildCabecera() {
    return Semantics(
      container: true,
      header: true,
      label: 'Mi armario. Añade una nueva prenda a tu closet.',
      child: Row(
        children: <Widget>[
          const StyleMateLogo(width: 104),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const <Widget>[
                Text(
                  'Mi armario',
                  softWrap: true,
                  style: TextStyle(
                    fontFamily: StyleMateTheme.kFontFamily,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: StyleMateTheme.contrast,
                    height: 1.15,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Añade una nueva prenda a tu closet',
                  softWrap: true,
                  style: TextStyle(
                    fontFamily: StyleMateTheme.kFontFamily,
                    fontSize: 14,
                    color: StyleMateTheme.muted,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFotoProtagonista(RegisterViewModel vm) {
    final editing = vm.isEditing;
    final hasNew = vm.newPhoto != null;
    final label = editing
        ? (hasNew ? 'Foto nueva seleccionada' : 'Foto actual de la prenda')
        : 'Vista previa de la foto elegida';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (editing) ...<Widget>[
          Text(
            hasNew ? 'Foto nueva' : 'Foto actual',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: StyleMateTheme.muted,
            ),
          ),
          const SizedBox(height: 6),
        ],
        RegisterPhotoFrame(
          photo: vm.previewPhoto,
          label: label,
          height: 260,
          fit: BoxFit.contain,
          showFrame: false,
        ),
        if (_procesandoFoto) ...<Widget>[
          const SizedBox(height: 8),
          const Row(
            children: <Widget>[
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Quitando fondo…',
                  style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        if (editing) ...<Widget>[
          StyleMateButton(
            key: const ValueKey<String>('edit-change-photo'),
            label: 'Cambiar foto',
            icon: Icons.photo_camera,
            onPressed: vm.isBusy ? null : _changePhoto,
          ),
          if (hasNew) ...<Widget>[
            const SizedBox(height: 4),
            TextButton(
              key: const ValueKey<String>('edit-keep-photo'),
              onPressed: vm.isBusy ? null : vm.clearNewPhoto,
              child: const Text('Conservar la foto actual'),
            ),
          ],
        ] else ...<Widget>[
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: StyleMateButton(
                  key: const ValueKey<String>('register-tomar-foto'),
                  icon: Icons.photo_camera,
                  label: 'Tomar foto',
                  onPressed: vm.isBusy
                      ? null
                      : () => _elegirFotoInicial(WardrobeRoutes.camera),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StyleMateButton(
                  key: const ValueKey<String>('register-galeria'),
                  icon: Icons.photo_library,
                  label: 'Galería',
                  onPressed: vm.isBusy
                      ? null
                      : () => _elegirFotoInicial(WardrobeRoutes.gallery),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildCategoria(RegisterViewModel vm) {
    final form = vm.form;
    final mostrarError =
        _intentoGuardarSinCategoria && form.categoria.trim().isEmpty;
    return Semantics(
      key: _seccionCategoria,
      container: true,
      label: 'Categoría obligatoria',
      child: RegisterSectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Categoría de la prenda',
              style: TextStyle(
                fontFamily: StyleMateTheme.kFontFamily,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              key: const ValueKey<String>('register-categoria'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: <Widget>[
                  for (final id in GarmentFormState.categorias)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: StyleMateCatalogChip(
                        key: ValueKey<String>('register-categoria-chip-$id'),
                        value: 'register-categoria-chip-$id',
                        label: GarmentFormState.etiqueta(id),
                        selected: form.categoria == id,
                        onSelected: (_) => vm.setCategoria(id),
                      ),
                    ),
                ],
              ),
            ),
            if (mostrarError) ...<Widget>[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(
                      Icons.error_outline,
                      size: 16,
                      color: StyleMateTheme.error,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        WardrobeMessages.categoryRequired,
                        key: const ValueKey<String>('register-categoria-error'),
                        style: const TextStyle(
                          fontFamily: StyleMateTheme.kFontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: StyleMateTheme.error,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 4),
            Semantics(
              label: 'Desliza para ver más categorías',
              child: Text(
                'Desliza para ver más categorías',
                style: const TextStyle(
                  fontSize: 12,
                  color: StyleMateTheme.muted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Selector manual del tipo de accesorio. Solo se muestra con la categoría
  /// «Accesorios». TASK-143: se pueden marcar VARIOS complementos a la vez
  /// (aretes + cadena + pulsera) y «Cabello» es una sola opción general que
  /// representa cualquier pieza de cabello, histórica o nueva.
  Widget _buildSubcategoriaAccesorios(RegisterViewModel vm) {
    final actuales = SubcategoriaCatalog.separar(vm.form.subcategoria).toSet();
    final esCabello = actuales.any(SubcategoriaCatalog.esCabello);
    final representados = <String>{
      ..._subtiposAccesorio,
      ..._subtiposCabello,
      SubcategoriaCatalog.otroAccesorio,
      SubcategoriaCatalog.grupoCabello,
    };
    // Valores históricos no representados por ningún chip se conservan
    // visibles para poder editarlos o quitarlos.
    final historicos = actuales.where((id) => !representados.contains(id));

    Widget chip(String id) => StyleMateCatalogChip(
      key: ValueKey<String>('register-subcategoria-chip-$id'),
      value: 'register-subcategoria-chip-$id',
      label: SubcategoriaCatalog.etiqueta(id),
      selected: actuales.contains(SubcategoriaCatalog.canonico(id)),
      onSelected: (_) => vm.alternarSubcategoria(id),
    );

    return Semantics(
      container: true,
      label: 'Subcategoría del accesorio, selección múltiple',
      child: RegisterSectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Subcategoría',
              style: TextStyle(
                fontFamily: StyleMateTheme.kFontFamily,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
            const SizedBox(height: 10),
            // Misma presentación horizontal que la categoría: fila de chips
            // desplazable, con la selección visible.
            SingleChildScrollView(
              key: const ValueKey<String>('register-subcategoria-accesorios'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: <Widget>[
                  for (final id in <String>[
                    ..._subtiposAccesorio,
                    ...historicos,
                  ])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: chip(id),
                    ),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: StyleMateCatalogChip(
                      key: const ValueKey<String>(
                        'register-subcategoria-grupo-cabello',
                      ),
                      value: 'register-subcategoria-grupo-cabello',
                      label: 'Cabello',
                      selected: esCabello,
                      onSelected: (_) => vm.alternarCabello(),
                    ),
                  ),
                  chip(SubcategoriaCatalog.otroAccesorio),
                ],
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Puedes marcar varios accesorios a la vez.',
              style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Color (oficial, 100 % manual)
  // ---------------------------------------------------------------------------

  Widget _buildColorCard(RegisterViewModel vm) {
    final chosenId = vm.form.colorId;
    final nombreVisible = nombreColorVisible(vm.form.color);
    final tieneColor = chosenId != null || vm.form.color.trim().isNotEmpty;
    final esPalette =
        chosenId != null &&
        ProfilePreferenceCatalog.colorIds.contains(chosenId);

    return Semantics(
      container: true,
      label: 'Color de la prenda, selección manual',
      child: AuthCard(
        key: const ValueKey<String>('register-color'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const SizedBox(height: 4),
            const Text(
              'Color de la prenda',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
            const SizedBox(height: 14),
            if (tieneColor &&
                !_editandoColor &&
                !_mostrandoColorPersonalizado) ...<Widget>[
              KeyedSubtree(
                key: _tarjetaColor,
                child: _buildColorSeleccionadoCard(
                  etiqueta: esPalette
                      ? (ProfilePreferenceCatalog.colorLabels[chosenId] ??
                            chosenId)
                      : (nombreVisible.isEmpty
                            ? 'Color personalizado'
                            : nombreVisible),
                  muestra: muestraColorPrenda(vm.form.color, chosenId),
                  onCambiar: _abrirPaletaDeColor,
                ),
              ),
              Wrap(
                spacing: 4,
                children: <Widget>[
                  TextButton(
                    key: const ValueKey<String>('register-color-write'),
                    onPressed: () => setState(() {
                      _customColor.text = nombreColorVisible(vm.form.color);
                      _mostrandoColorPersonalizado = true;
                      _editandoColor = true;
                      _errorColorManual = null;
                    }),
                    child: const Text('Escribir color'),
                  ),
                  TextButton(
                    key: const ValueKey<String>('register-color-remove'),
                    onPressed: () {
                      vm.limpiarColor();
                      _cerrarEditorManual();
                    },
                    child: const Text('Quitar color'),
                  ),
                ],
              ),
            ] else ...<Widget>[
              // TASK-125: las dos acciones del color comparten una fila con el
              // mismo ancho (Expanded) y la misma altura (IntrinsicHeight);
              // el editor manual se abre debajo sin una tercera columna.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      child: StyleMateButton(
                        key: const ValueKey<String>('register-color-pick'),
                        label: 'Elegir color',
                        icon: Icons.palette_outlined,
                        onPressed: _abrirPaletaDeColor,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StyleMateButton(
                        key: const ValueKey<String>(
                          'register-color-custom-toggle',
                        ),
                        label: 'Agregar color',
                        icon: Icons.add,
                        variant: StyleMateButtonType.secondary,
                        onPressed: () => setState(() {
                          _mostrandoColorPersonalizado =
                              !_mostrandoColorPersonalizado;
                          if (_mostrandoColorPersonalizado) {
                            _customColor.clear();
                          } else {
                            _editandoColor = false;
                          }
                        }),
                      ),
                    ),
                  ],
                ),
              ),
              if (_mostrandoColorPersonalizado) ...<Widget>[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                  decoration: BoxDecoration(
                    color: StyleMateTheme.complementary,
                    borderRadius: BorderRadius.circular(
                      StyleMateTheme.radiusXL16,
                    ),
                    border: Border.all(color: StyleMateTheme.line),
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: muestraColorPrenda(_customColor.text),
                          shape: BoxShape.circle,
                          border: Border.all(color: StyleMateTheme.line),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          key: const ValueKey<String>('register-color-custom'),
                          controller: _customColor,
                          onChanged: (_) =>
                              setState(() => _errorColorManual = null),
                          onSubmitted: _applyCustomColor,
                          textInputAction: TextInputAction.done,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF2E1A47),
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            border: InputBorder.none,
                            hintText: 'Escribe un color (ej. verde agua)',
                            hintStyle: TextStyle(
                              color: StyleMateTheme.muted,
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                      IconButton.filled(
                        key: const ValueKey<String>(
                          'register-color-custom-use',
                        ),
                        tooltip: 'Agregar este color',
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFFB39DDB),
                          foregroundColor: StyleMateTheme.contrast,
                        ),
                        onPressed: _applyCustomColor,
                        icon: const Icon(Icons.check),
                      ),
                    ],
                  ),
                ),
                if (_errorColorManual != null ||
                    vm.customColorError != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    _errorColorManual ?? vm.customColorError!,
                    key: const ValueKey<String>('register-color-custom-error'),
                    style: TextStyle(fontSize: 12, color: StyleMateTheme.error),
                  ),
                ],
              ],
              if (tieneColor)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    key: const ValueKey<String>('register-color-remove'),
                    onPressed: () {
                      // Quitar color cierra también el editor manual.
                      vm.limpiarColor();
                      _cerrarEditorManual();
                    },
                    child: const Text('Quitar color'),
                  ),
                ),
            ],
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }

  /// «Cambiar color» reabre la rueda de tonalidad con el color actual; el
  /// detalle del editor manual se conserva para «Agregar color».
  Future<void> _abrirPaletaDeColor() async {
    final form = widget.viewModel.form;
    final tieneColor = form.colorId != null || form.color.trim().isNotEmpty;
    final color = await showRegisterColorWheel(
      context,
      inicial: tieneColor
          ? muestraColorPrenda(form.color, form.colorId)
          : const Color(0xFF8B5CF6),
    );
    if (color == null || !mounted) {
      return;
    }
    final nombre = nombreColorAproximado(color);
    final idPaleta = _idPaletaDe(nombre);
    if (idPaleta != null) {
      _selectPaletteColor(idPaleta);
      return;
    }
    widget.viewModel.setCustomColor(nombre);
    _cerrarEditorManual();
    _mostrarTarjetaColor();
  }

  Widget _buildColorSeleccionadoCard({
    required String etiqueta,
    Color? muestra,
    required VoidCallback onCambiar,
  }) {
    return Container(
      key: const ValueKey<String>('register-color-seleccionado'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: StyleMateTheme.secondary,
        borderRadius: BorderRadius.circular(StyleMateTheme.radiusM12),
        border: Border.all(color: StyleMateTheme.primary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: [
              // Solo el círculo con el color elegido, sin código a la vista.
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: muestra ?? StyleMateTheme.secondary,
                  shape: BoxShape.circle,
                  border: Border.all(color: StyleMateTheme.line, width: 1),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  etiqueta,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: StyleMateTheme.contrast,
                  ),
                ),
              ),
            ],
          ),
          StyleMateChangeButton(
            buttonKey: const ValueKey<String>('register-color-correct'),
            label: 'Cambiar color',
            onPressed: onCambiar,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Confirmación (solo RegisterState.exito)
  // ---------------------------------------------------------------------------

  Widget _buildSuccess({required Key key}) {
    final vm = widget.viewModel;
    final editing = vm.isEditing;
    final form = vm.form;
    return Semantics(
      key: key,
      container: true,
      liveRegion: true,
      label: editing
          ? WardrobeMessages.editSuccess
          : WardrobeMessages.registerSuccess,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const StyleMateLogo(width: 124),
          const SizedBox(height: 22),
          Stack(
            alignment: Alignment.bottomRight,
            children: <Widget>[
              RegisterPhotoFrame(
                photo: vm.previewPhoto,
                label: 'Foto de la prenda registrada',
                gold: true,
                height: 220,
              ),
              const Positioned(
                right: 12,
                bottom: 12,
                child: RegisterConfirmSeal(),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(
            editing ? 'Cambios guardados' : '¡Una nueva pieza en tu armario!',
            textAlign: TextAlign.center,
            softWrap: true,
            style: const TextStyle(
              fontFamily: StyleMateTheme.kFontFamily,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: StyleMateTheme.contrast,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            editing
                ? WardrobeMessages.editSuccess
                : 'Tu prenda se registró correctamente y ya está lista para '
                      'combinar con tus looks.',
            textAlign: TextAlign.center,
            softWrap: true,
            style: const TextStyle(
              fontFamily: StyleMateTheme.kFontFamily,
              fontSize: 14,
              color: StyleMateTheme.contrast,
              height: 1.5,
            ),
          ),
          if (!editing) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              WardrobeMessages.registerSuccess,
              textAlign: TextAlign.center,
              softWrap: true,
              style: const TextStyle(
                fontFamily: StyleMateTheme.kFontFamily,
                fontSize: 12,
                color: StyleMateTheme.muted,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 20),
          RegisterSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _summaryRow('Categoría', _categoriaResumen(form)),
                const SizedBox(height: 10),
                _summaryRow(
                  'Color',
                  _colorResumen(form),
                  muestra: tieneColorResumen(form)
                      ? muestraColorPrenda(form.color, form.colorId)
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          RegisterGradientButton(
            buttonKey: const ValueKey<String>('register-finish'),
            label: editing ? 'Volver al armario' : 'Ver mi armario',
            onPressed: _finish,
          ),
          if (!editing) ...<Widget>[
            const SizedBox(height: 10),
            StyleMateButton(
              key: const ValueKey<String>('register-otra-prenda'),
              variant: StyleMateButtonType.secondary,
              icon: Icons.add,
              label: 'Añadir otra prenda',
              onPressed: _registrarOtraPrenda,
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryRow(String rotulo, String valor, {Color? muestra}) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      SizedBox(
        width: 92,
        child: Text(
          rotulo,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: StyleMateTheme.primary,
          ),
          softWrap: true,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (muestra != null) ...<Widget>[
              Container(
                width: 16,
                height: 16,
                margin: const EdgeInsets.only(top: 1, right: 6),
                decoration: BoxDecoration(
                  color: muestra,
                  shape: BoxShape.circle,
                  border: Border.all(color: StyleMateTheme.line),
                ),
              ),
            ],
            Expanded(
              child: Text(
                valor,
                style: const TextStyle(
                  fontSize: 13,
                  color: StyleMateTheme.contrast,
                ),
                softWrap: true,
              ),
            ),
          ],
        ),
      ),
    ],
  );

  String _categoriaResumen(GarmentFormState form) {
    final id = form.categoria.trim();
    if (id.isEmpty) {
      return 'Sin indicar';
    }
    return GarmentFormState.etiqueta(id);
  }

  /// Nombre visible del color, sin código HEX.
  String _colorResumen(GarmentFormState form) {
    final nombre = nombreColorVisible(form.color);
    if (nombre.isNotEmpty) {
      return nombre;
    }
    if (form.color.trim().isNotEmpty) {
      return 'Color personalizado';
    }
    final id = form.colorId;
    if (id != null && id.isNotEmpty) {
      return ProfilePreferenceCatalog.colorLabels[id] ?? id;
    }
    return 'Sin indicar';
  }

  bool tieneColorResumen(GarmentFormState form) =>
      form.color.trim().isNotEmpty || (form.colorId ?? '').isNotEmpty;

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StyleMateTheme.secondary,
      resizeToAvoidBottomInset: true,
      appBar: _buildAppBar(widget.viewModel),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, _) => Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Positioned.fill(
                child: ExcludeSemantics(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: const RegisterBackdropPainter(),
                      isComplex: false,
                      willChange: false,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: ExcludeSemantics(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: const RegisterOrnamentPainter(),
                      isComplex: false,
                      willChange: false,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: ListenableBuilder(
                  listenable: widget.viewModel,
                  builder: (context, _) {
                    return SingleChildScrollView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 412),
                        child: _buildBody(),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    final vm = widget.viewModel;
    switch (vm.status) {
      case RegisterState.validando:
      case RegisterState.comprimiendo:
      case RegisterState.guardando:
        return _busyState(_busyLabel(vm.status));
      case RegisterState.exito:
        return _buildSuccess(key: const ValueKey<String>('confirmacion'));
      case RegisterState.error:
        return _errorState(vm.errorMessage ?? WardrobeMessages.registerError);
      case RegisterState.form:
        return AnimatedSwitcher(
          duration: StyleMateTheme.motionStandard,
          transitionBuilder: (child, animation) {
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.02),
                end: Offset.zero,
              ).animate(animation),
              child: FadeTransition(opacity: animation, child: child),
            );
          },
          child: KeyedSubtree(
            key: ValueKey<String>(vm.isEditing ? 'edicion' : 'registro'),
            child: _buildFormulario(vm),
          ),
        );
    }
  }

  String _busyLabel(RegisterState state) {
    switch (state) {
      case RegisterState.validando:
        return 'Estamos revisando que la foto sea JPG o PNG válida…';
      case RegisterState.comprimiendo:
        return 'Estamos reduciendo el tamaño de la foto…';
      case RegisterState.guardando:
        return widget.viewModel.isEditing
            ? 'Guardando los cambios de la prenda…'
            : 'Guardando el registro de la prenda…';
      default:
        return '';
    }
  }

  Widget _busyState(String label) => StyleMateLoading(message: label);

  Widget _errorState(String message) => StyleMateErrorState(
    key: const ValueKey<String>('register-error'),
    message: message,
    onRetry: widget.viewModel.retry,
    onBack: _cancel,
    backLabel: 'Cancelar',
  );
}
