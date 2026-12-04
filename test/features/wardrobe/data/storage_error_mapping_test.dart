import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Comprueba que `uploadBytes` es un miembro del puerto y no una extensión:
/// con la extensión antigua la llamada con tipo estático [GarmentRemote]
/// resolvía en compilación a `uploadFile`, que en Web lanza el stub nativo.
class _DispatchRemote extends GarmentRemote {
  int fileCalls = 0;
  int byteCalls = 0;

  @override
  Future<List<Map<String, dynamic>>> selectMine(String uid) async => const [];

  @override
  Future<String> uploadFile({
    required String path,
    required String filePath,
    required String contentType,
  }) async {
    fileCalls++;
    return 'file';
  }

  @override
  Future<String> uploadBytes({
    required String path,
    required String filePath,
    required Uint8List bytes,
    required String contentType,
  }) async {
    byteCalls++;
    return 'bytes';
  }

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
  }) => throw UnimplementedError('No usado en esta prueba de despacho.');

  @override
  Future<void> removeStoredPhoto(String path) async {}
}

class _DispatchService extends GarmentService {
  int photoCalls = 0;
  int bytesCalls = 0;

  @override
  Future<List<Garment>> listMine(String uid) async => const [];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) async {
    photoCalls++;
    return PreparedPhoto(
      localPath: localPath,
      storagePath: '$uid/x.$extension',
      signedUrl: 'firmado',
    );
  }

  @override
  Future<PreparedPhoto> storePhotoBytes({
    required String uid,
    required String localPath,
    required String extension,
    required Uint8List bytes,
  }) async {
    bytesCalls++;
    return storePhoto(uid: uid, localPath: localPath, extension: extension);
  }

  @override
  Future<Garment> insertGarment({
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
  }) => throw UnimplementedError('No usado en esta prueba de despacho.');

  @override
  Future<void> removeStoredPhoto(String path) async {}
}

class _ThrowingStorageRemote extends GarmentRemote {
  _ThrowingStorageRemote(this.error);

  final Object error;

  @override
  Future<List<Map<String, dynamic>>> selectMine(String uid) async => const [];

  @override
  Future<String> uploadFile({
    required String path,
    required String filePath,
    required String contentType,
  }) async => throw error;

  @override
  Future<String> signedUrl(String path, int expiresInSeconds) async => path;
}

void main() {
  group('mapGarmentUploadError', () {
    test('403/401 explica permiso de la cuenta', () {
      for (final code in ['401', '403']) {
        expect(
          mapGarmentUploadError(
            StorageException('new row violates policy', statusCode: code),
          ),
          WardrobeMessages.uploadForbidden,
        );
      }
    });

    test('413 explica límite de tamaño', () {
      expect(
        mapGarmentUploadError(
          const StorageException('too large', statusCode: '413'),
        ),
        WardrobeMessages.uploadTooLarge,
      );
    });

    test('404 y 409 explican espacio inexistente y nombre repetido', () {
      expect(
        mapGarmentUploadError(
          const StorageException('not found', statusCode: '404'),
        ),
        WardrobeMessages.uploadStorageMissing,
      );
      expect(
        mapGarmentUploadError(
          const StorageException('duplicate', statusCode: '409'),
        ),
        WardrobeMessages.uploadConflict,
      );
    });

    test('error de red y 5xx explican conexión/servicio', () {
      expect(
        mapGarmentUploadError(Exception('Failed to fetch')),
        WardrobeMessages.uploadNetwork,
      );
      expect(
        mapGarmentUploadError(
          const StorageException('down', statusCode: '500'),
        ),
        WardrobeMessages.uploadServer,
      );
    });

    test('unknown conserva el mensaje genérico', () {
      expect(
        mapGarmentUploadError(Exception('otro')),
        WardrobeMessages.uploadError,
      );
    });
  });

  group('TASK-007 causas reales de la subida en Web', () {
    test(
      'uploadBytes llega al adaptador real por el tipo del puerto',
      () async {
        final remote = _DispatchRemote();
        final GarmentRemote puerto = remote;

        final result = await puerto.uploadBytes(
          path: 'uid/x.png',
          filePath: 'blob:foto',
          bytes: Uint8List(4),
          contentType: 'image/png',
        );

        expect(result, 'bytes');
        expect(remote.byteCalls, 1);
        expect(remote.fileCalls, 0);
      },
    );

    test(
      'storePhotoBytes llega al servicio real por el tipo del puerto',
      () async {
        final service = _DispatchService();
        final GarmentService puerto = service;

        await puerto.storePhotoBytes(
          uid: 'uid',
          localPath: 'blob:foto',
          extension: 'jpg',
          bytes: Uint8List(4),
        );

        expect(service.bytesCalls, 1);
        expect(service.photoCalls, 1);
      },
    );

    test('StorageException se traduce al subir la foto', () async {
      final service = DefaultGarmentService(
        remote: _ThrowingStorageRemote(
          const StorageException('denegado', statusCode: '403'),
        ),
      );

      expect(
        () => service.storePhoto(
          uid: 'uid',
          localPath: '/tmp/x.jpg',
          extension: 'jpg',
        ),
        throwsA(
          isA<GarmentServiceException>().having(
            (e) => e.message,
            'message',
            WardrobeMessages.uploadForbidden,
          ),
        ),
      );
    });
  });
}
