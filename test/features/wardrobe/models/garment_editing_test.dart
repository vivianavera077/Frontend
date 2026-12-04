import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';

Garment _garment() => Garment.fromMap(<String, dynamic>{
  'id': 'g-1',
  'photo_path': 'uid-1/g.jpg',
  'categoria': 'calzado',
  'nombre_etiqueta': 'Tenis azules',
  'subcategoria': 'tenis',
  'estilo': 'deportivo',
  'clima': 'templado, lluvia',
  'ocasiones': <String>['diario', 'deporte'],
  'color_dominante': 'azul',
  'color': 'azul',
  'es_favorita': true,
  'created_at': '2026-11-21T10:00:00Z',
  'activa': true,
});

void main() {
  group('Garment — RF-211 baja lógica', () {
    test('columns incluye activa y fromMap decodiza el estado', () {
      expect(Garment.columns, contains('activa'));
      expect(_garment().activa, isTrue);
      expect(
        Garment.fromMap(<String, dynamic>{
          'id': 'g-2',
          'photo_path': 'uid-1/x.jpg',
          'categoria': 'faldas',
          'activa': false,
        }).activa,
        isFalse,
      );
    });

    test('filas antiguas sin activa siguen activas por defecto', () {
      final garment = Garment.fromMap(<String, dynamic>{
        'id': 'g-3',
        'photo_path': 'uid-1/y.jpg',
        'categoria': 'vestidos',
      });
      expect(garment.activa, isTrue);
    });

    test('copyWith es inmutable, limpia opcionales y cambia activa', () {
      final original = _garment();
      final baja = original.copyWith(activa: false, esFavorita: false);
      expect(baja.activa, isFalse);
      expect(baja.esFavorita, isFalse);
      expect(original.activa, isTrue);
      expect(original.esFavorita, isTrue);
      expect(baja.id, original.id);

      final sinColor = original.copyWith(color: null, colorDominante: null);
      expect(sinColor.color, isNull);
      expect(sinColor.colorDominante, isNull);
      expect(original.color, 'azul');
    });
  });

  group('GarmentFormState.fromGarment — precarga de P16', () {
    test('precarga todos los metadatos guardados sin inventar valores', () {
      final form = GarmentFormState.fromGarment(_garment());
      expect(form.categoria, 'calzado');
      expect(form.subcategoria, 'tenis');
      expect(form.nombreEtiqueta, 'Tenis azules');
      expect(form.color, 'azul');
      expect(form.colorId, 'azul');
      expect(form.estilo, 'deportivo');
      expect(form.marca, '');
      expect(form.clima, <String>{'templado', 'lluvia'});
      expect(form.ocasiones, <String>{'diario', 'deporte'});
      expect(form.esFavorita, isTrue);
      expect(form.photo.storagePath, 'uid-1/g.jpg');
    });
  });
}
