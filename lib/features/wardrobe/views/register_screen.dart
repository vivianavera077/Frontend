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
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_error_state.dart';
import 'package:stylemate/core/widgets/stylemate_loading.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/wardrobe/data/background_removal.dart';
import 'package:stylemate/features/wardrobe/data/garment_analysis.dart';
import 'package:stylemate/features/wardrobe/data/native_cutout_remover.dart';
import 'package:stylemate/features/wardrobe/data/native_file_stub.dart'
    if (dart.library.io) 'package:stylemate/features/wardrobe/data/native_file_io.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart'
    show PendingPhoto, PendingPhotoStore;
import 'package:stylemate/features/wardrobe/views/register/register_parts.dart';
import 'package:stylemate/features/wardrobe/widgets/garment_color_view.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

/// TASK-190: café profundo de la paleta Old Money para valores y botones.
const Color _cafeOldMoney = Color(0xFF3E2723);

/// Etiquetas aceptadas al escribir la categoría a mano, normalizadas sin
/// mayúsculas ni tildes. «Zapatos» es el nombre humano de `calzado`.
const Map<String, String> _categoriasPorTexto = <String, String>{
  'blusas y tops': 'blusas-tops',
  'pantalones': 'pantalones',
  'faldas': 'faldas',
  'shorts': 'shorts',
  'vestidos': 'vestidos',
  'chaquetas': 'chaquetas',
  'zapatos': 'calzado',
  'calzado': 'calzado',
  'accesorios': 'accesorios',
};

/// P14B / P16: pantalla única de registro con confirmación.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.viewModel,
    this.onRegistrarOtra,
    this.picker,
    this.backgroundRemover = const NativeCutoutRemover(),
    this.backgroundRemoval = const LocalBackgroundRemoval(),
    this.analysis = const GarmentAnalyzer(),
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

  /// TASK-168: detección automática de categoría y color. Inyectable en
  /// pruebas; si falla o tarda, el lápiz fija los valores y el guardado sigue.
  final GarmentAnalysisPort analysis;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final ScrollController _scroll = ScrollController();

  /// TASK-180: la ruta reconstruye este widget cuando cambia `MediaQuery`
  /// (p. ej. al abrir o cerrar el teclado) y `main.dart` crea un
  /// [RegisterViewModel] nuevo dentro del builder de la ruta. El formulario
  /// (categoría, color, etiqueta) vive en el ViewModel: se conserva el de la
  /// primera construcción para que una reconstrucción no lo reinicie ni
  /// descarte lo escrito en el diálogo de color.
  late final RegisterViewModel _vm;

  /// TASK-180: texto de «Etiqueta (opcional)». Arranca con el nombre ya
  /// guardado al editar una prenda existente.
  late final TextEditingController _etiqueta;

  /// Intento de guardar sin categoría: el formulario se conserva y se señala
  /// la sección obligatoria en lugar de reemplazarlo por un error genérico.
  bool _intentoGuardarSinCategoria = false;

  /// TASK-190: texto escrito en el lápiz de categoría que no corresponde a
  /// ninguna etiqueta permitida. Se muestra bajo la fila y no cambia el valor.
  String? _categoriaError;

  /// Ancla de la tarjeta de análisis para desplazar la vista a la categoría.
  final GlobalKey _seccionCategoria = GlobalKey();

  /// Mientras se quita el fondo de la foto elegida.
  bool _procesandoFoto = false;

  /// Mientras la IA analiza la prenda (categoría y color).
  bool _analizando = false;

  @override
  void initState() {
    super.initState();
    _vm = widget.viewModel;
    _etiqueta = TextEditingController(text: _vm.form.nombreEtiqueta);
    // TASK-168: analiza la foto ya preparada al abrir el formulario.
    WidgetsBinding.instance.addPostFrameCallback((_) => _analizarPrenda());
  }

  @override
  void dispose() {
    _etiqueta.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final vm = _vm;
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
      _vm.setNewPhoto(prepared);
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
      final servicio = _vm.garmentService;
      final uid = _vm.uid;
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
    if (_vm.isEditing || foto.storagePath.isEmpty) {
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
  ///
  /// TASK-193: acabado Old Money (crema/dorado/café) conservando las mismas
  /// etiquetas, permisos y acciones de cámara/galería.
  Future<String?> _mostrarEleccionFuenteFoto() async {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: StyleMateColors.oldMoneyCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: StyleMateColors.oldMoneyGold),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Elegir foto',
                style: TextStyle(
                  fontFamily: StyleMateTypography.fontDisplay,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: _cafeOldMoney,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Toma una foto nueva o elige una de tu galería.',
                style: TextStyle(
                  fontSize: 12,
                  color: StyleMateColors.oldMoneyMuted,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: StyleMateButton(
                      icon: Icons.photo_camera,
                      label: 'Cámara',
                      backgroundColor: _cafeOldMoney,
                      foregroundColor: StyleMateColors.oldMoneyCream,
                      onPressed: () =>
                          Navigator.of(sheetContext).pop(WardrobeRoutes.camera),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StyleMateButton(
                      icon: Icons.photo_library,
                      label: 'Galería',
                      backgroundColor: StyleMateColors.oldMoneyCream,
                      foregroundColor: _cafeOldMoney,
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
    label: 'Guardar prenda',
    semanticLabel: vm.isBusy ? 'Cargando' : null,
    icon: Icons.checkroom,
    onPressed: vm.isBusy ? null : _save,
  );

  PreferredSizeWidget _buildAppBar(RegisterViewModel vm) {
    return AppBar(
      backgroundColor: StyleMateColors.oldMoneyCream,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: const Border(
        bottom: BorderSide(color: StyleMateColors.oldMoneyLine),
      ),
      leadingWidth: 60,
      leading: Padding(
        padding: const EdgeInsetsDirectional.only(start: 8),
        child: IconButton(
          key: const ValueKey<String>('volver-registro'),
          tooltip: 'Volver',
          onPressed: _cancel,
          icon: const Icon(
            Icons.arrow_back,
            color: StyleMateColors.oldMoneyGold,
          ),
        ),
      ),
      title: Text(
        vm.isEditing ? 'Editar prenda' : 'Registrar prenda',
        style: const TextStyle(
          fontFamily: StyleMateTypography.fontDisplay,
          fontSize: 22,
          fontWeight: FontWeight.w600,
          color: _cafeOldMoney,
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
          _buildDeteccionPill(),
          const SizedBox(height: 12),
        ],
        // TASK-161: sin tarjeta de cabecera; la pantalla empieza en la foto.
        _buildFotoProtagonista(vm),
        const SizedBox(height: 18),
        // TASK-168: la IA propone categoría y color; los lápices permiten
        // corregirlos sin bloquear el guardado.
        _buildAnalisis(vm),
        // TASK-193: la subcategoría se retiró de la interfaz; el dato histórico
        // sigue en el modelo y se conserva al editar sin tocarlo.
        // TASK-125: el CTA queda al final del contenido, con aire suficiente
        // para no aparecer pegado a la tarjeta de análisis al deslizar.
        const SizedBox(height: 44),
        _ctaGuardar(vm),
      ],
    );
  }

  /// TASK-190: píldora Old Money que anuncia la detección automática.
  Widget _buildDeteccionPill() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        key: const ValueKey<String>('register-deteccion-automatica'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: StyleMateColors.oldMoneyCream,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: StyleMateColors.oldMoneyGold),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.auto_awesome,
              size: 14,
              color: StyleMateColors.oldMoneyGold,
            ),
            SizedBox(width: 6),
            Flexible(
              child: Text(
                'Detección automática',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _cafeOldMoney,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFotoProtagonista(RegisterViewModel vm) {
    final editing = vm.isEditing;
    final hasNew = vm.newPhoto != null;
    // TASK-161/190: sin foto todavía → marco punteado dorado y texto de
    // detección automática.
    final sinFoto =
        vm.previewPhoto.signedUrl.trim().isEmpty &&
        vm.previewPhoto.bytes == null;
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
        if (sinFoto)
          const RegisterPhotoPlaceholder()
        else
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
          // TASK-193: acabado Old Money (crema/dorado/café) conservando la
          // clave, el permiso y la acción de cámara/galería.
          StyleMateButton(
            key: const ValueKey<String>('edit-change-photo'),
            label: 'Cambiar foto',
            icon: Icons.photo_camera,
            backgroundColor: StyleMateColors.oldMoneyCream,
            foregroundColor: _cafeOldMoney,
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
                  backgroundColor: _cafeOldMoney,
                  foregroundColor: Colors.white,
                  borderColor: _cafeOldMoney,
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
                  backgroundColor: Colors.transparent,
                  foregroundColor: _cafeOldMoney,
                  borderColor: StyleMateColors.oldMoneyGold,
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

  /// Analiza la foto preparada y rellena categoría y color si están vacíos.
  ///
  /// Nunca bloquea: si falla o tarda, los lápices permiten fijar los valores y
  /// «Guardar prenda» sigue disponible.
  Future<void> _analizarPrenda() async {
    final vm = _vm;
    if (vm.isEditing ||
        vm.photo.localPath.trim().isEmpty ||
        vm.form.categoria.trim().isNotEmpty ||
        vm.form.color.trim().isNotEmpty) {
      return;
    }
    setState(() => _analizando = true);
    try {
      Uint8List? bytes = vm.photoBytes ?? vm.photo.bytes;
      if (bytes == null || bytes.isEmpty) {
        if (kIsWeb) {
          bytes = null;
        } else {
          bytes = await readFileBytes(vm.photo.localPath);
        }
      }
      final analisis = await widget.analysis.analyze(
        imagePath: vm.photo.localPath,
        bytes: bytes ?? Uint8List(0),
      );
      if (!mounted) {
        return;
      }
      // Solo rellena lo que siga vacío: nunca pisa una elección manual.
      if (analisis.categoria != null && vm.form.categoria.trim().isEmpty) {
        vm.setCategoria(analisis.categoria!);
      }
      if (analisis.color != null && vm.form.color.trim().isEmpty) {
        vm.setColorLibre(analisis.color!);
      }
    } catch (_) {
      // Respaldo: los lápices fijan categoría y color.
    } finally {
      if (mounted) {
        setState(() => _analizando = false);
      }
    }
  }

  /// Tarjeta blanca redondeada con categoría y color detectados y editables.
  Widget _buildAnalisis(RegisterViewModel vm) {
    final categoria = vm.form.categoria.trim();
    final color = vm.form.color.trim();
    final mostrarError = _intentoGuardarSinCategoria && categoria.isEmpty;
    return Semantics(
      key: _seccionCategoria,
      container: true,
      label: 'Categoría y color de la prenda',
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        decoration: BoxDecoration(
          color: StyleMateColors.oldMoneyCream,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: StyleMateColors.oldMoneyGold.withValues(alpha: 0.45),
          ),
        ),
        child: Column(
          children: <Widget>[
            if (_analizando) ...<Widget>[
              const Text(
                '✨ Analizando prenda con IA...',
                key: ValueKey<String>('register-analizando'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: StyleMateTheme.muted,
                ),
              ),
              const Divider(height: 18),
            ],
            _filaAnalisis(
              clave: 'register-analisis-categoria',
              etiqueta: 'Categoría:',
              valor: categoria.isEmpty
                  ? 'Sin definir'
                  : GarmentFormState.etiqueta(categoria),
              onEditar: _editarCategoria,
            ),
            if (_categoriaError != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 4, end: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _categoriaError!,
                    key: const ValueKey<String>('register-categoria-invalida'),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.error,
                    ),
                  ),
                ),
              ),
            const Divider(height: 14),
            _filaAnalisis(
              clave: 'register-analisis-color',
              etiqueta: 'Color:',
              valor: color.isEmpty ? 'Sin definir' : color,
              muestra: color.isEmpty
                  ? null
                  : muestraColorPrenda(color, vm.form.colorId),
              onEditar: _editarColor,
            ),
            const Divider(height: 14),
            // TASK-180: nombre libre de la prenda. Opcional: vacío se guarda
            // como `null` (`nombre_etiqueta`) y no bloquea el registro.
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: TextField(
                key: const ValueKey<String>('register-etiqueta-campo'),
                controller: _etiqueta,
                maxLength: 60,
                textInputAction: TextInputAction.done,
                onChanged: vm.setNombreEtiqueta,
                decoration: const InputDecoration(
                  labelText: 'Etiqueta (opcional)',
                  hintText: 'Ej. Blusa favorita',
                  isDense: true,
                ),
              ),
            ),
            if (mostrarError) ...<Widget>[
              const SizedBox(height: 6),
              Row(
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
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: StyleMateTheme.error,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _filaAnalisis({
    required String clave,
    required String etiqueta,
    required String valor,
    required VoidCallback onEditar,
    Color? muestra,
  }) {
    return Row(
      children: <Widget>[
        if (muestra != null) ...<Widget>[
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: muestra,
              shape: BoxShape.circle,
              border: Border.all(color: StyleMateColors.oldMoneyLine),
            ),
          ),
          const SizedBox(width: 6),
        ],
        // Etiqueta y valor se reparten el ancho y recortan con elipsis: no
        // desbordan ni con fuente al 200 %.
        Flexible(
          flex: 3,
          child: Text(
            etiqueta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              color: StyleMateColors.oldMoneyMuted,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          flex: 4,
          child: Text(
            valor,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _cafeOldMoney,
            ),
          ),
        ),
        IconButton(
          key: ValueKey<String>(clave),
          tooltip: etiqueta == 'Categoría:'
              ? 'Editar categoría'
              : 'Editar color',
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          onPressed: onEditar,
          icon: const Icon(
            Icons.edit,
            size: 19,
            color: StyleMateColors.oldMoneyGold,
          ),
        ),
      ],
    );
  }

  /// TASK-190: lápiz de categoría con diálogo de texto libre. Solo se acepta
  /// una etiqueta del catálogo; un texto desconocido conserva el valor previo
  /// y deja el aviso «Categoría inválida» bajo la fila.
  Future<void> _editarCategoria() async {
    final actual = _vm.form.categoria.trim();
    var escrito = actual.isEmpty ? '' : GarmentFormState.etiqueta(actual);
    final texto = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: StyleMateColors.oldMoneyCream,
        title: const Text(
          'Categoría de la prenda',
          style: TextStyle(color: _cafeOldMoney),
        ),
        content: TextFormField(
          key: const ValueKey<String>('register-analisis-categoria-campo'),
          initialValue: escrito,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(hintText: 'Ej. Pantalones'),
          onChanged: (valor) => escrito = valor,
          onFieldSubmitted: (valor) => Navigator.of(dialogContext).pop(valor),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          TextButton(
            key: const ValueKey<String>('register-analisis-categoria-aceptar'),
            onPressed: () => Navigator.of(dialogContext).pop(escrito),
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
    if (texto == null || !mounted) {
      return;
    }
    final id = _categoriaDesdeTexto(texto);
    if (id == null) {
      setState(() => _categoriaError = 'Categoría inválida');
      return;
    }
    setState(() => _categoriaError = null);
    _vm.setCategoria(id);
  }

  /// Normaliza mayúsculas y tildes y devuelve el ID real del catálogo, o
  /// `null` si el texto no corresponde a una etiqueta permitida.
  String? _categoriaDesdeTexto(String texto) {
    final clave = normalizarNombreColor(texto);
    final directa = _categoriasPorTexto[clave];
    if (directa != null) {
      return directa;
    }
    // Aceptar sin cambios la etiqueta real de la categoría ya guardada
    // (p. ej. «Carteras»), aunque no esté en la lista de entrada manual.
    final actual = _vm.form.categoria.trim();
    if (actual.isNotEmpty &&
        normalizarNombreColor(GarmentFormState.etiqueta(actual)) == clave) {
      return actual;
    }
    return null;
  }

  /// Lápiz de color: diálogo con campo de texto libre, sin HEX.
  Future<void> _editarColor() async {
    var escrito = _vm.form.color;
    final texto = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: StyleMateColors.oldMoneyCream,
        title: const Text(
          'Color de la prenda',
          style: TextStyle(color: _cafeOldMoney),
        ),
        content: TextFormField(
          key: const ValueKey<String>('register-analisis-color-campo'),
          initialValue: escrito,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(hintText: 'Ej. verde agua'),
          onChanged: (valor) => escrito = valor,
          onFieldSubmitted: (valor) => Navigator.of(dialogContext).pop(valor),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          TextButton(
            key: const ValueKey<String>('register-analisis-color-aceptar'),
            onPressed: () => Navigator.of(dialogContext).pop(escrito),
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
    if (texto == null || !mounted) {
      return;
    }
    final limpio = texto.trim();
    if (limpio.isEmpty) {
      _vm.limpiarColor();
      return;
    }
    // Cualquier texto no vacío se acepta; un HEX se convierte en nombre
    // legible para no mostrarlo nunca.
    final visible = nombreColorVisible(limpio);
    final nombre = visible.isEmpty
        ? nombreColorAproximado(muestraColorPrenda(limpio))
        : visible;
    _vm.setColorLibre(nombre);
  }

  // ---------------------------------------------------------------------------
  // Confirmación (solo RegisterState.exito)
  // ---------------------------------------------------------------------------

  Widget _buildSuccess({required Key key}) {
    final vm = _vm;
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
      backgroundColor: StyleMateColors.oldMoneyBackground,
      resizeToAvoidBottomInset: true,
      appBar: _buildAppBar(_vm),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _vm,
          builder: (context, _) {
            return SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 412),
                  child: _buildBody(),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody() {
    final vm = _vm;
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
        return _vm.isEditing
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
    onRetry: _vm.retry,
    onBack: _cancel,
    backLabel: 'Cancelar',
  );
}
