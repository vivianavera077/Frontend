import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

void main() {
  test('catálogo RF-217: cuatro estados, alias y etiquetas legibles', () {
    expect(Disponibilidad.valores, hasLength(4));
    expect(
      Disponibilidad.normalizar(' Guardada por temporada '),
      Disponibilidad.guardadaTemporada,
    );
    expect(Disponibilidad.normalizar('lavandería'), Disponibilidad.lavanderia);
    expect(Disponibilidad.normalizar('otro'), isNull);
    expect(Disponibilidad.normalizar(null), isNull);
    expect(Disponibilidad.etiqueta(Disponibilidad.lavanderia), 'En lavandería');
    expect(Disponibilidad.esDisponible(Disponibilidad.disponible), isTrue);
    expect(Disponibilidad.esDisponible(Disponibilidad.prestada), isFalse);
  });

  test('fromMap aplica el default y decodifica la columna migrada', () {
    final base = <String, dynamic>{
      'id': 'g-1',
      'photo_path': 'uid/g.jpg',
      'categoria': 'calzado',
      'created_at': '2026-11-21T10:00:00Z',
    };
    final sinColumna = Garment.fromMap(base, photoUrl: 'https://firmado');
    expect(sinColumna.disponibilidad, Disponibilidad.disponible);
    expect(sinColumna.estaDisponible, isTrue);
    expect(sinColumna.photoUrl, 'https://firmado');

    final migrada = Garment.fromMap(<String, dynamic>{
      ...base,
      'disponibilidad': 'lavanderia',
    });
    expect(migrada.disponibilidad, Disponibilidad.lavanderia);
    expect(migrada.disponibilidadEtiqueta, 'En lavandería');
    expect(migrada.estaDisponible, isFalse);
  });

  test('columns incluye disponibilidad y copyWith es inmutable', () {
    expect(Garment.columns, contains('disponibilidad'));
    final original = Garment(
      id: 'g-1',
      photoPath: 'uid/g.jpg',
      categoria: 'faldas',
      createdAt: DateTime(2026),
      photoUrl: 'https://firmado',
      disponibilidad: Disponibilidad.prestada,
    );
    final cambiada = original.copyWith(
      disponibilidad: Disponibilidad.disponible,
    );
    expect(cambiada.disponibilidad, Disponibilidad.disponible);
    expect(cambiada.photoUrl, 'https://firmado');
    expect(original.disponibilidad, Disponibilidad.prestada);
    // Un valor fuera del catálogo no sobrescribe el estado válido.
    expect(
      original.copyWith(disponibilidad: 'invalido').disponibilidad,
      Disponibilidad.prestada,
    );
  });
}
