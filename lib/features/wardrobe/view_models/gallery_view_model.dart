import 'package:flutter/foundation.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/data/native_file_stub.dart'
    if (dart.library.io) '../data/native_file_io.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Estados de la pantalla de galería (P13, RF-203).
enum GalleryState {
  requesting,
  selecting,
  previewing,
  uploading,
  denied,
  unsupported,
  error,
}

/// MVVM de la galería: selector del sistema, previsualizar y usar/cancelar,
/// con motivo explícito cuando el formato no es JPG/PNG.
class GalleryViewModel extends ChangeNotifier {
  GalleryViewModel({
    required this.picker,
    required this.garmentService,
    required this.uid,
  });

  final PhotoPickerPort picker;
  final GarmentService garmentService;
  final String uid;

  GalleryState _status = GalleryState.requesting;
  PickedPhoto? _preview;
  PreparedPhoto? _preparedPhoto;

  /// TASK-041: bytes originales previos al recorte. Permiten «Recuperar
  /// original» sin reabrir el selector ni perder la imagen elegida.
  Uint8List? _originalBytes;
  String? _message;
  bool _disposed = false;

  GalleryState get status => _status;
  PickedPhoto? get preview => _preview;
  PreparedPhoto? get preparedPhoto => _preparedPhoto;
  Uint8List? get originalBytes => _originalBytes;
  bool get canRestoreOriginal => _originalBytes != null && !isBusy;
  String? get message => _message;
  bool get isBusy =>
      _status == GalleryState.requesting || _status == GalleryState.uploading;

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

  /// TASK-041: copia única de los bytes originales antes del recorte. En
  /// nativo, si el picker no entregó bytes, se lee una sola vez la copia
  /// temporal; nunca se repite en bucle.
  Future<Uint8List?> _cacheOriginal(Uint8List? bytes, String localPath) async {
    if (bytes != null) {
      return Uint8List.fromList(bytes);
    }
    if (!kIsWeb && localPath.isNotEmpty) {
      try {
        return await readFileBytes(localPath);
      } catch (_) {
        // Sin archivo legible no hay original que recuperar; se continúa.
      }
    }
    return null;
  }

  /// Pide acceso a las fotos solo al abrir la galería. Un fallo del plugin
  /// nunca deja el VM en `requesting`: siempre termina en denied.
  Future<void> start() async {
    _status = GalleryState.requesting;
    _message = null;
    _emit();
    try {
      final permission = await picker.requestGalleryPermission();
      _status = permission == PhotoPermission.granted
          ? GalleryState.selecting
          : GalleryState.denied;
      if (_status == GalleryState.denied) {
        _message = WardrobeMessages.galleryDenied;
      }
    } catch (_) {
      _status = GalleryState.denied;
      _message = WardrobeMessages.galleryDenied;
    }
    _emit();
  }

  /// Abre el selector del sistema. Un archivo no admitido explica el motivo y
  /// cómo corregirlo (elegir JPG/PNG) sin cerrar la app.
  Future<void> pick() async {
    if (_status == GalleryState.uploading) {
      return;
    }
    _status = GalleryState.selecting;
    _message = null;
    _emit();
    late final PhotoPickResult result;
    try {
      result = await picker.pickFromGallery();
    } catch (_) {
      if (_disposed) {
        return;
      }
      _status = GalleryState.error;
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
        _status = GalleryState.previewing;
        break;
      case PhotoPickStatus.cancelled:
        _status = GalleryState.selecting;
        break;
      case PhotoPickStatus.denied:
        _status = GalleryState.denied;
        _message = WardrobeMessages.galleryDenied;
        break;
      case PhotoPickStatus.unsupported:
        _status = GalleryState.unsupported;
        _message = result.message ?? WardrobeMessages.unsupportedImage;
        break;
      case PhotoPickStatus.error:
        _status = GalleryState.error;
        _message = result.message ?? WardrobeMessages.unsupportedImage;
        break;
    }
    _emit();
  }

  /// «Elegir otra»: vuelve al selector y descarta la previsualización y el
  /// original en caché, para no mezclar bytes de dos fotos distintas.
  void chooseAnother() {
    _preview = null;
    _originalBytes = null;
    _preparedPhoto = null;
    _message = null;
    _status = GalleryState.selecting;
    _emit();
  }

  void cancel() {
    chooseAnother();
  }

  /// TASK-041 «Restablecer»: distinto de «Elegir otra». Restaura los
  /// bytes previos al recorte sin salir de la previsualización ni reabrir el
  /// selector. En nativo reescribe la copia temporal para la subida por ruta.
  /// Nunca reemplaza una foto ya guardada en la prenda.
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
      extension: preview.extension,
      bytes: original,
    );
    _preparedPhoto = null;
    _message = null;
    _emit();
  }

  /// RF-218: reemplaza la vista previa por los bytes devueltos por el editor de
  /// encuadre. En Android se sobrescribe la copia temporal para que la subida
  /// por ruta use la foto recortada; en Web se usan los bytes directamente.
  Future<void> applyCroppedBytes(Uint8List bytes) async {
    final preview = _preview;
    if (preview == null || _disposed || bytes.isEmpty) {
      return;
    }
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
      extension: preview.extension,
      bytes: bytes,
    );
    _emit();
  }

  Future<PreparedPhoto?> confirm() async {
    final preview = _preview;
    if (preview == null || _status == GalleryState.uploading) {
      return null;
    }
    _status = GalleryState.uploading;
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
      _status = GalleryState.previewing;
      _emit();
      return withBytes;
    } on GarmentServiceException catch (error) {
      _status = GalleryState.error;
      _message = error.message;
      _emit();
      return null;
    } catch (_) {
      _status = GalleryState.error;
      _message = WardrobeMessages.uploadError;
      _emit();
      return null;
    }
  }

  Future<void> openSettings() => picker.openSettings();
}
