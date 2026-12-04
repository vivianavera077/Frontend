import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/photo_validator.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

void main() {
  const validator = MagicBytesPhotoValidator();

  Uint8List jpeg([int extra = 0]) => Uint8List.fromList(<int>[
    0xFF,
    0xD8,
    0xFF,
    0xE0,
    ...List<int>.filled(extra, 0),
  ]);
  Uint8List png() => Uint8List.fromList(const <int>[
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
  ]);

  group('MagicBytesPhotoValidator (RF-204)', () {
    test('acepta JPG y PNG por su firma binaria', () {
      expect(validator.validate(jpeg()).status, PhotoValidationStatus.valid);
      expect(validator.validate(png()).status, PhotoValidationStatus.valid);
    });

    test('rechaza ejecutable y texto aunque tengan extensión de imagen', () {
      final exe = Uint8List.fromList(const <int>[0x4D, 0x5A, 0x90, 0x00]); // MZ
      final text = Uint8List.fromList('no soy imagen'.codeUnits);
      expect(validator.validate(exe).status, PhotoValidationStatus.unsupported);
      expect(
        validator.validate(text).status,
        PhotoValidationStatus.unsupported,
      );
    });

    test('rechaza archivo corrupto o demasiado corto', () {
      expect(
        validator.validate(Uint8List.fromList(const <int>[0xFF, 0xD8])).status,
        PhotoValidationStatus.unsupported,
      );
      expect(
        validator.validate(Uint8List.fromList(const <int>[0x89, 0x50])).status,
        PhotoValidationStatus.unsupported,
      );
      expect(
        validator.validate(Uint8List(0)).status,
        PhotoValidationStatus.unsupported,
      );
    });

    test('rechaza más de 10 MB con mensaje de tamaño', () {
      final tooBig = jpeg(PhotoValidator.defaultMaxBytes + 1);
      final result = validator.validate(tooBig);
      expect(result.status, PhotoValidationStatus.unsupported);
      expect(result.message, WardrobeMessages.imageTooBig);
    });

    test('acepta exactamente el límite y respeta un maxBytes inyectado', () {
      final exact = jpeg(PhotoValidator.defaultMaxBytes - 4);
      expect(validator.validate(exact).status, PhotoValidationStatus.valid);
      expect(
        validator.validate(jpeg(20), maxBytes: 4).status,
        PhotoValidationStatus.unsupported,
      );
    });
  });
}
