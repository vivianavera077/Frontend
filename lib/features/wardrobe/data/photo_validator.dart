import 'dart:typed_data';

import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Resultado de validar el contenido real de una imagen (RF-204).
///
/// La extensión y el MIME son solo pistas: la decisión se toma con los bytes
/// ya leídos. `unsupported` significa contenido no admitido (corrupto,
/// ejecutable, GIF disfrazado de JPG…); `error` se reserva para fallo de lectura
/// y lo produce el puerto, no este validador puro.
enum PhotoValidationStatus { valid, unsupported, error }

class PhotoValidationResult {
  const PhotoValidationResult(this.status, {this.message});

  final PhotoValidationStatus status;
  final String? message;

  bool get isValid => status == PhotoValidationStatus.valid;
}

/// Validador puro e inyectable: no depende de plataforma ni de red.
abstract class PhotoValidator {
  const PhotoValidator();

  static const int defaultMaxBytes = 10 * 1024 * 1024;

  PhotoValidationResult validate(
    Uint8List bytes, {
    int maxBytes = defaultMaxBytes,
  });
}

/// Comprueba la firma binaria de JPG (`FF D8 FF`) o PNG
/// (`89 50 4E 47 0D 0A 1A 0A`) y el tamaño máximo.
class MagicBytesPhotoValidator extends PhotoValidator {
  const MagicBytesPhotoValidator();

  static const List<int> jpegMagic = <int>[0xFF, 0xD8, 0xFF];
  static const List<int> pngMagic = <int>[
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
  ];

  bool _startsWith(Uint8List bytes, List<int> magic) {
    if (bytes.length < magic.length) {
      return false;
    }
    for (var i = 0; i < magic.length; i++) {
      if (bytes[i] != magic[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  PhotoValidationResult validate(
    Uint8List bytes, {
    int maxBytes = PhotoValidator.defaultMaxBytes,
  }) {
    if (bytes.isEmpty) {
      return const PhotoValidationResult(
        PhotoValidationStatus.unsupported,
        message: WardrobeMessages.unsupportedImage,
      );
    }
    if (bytes.lengthInBytes > maxBytes) {
      return const PhotoValidationResult(
        PhotoValidationStatus.unsupported,
        message: WardrobeMessages.imageTooBig,
      );
    }
    if (_startsWith(bytes, jpegMagic) || _startsWith(bytes, pngMagic)) {
      return const PhotoValidationResult(PhotoValidationStatus.valid);
    }
    return const PhotoValidationResult(
      PhotoValidationStatus.unsupported,
      message: WardrobeMessages.unsupportedImage,
    );
  }
}
