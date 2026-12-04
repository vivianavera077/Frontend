import 'package:flutter/foundation.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/data/native_file_stub.dart'
    if (dart.library.io) '../data/native_file_io.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Estados de la pantalla de cámara (P12, RF-202).
enum CaptureState {
  requesting,
  ready,
  capturing,
  reviewing,
  uploading,
  denied,
  error,
}

/// MVVM de la cámara: permiso bajo demanda, capturar → previsualizar →
/// usar/repetir/cancelar. Denegar no cierra la app y ofrece la galería.
class CaptureViewModel extends ChangeNotifier {
  CaptureViewModel({
    required this.picker,
    required this.garmentService,
    required this.uid,
  });

  final PhotoPickerPort picker;
  final GarmentService garmentService;
  final String uid;

  CaptureState _status = CaptureState.requesting;
  PickedPhoto? _preview;
  PreparedPhoto? _preparedPhoto;

  /// TASK-041: copia de los bytes tal como llegaron del picker, antes de que
  /// el recorte sobrescriba la copia temporal. Permite «Restablecer»
  /// sin volver a pedir la foto ni perder imagen.
  Uint8List? _originalBytes;
  String? _message;
  bool _disposed = false;

  CaptureState get status => _status;
  PickedPhoto? get preview => _preview;
  PreparedPhoto? get preparedPhoto => _preparedPhoto;
  Uint8List? get originalBytes => _originalBytes;
  bool get canRestoreOriginal => _originalBytes != null && !isBusy;
  String? get message => _message;
  bool get isBusy =>
      _status == CaptureState.requesting ||
      _status == CaptureState.capturing ||
      _status == CaptureState.uploading;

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

  /// TASK-041: guarda una copia de los bytes originales **antes** del recorte.
  /// Si el picker no entregó bytes (plataformas sin `readAsBytes`), en nativo
  /// se lee una sola vez la copia temporal; nunca se repite en bucle.
  Future<Uint8List?> _cacheOriginal(Uint8List? bytes, String localPath) async {
    if (bytes != null) {
      return Uint8List.fromList(bytes);
    }
    if (!kIsWeb && localPath.isNotEmpty) {
      try {
        return await readFileBytes(localPath);
      } catch (_) {
        // Sin archivo legible no hay original que recuperar; la foto sigue
        // siendo válida y el flujo continúa con degradación elegante.
      }
    }
    return null;
  }

  /// Pide acceso a la cámara únicamente cuando se abre la pantalla. Un fallo
  /// del plugin nunca deja el VM en `requesting`: siempre termina en denied.
  Future<void> start() async {
    _status = CaptureState.requesting;
    _message = null;
    _emit();
    try {
      final permission = await picker.requestCameraPermission();
      _status = permission == PhotoPermission.granted
          ? CaptureState.ready
          : CaptureState.denied;
      if (_status == CaptureState.denied) {
        _message = WardrobeMessages.cameraDenied;
      }
    } catch (_) {
      _status = CaptureState.denied;
      _message = WardrobeMessages.cameraDenied;
    }
    _emit();
  }

  /// Captura una foto y la deja en previsualización. Un resultado cancelado
  /// conserva la pantalla actual; un error explica el motivo sin cerrar la app.
  Future<void> capture() async {
    if (_status == CaptureState.capturing ||
        _status == CaptureState.uploading) {
      return;
    }
    _status = CaptureState.capturing;
    _message = null;
    _emit();
    late final PhotoPickResult result;
    try {
      result = await picker.takePhoto();
    } catch (_) {
      if (_disposed) {
        return;
      }
      _status = CaptureState.error;
      _message = WardrobeMessages.unsupportedImage;
      _emit();
      return;
    }
    if (_disposed) {
      return;
    }
    switch (result.status) {
      case PhotoPickStatus.picked:
        final path = result.localPath ?? '';
        _originalBytes = await _cacheOriginal(result.bytes, path);
        _preview = PickedPhoto(
          localPath: path,
          extension: result.extension ?? 'jpg',
          bytes: result.bytes ?? _originalBytes,
        );
        _status = CaptureState.reviewing;
        break;
      case PhotoPickStatus.cancelled:
        _status = CaptureState.ready;
        break;
      case PhotoPickStatus.denied:
        _status = CaptureState.denied;
        _message = WardrobeMessages.cameraDenied;
        break;
      case PhotoPickStatus.unsupported:
      case PhotoPickStatus.error:
        _status = CaptureState.error;
        _message = result.message ?? WardrobeMessages.unsupportedImage;
        break;
    }
    _emit();
  }

  /// «Repetir»: descarta la vista previa y vuelve al visor. También descarta el
  /// original en caché para que una foto posterior no herede bytes anteriores.
  void retake() {
    _preview = null;
    _originalBytes = null;
    _preparedPhoto = null;
    _message = null;
    _status = CaptureState.ready;
    _emit();
  }

  /// TASK-041 «Restablecer»: distinto de «Repetir». Vuelve a los bytes
  /// previos al recorte sin cerrar el visor ni pedir otra foto; en nativo
  /// reescribe la copia temporal para que la subida por ruta use el original.
  /// No toca ninguna foto ya guardada en la prenda.
  Future<void> restoreOriginal() async {
    final preview = _preview;
    final original = _originalBytes;
    if (preview == null || original == null || _disposed || isBusy) {
      return;
    }
    if (!kIsWeb && preview.localPath.isNotEmpty) {
      try {
        await writeFileBytes(preview.localPath, original);
      } catch (_) {
        // Degradación elegante: se conserva la ruta y los bytes en memoria.
      }
    }
    if (_disposed) {
      return;
    }
    _preview = PickedPhoto(
      localPath: preview.localPath,
      extension: _extensionDe(original, preview.extension),
      bytes: original,
    );
    _preparedPhoto = null;
    _message = null;
    _emit();
  }

  void cancel() {
    retake();
  }

  /// RF-218: sustituye la vista previa por los bytes devueltos por el editor de
  /// encuadre. En Android se sobrescribe la copia temporal para que la subida
  /// por ruta use la foto recortada; en Web se usan los bytes directamente. El
  /// recorte solo se aplica al Confirmar del editor: Cancelar no llama aquí.
  Future<void> applyCroppedBytes(Uint8List bytes) async {
    final preview = _preview;
    if (preview == null || _disposed || bytes.isEmpty) {
      return;
    }
    // TASK-044: el resultado de quitar fondo es PNG con transparencia real;
    // la extensión viaja con la foto para que Storage use `image/png`.
    final extension = _extensionDe(bytes, preview.extension);
    if (!kIsWeb && preview.localPath.isNotEmpty) {
      try {
        await writeFileBytes(preview.localPath, bytes);
      } catch (_) {
        // Degradación elegante, igual que en el picker: se conserva la ruta.
      }
    }
    if (_disposed) {
      return;
    }
    _preview = PickedPhoto(
      localPath: preview.localPath,
      extension: extension,
      bytes: bytes,
    );
    _emit();
  }

  /// Detecta la firma PNG sin decodificar la imagen (constante y barata).
  static String _extensionDe(Uint8List bytes, String fallback) {
    const firmaPng = <int>[137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length >= firmaPng.length) {
      var coincide = true;
      for (var i = 0; i < firmaPng.length; i++) {
        if (bytes[i] != firmaPng[i]) {
          coincide = false;
          break;
        }
      }
      if (coincide) {
        return 'png';
      }
    }
    return fallback;
  }

  /// «Usar esta foto»: sube a Storage y devuelve la foto lista para el
  /// formulario. No inserta el registro completo de la prenda.
  Future<PreparedPhoto?> confirm() async {
    final preview = _preview;
    if (preview == null || _status == CaptureState.uploading) {
      return null;
    }
    _status = CaptureState.uploading;
    _message = null;
    _emit();
    try {
      final prepared = kIsWeb && preview.bytes != null
          ? await garmentService.storePhotoBytes(
              uid: uid,
              localPath: preview.localPath,
              extension: preview.extension,
              bytes: preview.bytes!,
            )
          : await garmentService.storePhoto(
              uid: uid,
              localPath: preview.localPath,
              extension: preview.extension,
            );
      // Los bytes recortados viajan hasta el registro: así la detección de
      // color (RF-208) analiza la misma imagen que se subió (RF-218).
      final withBytes = PreparedPhoto(
        localPath: prepared.localPath,
        storagePath: prepared.storagePath,
        signedUrl: prepared.signedUrl,
        bytes: preview.bytes,
      );
      _preparedPhoto = withBytes;
      _status = CaptureState.reviewing;
      _emit();
      return withBytes;
    } on GarmentServiceException catch (error) {
      _status = CaptureState.error;
      _message = error.message;
      _emit();
      return null;
    } catch (_) {
      _status = CaptureState.error;
      _message = WardrobeMessages.uploadError;
      _emit();
      return null;
    }
  }

  Future<void> openSettings() => picker.openSettings();
}
