import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:stylemate/features/wardrobe/data/photo_compressor.dart';
import 'package:stylemate/features/wardrobe/data/photo_crop.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

class _CountingCompressor extends PhotoCompressor {
  int calls = 0;

  @override
  Future<Uint8List> compress(
    Uint8List bytes, {
    required String extension,
  }) async {
    calls++;
    return bytes;
  }
}

Uint8List _photo({int width = 100, int height = 60}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(140, 90, 200));
  return Uint8List.fromList(img.encodeJpg(image));
}

img.Image? _decode(Uint8List bytes) => img.decodeImage(bytes);

void main() {
  group('CropRect (RF-218)', () {
    test('el rect inicial cubre toda la imagen', () {
      expect(CropRect.initial.isValid, isTrue);
      expect(CropRect.initial.right, 1);
      expect(CropRect.initial.bottom, 1);
    });

    test('clamped devuelve un rect utilizables y dentro de límites', () {
      final safe = const CropRect(2, 2, 0.5, 0.5).clamped();
      expect(safe.x, closeTo(0.92, 0.001));
      expect(safe.width, closeTo(0.08, 0.001));
      expect(safe.right, lessThanOrEqualTo(1));
      expect(safe.bottom, lessThanOrEqualTo(1));
    });

    test('resize ajusta la esquina y respeta borde y tamaño mínimo', () {
      final recortado = const CropRect(
        0.25,
        0.25,
        0.5,
        0.5,
      ).resize(CropHandle.nw, 0.25, 0.25);
      expect(recortado.x, closeTo(0.5, 0.001));
      expect(recortado.width, closeTo(0.25, 0.001));

      final minimo = const CropRect(
        0.25,
        0.25,
        0.1,
        0.1,
      ).resize(CropHandle.nw, 0.5, 0.5);
      expect(minimo.width, closeTo(CropRect.minSize, 0.001));
      expect(minimo.right, lessThanOrEqualTo(1));
      expect(minimo.isValid, isTrue);
    });
  });

  group('applyCrop (RF-218)', () {
    test('copyCrop reduce la imagen al rect y pasa por el compresor', () async {
      final compressor = _CountingCompressor();
      final cropped = await applyCrop(
        _photo(),
        const CropRect(0.25, 0.25, 0.5, 0.5),
        extension: 'jpg',
        compressor: compressor,
      );
      final decoded = _decode(cropped);
      expect(decoded, isNotNull);
      expect(decoded!.width, 50);
      expect(decoded.height, 30);
      expect(compressor.calls, 1);
    });

    test('el rect inicial conserva las dimensiones originales', () async {
      final cropped = await applyCrop(
        _photo(),
        CropRect.initial,
        extension: 'png',
        compressor: _CountingCompressor(),
      );
      final decoded = _decode(cropped);
      expect(decoded!.width, 100);
      expect(decoded.height, 60);
    });

    test('bytes no decodificables informan el error comprensible', () async {
      expect(
        () => applyCrop(
          Uint8List.fromList(const <int>[1, 2, 3]),
          CropRect.initial,
          extension: 'jpg',
        ),
        throwsA(
          isA<PhotoCropException>().having(
            (e) => e.message,
            'message',
            WardrobeMessages.unsupportedImage,
          ),
        ),
      );
    });
  });
}
