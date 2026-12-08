import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Fallo al preparar la imagen, con mensaje comprensible para la interfaz.
class PhotoCompressionException implements Exception {
  const PhotoCompressionException(this.message);

  final String message;

  @override
  String toString() => 'PhotoCompressionException: $message';
}

/// Normaliza orientación y reduce resolución de fotos propias (RF-204).
///
/// Puro e inyectable: recibe bytes ya validados y devuelve los bytes finales
/// que se suben. Sin secretos, sin red y sin acceso a `dart:io`.
abstract class PhotoCompressor {
  const PhotoCompressor();

  /// Ancho/alto máximo y calidad acordados para reducir el peso (y el egress
  /// de Supabase Storage): ~800 px y 70 % JPEG.
  static const int maxSide = 800;
  static const int jpegQuality = 70;

  Future<Uint8List> compress(Uint8List bytes, {required String extension});
}

/// Implementación real sobre el paquete `image` (Dart puro, 4.13.1).
class ImagePackagePhotoCompressor extends PhotoCompressor {
  const ImagePackagePhotoCompressor();

  @override
  Future<Uint8List> compress(
    Uint8List bytes, {
    required String extension,
  }) async {
    img.Image? decoded;
    try {
      decoded = img.decodeImage(bytes);
    } catch (_) {
      decoded = null;
    }
    if (decoded == null) {
      throw const PhotoCompressionException(WardrobeMessages.unsupportedImage);
    }

    // `bakeOrientation` aplica el EXIF (giro/espejo) y deja píxeles coherentes
    // con lo que la usuaria ve, sin reconocimiento de contenido.
    final oriented = img.bakeOrientation(decoded);
    img.Image output = oriented;
    final longest = oriented.width >= oriented.height
        ? oriented.width
        : oriented.height;
    if (longest > PhotoCompressor.maxSide) {
      final scale = PhotoCompressor.maxSide / longest;
      final width = (oriented.width * scale).round().clamp(
        1,
        PhotoCompressor.maxSide,
      );
      final height = (oriented.height * scale).round().clamp(
        1,
        PhotoCompressor.maxSide,
      );
      output = img.copyResize(
        oriented,
        width: width,
        height: height,
        interpolation: img.Interpolation.average,
      );
    }

    final encoded = extension.toLowerCase() == 'png'
        ? img.encodePng(output)
        : img.encodeJpg(output, quality: PhotoCompressor.jpegQuality);
    return Uint8List.fromList(encoded);
  }
}
