import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:stylemate/features/wardrobe/data/photo_compressor.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Fallo al recortar una foto propia, con mensaje comprensible para la interfaz.
class PhotoCropException implements Exception {
  const PhotoCropException(this.message);

  final String message;

  @override
  String toString() => 'PhotoCropException: $message';
}

/// Esquina del encuadre que se arrastra en P14B.
enum CropHandle { nw, ne, sw, se }

/// Rectángulo de recorte normalizado (coordenadas 0..1) sobre la imagen ya
/// decodificada. Es inmutable; [initial] cubre la foto completa y es el estado
/// que recupera «Restablecer».
class CropRect {
  const CropRect(this.x, this.y, this.width, this.height);

  final double x;
  final double y;
  final double width;
  final double height;

  static const CropRect initial = CropRect(0, 0, 1, 1);

  /// Tamaño mínimo del encuadre para evitar rectángulos de un píxel.
  static const double minSize = 0.08;

  double get right => x + width;
  double get bottom => y + height;

  /// Se tolera una diferencia de coma flotante mínima en los límites porque
  /// `clamp` y las restas pueden dejar 0.079999… en vez de 0.08.
  static const double _epsilon = 1e-9;

  bool get isValid =>
      x >= -_epsilon &&
      y >= -_epsilon &&
      width >= minSize - _epsilon &&
      height >= minSize - _epsilon &&
      right <= 1 + _epsilon &&
      bottom <= 1 + _epsilon;

  /// Acota el rect a la imagen y al tamaño mínimo. Nunca lanza: una entrada
  /// fuera de límites se convierte en un encuadre utilizable.
  CropRect clamped() {
    var left = x.clamp(0.0, 1.0 - minSize).toDouble();
    var top = y.clamp(0.0, 1.0 - minSize).toDouble();
    var rightEdge = right.clamp(left + minSize, 1.0).toDouble();
    var bottomEdge = bottom.clamp(top + minSize, 1.0).toDouble();
    // Si el ancho/alto original era inválido, se recompone desde el mínimo.
    if (rightEdge - left < minSize) {
      left = (1.0 - minSize).clamp(0.0, 1.0).toDouble();
      rightEdge = 1.0;
    }
    if (bottomEdge - top < minSize) {
      top = (1.0 - minSize).clamp(0.0, 1.0).toDouble();
      bottomEdge = 1.0;
    }
    return CropRect(left, top, rightEdge - left, bottomEdge - top);
  }

  /// Ajusta la esquina [handle] con un desplazamiento normalizado. Los límites
  /// se respetan en los cuatro bordes, de modo que el rect nunca se sale de la
  /// foto ni se invierte.
  CropRect resize(CropHandle handle, double dx, double dy) {
    var left = x;
    var top = y;
    var rightEdge = right;
    var bottomEdge = bottom;
    switch (handle) {
      case CropHandle.nw:
        left += dx;
        top += dy;
        break;
      case CropHandle.ne:
        rightEdge += dx;
        top += dy;
        break;
      case CropHandle.sw:
        left += dx;
        bottomEdge += dy;
        break;
      case CropHandle.se:
        rightEdge += dx;
        bottomEdge += dy;
        break;
    }
    left = left.clamp(0.0, 1.0 - minSize).toDouble();
    top = top.clamp(0.0, 1.0 - minSize).toDouble();
    rightEdge = rightEdge.clamp(left + minSize, 1.0).toDouble();
    bottomEdge = bottomEdge.clamp(top + minSize, 1.0).toDouble();
    return CropRect(left, top, rightEdge - left, bottomEdge - top);
  }
}

/// Aplica el encuadre a los bytes de la foto y devuelve los bytes finales ya
/// orientados y comprimidos, listos para subir y para analizar el color.
///
/// Orden del contrato RF-218: `copyCrop` → `bakeOrientation` → compresión
/// existente (`photo_compressor`). La imagen se reescribe solo al Confirmar;
/// `Cancelar`/`Restablecer` nunca tocan los bytes originales.
Future<Uint8List> applyCrop(
  Uint8List bytes,
  CropRect rect, {
  required String extension,
  PhotoCompressor? compressor,
}) async {
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    decoded = null;
  }
  if (decoded == null) {
    throw const PhotoCropException(WardrobeMessages.unsupportedImage);
  }

  final safe = rect.clamped();
  final x = (safe.x * decoded.width).round().clamp(0, decoded.width - 1);
  final y = (safe.y * decoded.height).round().clamp(0, decoded.height - 1);
  final width = (safe.width * decoded.width).round().clamp(
    1,
    decoded.width - x,
  );
  final height = (safe.height * decoded.height).round().clamp(
    1,
    decoded.height - y,
  );

  final cropped = img.copyCrop(
    decoded,
    x: x,
    y: y,
    width: width,
    height: height,
  );
  final oriented = img.bakeOrientation(cropped);
  final intermediate = Uint8List.fromList(
    extension.toLowerCase() == 'png'
        ? img.encodePng(oriented)
        : img.encodeJpg(oriented, quality: 95),
  );
  final active = compressor ?? const ImagePackagePhotoCompressor();
  return active.compress(intermediate, extension: extension);
}
