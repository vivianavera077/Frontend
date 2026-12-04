import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

class _FakeRemote extends GarmentRemote {
  _FakeRemote({
    this.rows = const [],
    this.uploadError,
    this.insertError,
    this.removeError,
  });

  final List<Map<String, dynamic>> rows;
  final Object? uploadError;
  Object? signedError;
  final Object? insertError;
  final Object? removeError;

  String? lastUid;
  String? uploadedPath;
  String? uploadedFile;
  String? uploadedContentType;
  final List<String> signedPaths = <String>[];

  // Registro atómico y compensación (RF-205).
  int insertCalls = 0;
  int removeCalls = 0;
  String? insertUid;
  String? insertPhotoPath;
  String? insertCategoria;
  Map<String, dynamic>? insertPayload;
  final List<String> removedPaths = <String>[];

  @override
  Future<List<Map<String, dynamic>>> selectMine(String uid) async {
    lastUid = uid;
    return rows;
  }

  @override
  Future<String> uploadFile({
    required String path,
    required String filePath,
    required String contentType,
  }) async {
    if (uploadError != null) {
      throw uploadError!;
    }
    uploadedPath = path;
    uploadedFile = filePath;
    uploadedContentType = contentType;
    return path;
  }

  @override
  Future<String> signedUrl(String path, int expiresInSeconds) async {
    signedPaths.add(path);
    if (signedError != null) {
      throw signedError!;
    }
    return 'https://firmado/$path?expires=$expiresInSeconds';
  }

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
    insertUid = uid;
    insertPhotoPath = photoPath;
    insertCategoria = categoria;
    insertPayload = <String, dynamic>{
      'user_id': uid,
      'photo_path': photoPath,
      'categoria': categoria,
      'color': ?color,
      'estilo': ?estilo,
      'marca': ?marca,
      'es_favorita': esFavorita,
    };
    if (insertError != null) {
      throw insertError!;
    }
    return <String, dynamic>{
      'id': 'g-1',
      'photo_path': photoPath,
      'categoria': categoria,
      'es_favorita': esFavorita,
      'created_at': '2026-11-21T10:00:00Z',
    };
  }

  @override
  Future<void> removeStoredPhoto(String path) async {
    removeCalls++;
    removedPaths.add(path);
    if (removeError != null) {
      throw removeError!;
    }
  }
}

void main() {
  group('DefaultGarmentService.listMine', () {
    test('filtra por uid y entrega URLs firmadas por prenda', () async {
      final remote = _FakeRemote(
        rows: [
          <String, dynamic>{
            'id': 'a',
            'photo_path': 'uid-1/a.jpg',
            'categoria': 'Camisa',
            'es_favorita': false,
            'created_at': '2026-11-20T10:00:00Z',
          },
        ],
      );
      final service = DefaultGarmentService(
        remote: remote,
        signedUrlTtlSeconds: 60,
      );

      final result = await service.listMine('uid-1');

      expect(remote.lastUid, 'uid-1');
      expect(result, hasLength(1));
      expect(result.first.photoUrl, contains('uid-1/a.jpg'));
      expect(remote.signedPaths, ['uid-1/a.jpg']);
    });

    test('normaliza errores de red a GarmentServiceException', () async {
      final service = DefaultGarmentService(remote: _ThrowingRemote());
      expect(
        () => service.listMine('uid-1'),
        throwsA(
          isA<GarmentServiceException>().having(
            (e) => e.message,
            'message',
            WardrobeMessages.loadError,
          ),
        ),
      );
    });
  });

  group('DefaultGarmentService.storePhoto', () {
    test('sube bajo la carpeta del uid con MIME correcto', () async {
      final remote = _FakeRemote();
      final service = DefaultGarmentService(remote: remote);

      final photo = await service.storePhoto(
        uid: 'uid-1',
        localPath: '/tmp/foto.png',
        extension: 'png',
      );

      expect(remote.uploadedPath, startsWith('uid-1/'));
      expect(remote.uploadedPath, endsWith('.png'));
      expect(remote.uploadedFile, '/tmp/foto.png');
      expect(remote.uploadedContentType, 'image/png');
      expect(photo.signedUrl, contains(remote.uploadedPath!));
      expect(photo.storagePath, remote.uploadedPath);
    });

    test('rechaza extensiones no admitidas con motivo', () async {
      final service = DefaultGarmentService(remote: _FakeRemote());
      expect(
        () => service.storePhoto(
          uid: 'uid-1',
          localPath: '/tmp/x.gif',
          extension: 'gif',
        ),
        throwsA(
          isA<GarmentServiceException>().having(
            (e) => e.message,
            'message',
            WardrobeMessages.unsupportedImage,
          ),
        ),
      );
    });

    test('normaliza fallo de subida', () async {
      final service = DefaultGarmentService(
        remote: _FakeRemote(uploadError: Exception('network')),
      );
      expect(
        () => service.storePhoto(
          uid: 'uid-1',
          localPath: '/tmp/x.jpg',
          extension: 'jpg',
        ),
        throwsA(isA<GarmentServiceException>()),
      );
    });
  });

  group('DefaultGarmentService.insertGarment / removeStoredPhoto (RF-205)', () {
    test(
      'inserta con UID de sesión, sin id/fechas y devuelve la fila',
      () async {
        final remote = _FakeRemote();
        final service = DefaultGarmentService(remote: remote);

        final garment = await service.insertGarment(
          uid: 'uid-1',
          photoPath: 'uid-1/foto.png',
          categoria: 'calzado',
          color: 'negro',
          esFavorita: true,
        );

        expect(remote.insertCalls, 1);
        expect(remote.insertUid, 'uid-1');
        expect(remote.insertPhotoPath, 'uid-1/foto.png');
        expect(garment.id, 'g-1');
        expect(garment.photoPath, 'uid-1/foto.png');
        final payload = remote.insertPayload!;
        expect(payload.containsKey('user_id'), isTrue);
        expect(payload.containsKey('photo_path'), isTrue);
        expect(payload.containsKey('categoria'), isTrue);
        expect(payload.containsKey('color'), isTrue);
        expect(payload.containsKey('es_favorita'), isTrue);
        expect(payload.containsKey('id'), isFalse);
        expect(payload.containsKey('created_at'), isFalse);
        expect(payload.containsKey('estilo'), isFalse);
      },
    );

    test('rechaza UID, ruta o categoría vacíos sin tocar la base', () async {
      final remote = _FakeRemote();
      final service = DefaultGarmentService(remote: remote);

      expect(
        () => service.insertGarment(
          uid: '',
          photoPath: 'uid-1/a.jpg',
          categoria: ' Vestidos ',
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
        () => service.insertGarment(
          uid: 'uid-1',
          photoPath: '',
          categoria: 'Vestidos',
        ),
        throwsA(isA<GarmentServiceException>()),
      );
      expect(
        () => service.insertGarment(
          uid: 'uid-1',
          photoPath: 'uid-1/a.jpg',
          categoria: '   ',
        ),
        throwsA(
          isA<GarmentServiceException>().having(
            (e) => e.message,
            'message',
            WardrobeMessages.categoryRequired,
          ),
        ),
      );
      expect(remote.insertCalls, 0);
    });

    test('normaliza fallo del INSERT y expone compensated remove', () async {
      final remote = _FakeRemote(insertError: Exception('network failed'));
      final service = DefaultGarmentService(remote: remote);
      expect(
        () => service.insertGarment(
          uid: 'uid-1',
          photoPath: 'uid-1/a.jpg',
          categoria: 'Shorts',
        ),
        throwsA(
          isA<GarmentServiceException>().having(
            (e) => e.message,
            'message',
            WardrobeMessages.registerNetwork,
          ),
        ),
      );

      await service.removeStoredPhoto('uid-1/a.jpg');
      expect(remote.removeCalls, 1);
      expect(remote.removedPaths, <String>['uid-1/a.jpg']);
    });

    test('fallo del rollback nunca se reporta como éxito', () async {
      final remote = _FakeRemote(removeError: Exception('storage'));
      final service = DefaultGarmentService(remote: remote);
      expect(
        () => service.removeStoredPhoto('uid-1/a.jpg'),
        throwsA(
          isA<GarmentServiceException>().having(
            (e) => e.message,
            'message',
            WardrobeMessages.rollbackError,
          ),
        ),
      );
    });
  });
}

class _ThrowingRemote extends GarmentRemote {
  @override
  Future<List<Map<String, dynamic>>> selectMine(String uid) async =>
      throw Exception('network');

  @override
  Future<String> uploadFile({
    required String path,
    required String filePath,
    required String contentType,
  }) async => throw Exception('network');

  @override
  Future<String> signedUrl(String path, int expiresInSeconds) async =>
      throw Exception('network');
}
