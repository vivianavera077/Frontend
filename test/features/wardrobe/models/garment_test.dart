import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

void main() {
  group('Garment.fromMap', () {
    test('decodifica campos propios y normaliza opcionales nulos', () {
      final garment = Garment.fromMap(<String, dynamic>{
        'id': 'g-1',
        'photo_path': 'uid-1/abc.jpg',
        'categoria': 'Camisa',
        'color': null,
        'estilo': 'Casual',
        'es_favorita': true,
        'created_at': '2026-11-21T10:00:00.000Z',
      }, photoUrl: 'https://firmado');

      expect(garment.id, 'g-1');
      expect(garment.photoPath, 'uid-1/abc.jpg');
      expect(garment.categoria, 'Camisa');
      expect(garment.color, isNull);
      expect(garment.estilo, 'Casual');
      expect(garment.esFavorita, isTrue);
      expect(garment.photoUrl, 'https://firmado');
      expect(garment.createdAt, isA<DateTime>());
    });

    test('subtitle solo incluye valores presentes', () {
      final garment = Garment(
        id: 'g-2',
        photoPath: 'uid/2.png',
        categoria: 'Pantalón',
        createdAt: DateTime(2026),
      );
      expect(garment.subtitle, 'Pantalón');

      final full = Garment(
        id: 'g-3',
        photoPath: 'uid/3.jpg',
        categoria: 'Vestido',
        color: 'Morado',
        estilo: 'Formal',
        createdAt: DateTime(2026),
      );
      expect(full.subtitle, 'Vestido · Morado · Formal');
    });
  });

  group('PreparedPhoto', () {
    test('expone la extensión del objeto almacenado', () {
      const photo = PreparedPhoto(
        localPath: '/tmp/x.jpg',
        storagePath: 'uid-1/123.PNG',
        signedUrl: 'https://firmado',
      );
      expect(photo.extension, 'png');
    });
  });
}
