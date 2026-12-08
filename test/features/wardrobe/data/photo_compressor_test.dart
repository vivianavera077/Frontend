import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:stylemate/features/wardrobe/data/photo_compressor.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

Uint8List jpegBytes(img.Image image) => img.encodeJpg(image, quality: 95);

img.Image solid(int width, int height) =>
    img.Image(width: width, height: height);

void main() {
  const compressor = ImagePackagePhotoCompressor();

  group('ImagePackagePhotoCompressor (RF-204)', () {
    test('normaliza la orientación EXIF antes de devolver los bytes', () async {
      final source = solid(400, 200);
      source.exif.imageIfd.orientation = 6; // girar 90°
      final bytes = await compressor.compress(
        jpegBytes(source),
        extension: 'jpg',
      );
      final output = img.decodeImage(bytes)!;
      // 400x200 con giro de 90° pasa a 200x400.
      expect(output.width, 200);
      expect(output.height, 400);
    });

    test('reduce el lado mayor al máximo acordado con proporción', () async {
      final bytes = await compressor.compress(
        jpegBytes(solid(3000, 1000)),
        extension: 'jpg',
      );
      final output = img.decodeImage(bytes)!;
      expect(output.width, PhotoCompressor.maxSide);
      expect(output.height, lessThanOrEqualTo(PhotoCompressor.maxSide));
      expect(output.height, greaterThan(200));
    });

    test(
      'conserva el formato PNG y no redimensiona imágenes pequeñas',
      () async {
        final bytes = await compressor.compress(
          img.encodePng(solid(120, 80)),
          extension: 'png',
        );
        // Firma PNG real, no solo la extensión.
        expect(
          bytes.sublist(0, 8),
          orderedEquals(<int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
        );
        final output = img.decodeImage(bytes)!;
        expect(output.width, 120);
        expect(output.height, 80);
      },
    );

    test('rechaza contenido no decodificable con error comprensible', () async {
      expect(
        () => compressor.compress(
          Uint8List.fromList(const <int>[0x4D, 0x5A, 0x01]),
          extension: 'jpg',
        ),
        throwsA(
          isA<PhotoCompressionException>().having(
            (e) => e.message,
            'message',
            WardrobeMessages.unsupportedImage,
          ),
        ),
      );
    });
  });
}
