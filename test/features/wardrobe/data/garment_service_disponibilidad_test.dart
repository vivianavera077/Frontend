import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _DisponibilidadRemote extends GarmentRemote {
  _DisponibilidadRemote({this.error});

  final Object? error;
  int updateCalls = 0;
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
      'photo_path': 'uid/g.jpg',
      'categoria': 'calzado',
      'es_favorita': false,
      'activa': true,
      'disponibilidad': campos['disponibilidad'] ?? 'disponible',
      'created_at': '2026-11-21T10:00:00Z',
    };
  }
}

class _DelegatingService extends GarmentService {
  Map<String, dynamic>? campos;

  @override
  Future<List<Garment>> listMine(String uid) async => const <Garment>[];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();

  @override
  Future<Garment> updateGarment({
    required String uid,
    required String id,
    required Map<String, dynamic> campos,
  }) async {
    this.campos = Map<String, dynamic>.from(campos);
    return Garment(
      id: id,
      photoPath: 'uid/g.jpg',
      categoria: 'faldas',
      createdAt: DateTime(2026),
    );
  }
}

void main() {
  group('DefaultGarmentService.setDisponibilidad (RF-217)', () {
    test('escribe el valor canónico por id + uid con updated_at', () async {
      final remote = _DisponibilidadRemote();
      final service = DefaultGarmentService(remote: remote);

      final updated = await service.setDisponibilidad(
        uid: 'uid-sesion',
        id: 'g-1',
        valor: ' En lavandería ',
      );

      expect(remote.updateCalls, 1);
      expect(remote.lastUid, 'uid-sesion');
      expect(remote.lastId, 'g-1');
      expect(remote.lastCampos!['disponibilidad'], 'lavanderia');
      expect(updated.disponibilidad, Disponibilidad.lavanderia);
    });

    test('rechaza valores fuera del catálogo sin tocar el adaptador', () async {
      final remote = _DisponibilidadRemote();
      final service = DefaultGarmentService(remote: remote);
      expect(
        () =>
            service.setDisponibilidad(uid: 'u', id: 'g', valor: 'desconocido'),
        throwsA(
          isA<GarmentServiceException>().having(
            (e) => e.message,
            'message',
            WardrobeMessages.disponibilidadInvalida,
          ),
        ),
      );
      expect(remote.updateCalls, 0);
    });

    test(
      'traduce 403 y error genérico con el mensaje de la operación',
      () async {
        final forbiden = DefaultGarmentService(
          remote: _DisponibilidadRemote(
            error: const StorageException('rls', statusCode: '403'),
          ),
        );
        expect(
          () =>
              forbiden.setDisponibilidad(uid: 'u', id: 'g', valor: 'prestada'),
          throwsA(
            isA<GarmentServiceException>().having(
              (e) => e.message,
              'message',
              WardrobeMessages.forbidden,
            ),
          ),
        );

        final generic = DefaultGarmentService(
          remote: _DisponibilidadRemote(error: Exception('otro')),
        );
        expect(
          () => generic.setDisponibilidad(uid: 'u', id: 'g', valor: 'prestada'),
          throwsA(
            isA<GarmentServiceException>().having(
              (e) => e.message,
              'message',
              WardrobeMessages.disponibilidadError,
            ),
          ),
        );
      },
    );
  });

  test('el valor por defecto del puerto también normaliza', () async {
    final service = _DelegatingService();
    await service.setDisponibilidad(
      uid: 'u',
      id: 'g',
      valor: 'guardada-temporada',
    );
    expect(service.campos, <String, dynamic>{
      'disponibilidad': 'guardada_temporada',
    });
  });
}
