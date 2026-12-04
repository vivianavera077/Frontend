import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/data/native_file_stub.dart'
    if (dart.library.io) 'native_file_io.dart';
import 'package:stylemate/features/wardrobe/data/photo_compressor.dart';
import 'package:stylemate/features/wardrobe/data/photo_validator.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Estado normalizado de un permiso, sin depender de la plataforma en la UI.
enum PhotoPermission { granted, denied, permanentlyDenied, unavailable }

/// Resultado de una selección/captura, con motivo explícito cuando no prospera.
enum PhotoPickStatus { picked, cancelled, denied, unsupported, error }

class PhotoPickResult {
  const PhotoPickResult(
    this.status, {
    this.localPath,
    this.extension,
    this.message,
    this.bytes,
  });

  final PhotoPickStatus status;
  final String? localPath;
  final String? extension;
  final String? message;

  /// Bytes en memoria cuando se necesitan (Web no puede leer `dart:io.File`).
  final Uint8List? bytes;
}

/// Foto elegida, ya validada (JPG/PNG y ≤ 10 MB) por el puerto.
class PickedPhoto {
  const PickedPhoto({
    required this.localPath,
    required this.extension,
    this.bytes,
  });

  final String localPath;
  final String extension;
  final Uint8List? bytes;
}

/// Puerto inyectable de cámara/galería para los ViewModels de captura.
abstract class PhotoPickerPort {
  /// Pide el permiso bajo demanda (solo al abrir la pantalla correspondiente).
  Future<PhotoPermission> requestCameraPermission();
  Future<PhotoPermission> requestGalleryPermission();
  Future<PhotoPickResult> takePhoto();
  Future<PhotoPickResult> pickFromGallery();
  Future<void> openSettings();
}

/// Implementación real con `permission_handler` + `image_picker` del sistema.
class DevicePhotoPicker implements PhotoPickerPort {
  DevicePhotoPicker({
    ImagePicker? picker,
    PhotoValidator? validator,
    PhotoCompressor? compressor,
  }) : _picker = picker ?? ImagePicker(),
       _validator = validator ?? const MagicBytesPhotoValidator(),
       _compressor = compressor ?? const ImagePackagePhotoCompressor();

  final ImagePicker _picker;
  final PhotoValidator _validator;
  final PhotoCompressor _compressor;
  static const int maxBytes = PhotoValidator.defaultMaxBytes;

  PhotoPermission _map(PermissionStatus status) {
    switch (status) {
      case PermissionStatus.granted:
      case PermissionStatus.limited:
        return PhotoPermission.granted;
      case PermissionStatus.permanentlyDenied:
      case PermissionStatus.restricted:
        return PhotoPermission.permanentlyDenied;
      default:
        return PhotoPermission.denied;
    }
  }

  @override
  Future<PhotoPermission> requestCameraPermission() async {
    // En Web el permiso lo pide el navegador en el input file; `permission_handler`
    // no aplica y puede lanzar o no resolverse, dejando el VM en `requesting`.
    if (kIsWeb) {
      return PhotoPermission.granted;
    }
    try {
      return _map(await Permission.camera.request());
    } catch (_) {
      return PhotoPermission.unavailable;
    }
  }

  @override
  Future<PhotoPermission> requestGalleryPermission() async {
    if (kIsWeb) {
      return PhotoPermission.granted;
    }
    try {
      return _map(await Permission.photos.request());
    } catch (_) {
      return PhotoPermission.unavailable;
    }
  }

  @override
  Future<void> openSettings() async {
    if (kIsWeb) {
      return;
    }
    try {
      await openAppSettings();
    } catch (_) {
      // No hay ajustes de app que abrir en todas las plataformas.
    }
  }

  /// Expresión regular simple: sólo JPG/JPEG/PNG, con o sin punto inicial.
  String? _extension(XFile file) {
    final name = file.name.toLowerCase();
    for (final ext in DefaultGarmentService.allowedExtensions) {
      if (name.endsWith('.$ext')) {
        return ext == 'jpeg' ? 'jpg' : ext;
      }
    }
    final mime = file.mimeType?.toLowerCase();
    if (mime == 'image/png') {
      return 'png';
    }
    if (mime == 'image/jpeg') {
      return 'jpg';
    }
    return null;
  }

  Future<PhotoPickResult> _toResult(XFile? file) async {
    if (file == null) {
      return const PhotoPickResult(PhotoPickStatus.cancelled);
    }
    final ext = _extension(file);
    if (ext == null) {
      return const PhotoPickResult(
        PhotoPickStatus.unsupported,
        message: WardrobeMessages.unsupportedImage,
      );
    }
    try {
      // `XFile.length()` no existe en image_picker 1.2.4: readAsBytes es la
      // única forma multiplataforma de medir y validar el archivo (y en Web
      // la única forma de leerlo). El validador es el punto único: comprueba
      // tamaño y magic bytes; no se repite en GarmentService.
      final bytes = await file.readAsBytes();
      final validation = _validator.validate(bytes, maxBytes: maxBytes);
      if (!validation.isValid) {
        return PhotoPickResult(
          PhotoPickStatus.unsupported,
          message: validation.message ?? WardrobeMessages.unsupportedImage,
        );
      }
      // Los bytes finales son los que se suben; se comprimen aquí, antes de
      // la confirmación de cámara/galería (RF-204, contrato §4).
      Uint8List finalBytes;
      try {
        finalBytes = await _compressor.compress(bytes, extension: ext);
      } on PhotoCompressionException catch (error) {
        return PhotoPickResult(PhotoPickStatus.error, message: error.message);
      } catch (_) {
        return const PhotoPickResult(
          PhotoPickStatus.error,
          message: WardrobeMessages.compressionError,
        );
      }
      // En Android la subida se hace por ruta de archivo: sobrescribimos la
      // copia temporal del picker con los bytes ya comprimidos. Si no se
      // puede escribir, se conserva el original (degradación elegante).
      if (!kIsWeb && file.path.isNotEmpty) {
        try {
          await writeFileBytes(file.path, finalBytes);
        } catch (_) {
          // No se bloquea el flujo: se sube el archivo original sin comprimir.
        }
      }
      return PhotoPickResult(
        PhotoPickStatus.picked,
        localPath: file.path,
        extension: ext,
        bytes: finalBytes,
      );
    } catch (_) {
      return const PhotoPickResult(
        PhotoPickStatus.error,
        message: WardrobeMessages.unsupportedImage,
      );
    }
  }

  @override
  Future<PhotoPickResult> takePhoto() async {
    try {
      final file = await _picker.pickImage(source: ImageSource.camera);
      return await _toResult(file);
    } catch (_) {
      return const PhotoPickResult(
        PhotoPickStatus.error,
        message: WardrobeMessages.unsupportedImage,
      );
    }
  }

  @override
  Future<PhotoPickResult> pickFromGallery() async {
    try {
      final file = await _picker.pickImage(source: ImageSource.gallery);
      return await _toResult(file);
    } catch (_) {
      return const PhotoPickResult(
        PhotoPickStatus.error,
        message: WardrobeMessages.unsupportedImage,
      );
    }
  }
}
