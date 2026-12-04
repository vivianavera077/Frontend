import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

class _PayloadRemote extends GarmentRemote {
  Map<String, dynamic>? payload;

  @override
  Future<List<Map<String, dynamic>>> selectMine(String uid) async =>
      const <Map<String, dynamic>>[];

  @override
  Future<String> uploadFile({
    required String path,
    required String filePath,
    required String contentType,
  }) async => path;

  @override
  Future<String> signedUrl(String path, int expiresInSeconds) async => path;

  @override
  Future<Map<String, dynamic>> insertGarment({
    required String uid,
    required String photoPath,
    required String categoria,
    String? color,
    String? estilo,
    String? marca,
    bool esFavorita = false,
    String? nombreEtiqueta,
    String? subcategoria,
    String? clima,
    List<String>? ocasiones,
    String? colorId,
  }) async {
    payload = <String, dynamic>{
      'user_id': uid,
      'photo_path': photoPath,
      'categoria': categoria,
      'color': ?color,
      'estilo': ?estilo,
      'marca': ?marca,
      'es_favorita': esFavorita,
      'nombre_etiqueta': ?nombreEtiqueta,
      'subcategoria': ?subcategoria,
      'clima': ?clima,
      'ocasiones': ocasiones ?? const <String>[],
      'color_dominante': ?colorId,
    };
    return <String, dynamic>{
      'id': 'g-1',
      'photo_path': photoPath,
      'categoria': categoria,
      'es_favorita': esFavorita,
      'created_at': '2026-11-21T10:00:00Z',
      ...payload!,
    };
  }
}

void main() {
  test(
    'TASK-046: estilosDesdeTexto conserva todos los IDs y descarta vacíos',
    () {
      expect(estilosDesdeTexto(null), isEmpty);
      expect(estilosDesdeTexto('casual'), <String>['casual']);
      expect(estilosDesdeTexto('casual, formal , deportivo'), <String>[
        'casual',
        'formal',
        'deportivo',
      ]);
    },
  );

  group('DefaultGarmentService.insertGarment — metadatos ampliados', () {
    test(
      'envía las 5 columnas nuevas y reutiliza color como respaldo',
      () async {
        final remote = _PayloadRemote();
        final service = DefaultGarmentService(remote: remote);

        final garment = await service.insertGarment(
          uid: 'uid-1',
          photoPath: 'uid-1/foto.png',
          categoria: 'calzado',
          color: 'azul',
          colorId: 'azul',
          nombreEtiqueta: 'Tenis azules',
          subcategoria: 'tenis',
          clima: 'templado, lluvia',
          ocasiones: const <String>['diario', 'deporte'],
          estilo: 'deportivo',
        );

        final payload = remote.payload!;
        expect(payload['user_id'], 'uid-1');
        expect(payload['color_dominante'], 'azul');
        expect(payload['color'], 'azul');
        expect(payload['nombre_etiqueta'], 'Tenis azules');
        expect(payload['subcategoria'], 'tenis');
        expect(payload['clima'], 'templado, lluvia');
        expect(payload['ocasiones'], <String>['diario', 'deporte']);
        expect(payload['estilo'], 'deportivo');
        expect(payload.containsKey('id'), isFalse);
        expect(payload.containsKey('created_at'), isFalse);

        // La fila devuelta también se decodifica con los metadatos (P15).
        expect(garment.colorDominante, 'azul');
        expect(garment.nombreEtiqueta, 'Tenis azules');
        expect(garment.subcategoria, 'tenis');
        expect(garment.clima, 'templado, lluvia');
        expect(garment.ocasiones, <String>['diario', 'deporte']);
      },
    );

    test(
      'sin metadatos opcionales: ocasiones vacía y sin columnas inventadas',
      () async {
        final remote = _PayloadRemote();
        final service = DefaultGarmentService(remote: remote);
        await service.insertGarment(
          uid: 'uid-1',
          photoPath: 'uid-1/foto.png',
          categoria: 'faldas',
        );
        final payload = remote.payload!;
        expect(payload['ocasiones'], isEmpty);
        expect(payload.containsKey('nombre_etiqueta'), isFalse);
        expect(payload.containsKey('color_dominante'), isFalse);
        expect(payload.containsKey('subcategoria'), isFalse);
      },
    );
  });

  group('Garment.columns / fromMap — SELECT propio con RLS', () {
    test('incluye las columnas nuevas y decodiza ocasiones text[]', () {
      expect(
        Garment.columns,
        containsAll(<String>[
          'nombre_etiqueta',
          'subcategoria',
          'clima',
          'ocasiones',
          'color_dominante',
        ]),
      );
      final garment = Garment.fromMap(<String, dynamic>{
        'id': 'g-2',
        'photo_path': 'uid-1/g.jpg',
        'categoria': 'vestidos',
        'ocasiones': <dynamic>['fiesta', 'trabajo', 42],
        'color_dominante': 'morado',
      });
      expect(garment.ocasiones, <String>['fiesta', 'trabajo']);
      expect(garment.colorDominante, 'morado');
      expect(garment.subcategoria, isNull);
    });
  });
}
