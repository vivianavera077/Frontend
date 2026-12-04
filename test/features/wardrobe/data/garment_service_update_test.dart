import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _UpdateRemote extends GarmentRemote {
  _UpdateRemote({this.error});

  final Object? error;
  int updateCalls = 0;
  int insertCalls = 0;
  String? lastUid;
  String? lastId;
  Map<String, dynamic>? lastCampos;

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
    insertCalls++;
    throw StateError('update no debe insertar');
  }

  @override
  Future<Map<String, dynamic>> updateGarment({
    required String uid,
    required String id,
    required Map<String, dynamic> campos,
  }) async {
    updateCalls++;
    lastUid = uid;
    lastId = id;
    lastCampos = Map<String, dynamic>.from(campos);
    if (error != null) {
      throw error!;
    }
    return <String, dynamic>{
      'id': id,
      'photo_path': 'uid-1/g.jpg',
      'categoria': 'calzado',
      'es_favorita': campos['es_favorita'] ?? false,
      'activa': campos['activa'] ?? true,
      'created_at': '2026-11-21T10:00:00Z',
    };
  }
}

void main() {
  group('DefaultGarmentService.updateGarment (RF-210)', () {
    test('UPDATE por id + uid de sesión, sin INSERT ni duplicados', () async {
      final remote = _UpdateRemote();
      final service = DefaultGarmentService(remote: remote);

      final updated = await service.updateGarment(
        uid: 'uid-sesion',
        id: 'g-1',
        campos: <String, dynamic>{'nombre_etiqueta': 'Nuevo nombre'},
      );

      expect(remote.updateCalls, 1);
      expect(remote.insertCalls, 0);
      expect(remote.lastUid, 'uid-sesion');
      expect(remote.lastId, 'g-1');
      expect(remote.lastCampos!['nombre_etiqueta'], 'Nuevo nombre');
      expect(updated.id, 'g-1');
    });

    test('rechaza uid o id vacíos sin tocar el adaptador', () async {
      final remote = _UpdateRemote();
      final service = DefaultGarmentService(remote: remote);
      expect(
        () => service.updateGarment(
          uid: '',
          id: 'g-1',
          campos: const <String, dynamic>{'categoria': 'faldas'},
        ),
        throwsA(
          isA<GarmentServiceException>().having(
            (e) => e.message,
            'message',
            WardrobeMessages.noSession,
          ),
        ),
      );
      expect(
        () => service.updateGarment(
          uid: 'uid-1',
          id: '',
          campos: const <String, dynamic>{'categoria': 'faldas'},
        ),
        throwsA(isA<GarmentServiceException>()),
      );
      expect(remote.updateCalls, 0);
    });
  });

  group('DefaultGarmentService.setFavorita / deactivateGarment', () {
    test('favorita escribe es_favorita con el uid de la sesión', () async {
      final remote = _UpdateRemote();
      final service = DefaultGarmentService(remote: remote);

      final garment = await service.setFavorita(
        uid: 'uid-sesion',
        id: 'g-1',
        valor: true,
      );

      expect(remote.updateCalls, 1);
      expect(remote.lastUid, 'uid-sesion');
      expect(remote.lastCampos, <String, dynamic>{'es_favorita': true});
      expect(garment.esFavorita, isTrue);
    });

    test('baja escribe activa=false sin borrar la fila', () async {
      final remote = _UpdateRemote();
      final service = DefaultGarmentService(remote: remote);

      final garment = await service.deactivateGarment(
        uid: 'uid-sesion',
        id: 'g-1',
      );

      expect(remote.lastCampos, <String, dynamic>{'activa': false});
      expect(garment.activa, isFalse);
      expect(remote.insertCalls, 0);
    });

    test(
      '403, red y mensaje genérico se traducen según la operación',
      () async {
        final forbidden = DefaultGarmentService(
          remote: _UpdateRemote(
            error: const StorageException('rlS', statusCode: '403'),
          ),
        );
        expect(
          () => forbidden.setFavorita(uid: 'u', id: 'g', valor: true),
          throwsA(
            isA<GarmentServiceException>().having(
              (e) => e.message,
              'message',
              WardrobeMessages.forbidden,
            ),
          ),
        );

        final network = DefaultGarmentService(
          remote: _UpdateRemote(error: Exception('Failed to fetch')),
        );
        expect(
          () => network.deactivateGarment(uid: 'u', id: 'g'),
          throwsA(
            isA<GarmentServiceException>().having(
              (e) => e.message,
              'message',
              WardrobeMessages.operationNetwork,
            ),
          ),
        );

        final generic = DefaultGarmentService(
          remote: _UpdateRemote(error: Exception('otro')),
        );
        expect(
          () => generic.setFavorita(uid: 'u', id: 'g', valor: false),
          throwsA(
            isA<GarmentServiceException>().having(
              (e) => e.message,
              'message',
              WardrobeMessages.favoriteError,
            ),
          ),
        );
        expect(
          () => generic.deactivateGarment(uid: 'u', id: 'g'),
          throwsA(
            isA<GarmentServiceException>().having(
              (e) => e.message,
              'message',
              WardrobeMessages.deactivateError,
            ),
          ),
        );
      },
    );
  });

  group('buildGarmentUpdatePayload', () {
    test('incluye los campos y updated_at UTC (sin trigger en garments)', () {
      final payload = buildGarmentUpdatePayload(<String, dynamic>{
        'es_favorita': true,
      }, now: DateTime.utc(2026, 11, 21, 10, 30));
      expect(payload['es_favorita'], isTrue);
      expect(payload['updated_at'], '2026-11-21T10:30:00.000Z');
    });
  });
}
