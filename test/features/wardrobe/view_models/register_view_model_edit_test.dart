import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';

const _originalPhoto = 'uid-1/original.jpg';
const _newPhotoPath = 'uid-1/12345_987.png';

class _EditService extends GarmentService {
  _EditService({
    this.failUpdate = false,
    this.failRemoveOld = false,
    this.failRemoveNew = false,
  });

  final bool failUpdate;
  final bool failRemoveOld;
  final bool failRemoveNew;
  int updateCalls = 0;
  int insertCalls = 0;
  String? lastUid;
  String? lastId;
  Map<String, dynamic>? lastCampos;
  final List<String> removedPaths = <String>[];

  @override
  Future<List<Garment>> listMine(String uid) async => const <Garment>[];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();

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
  }) async {
    insertCalls++;
    throw StateError('P16 no debe insertar');
  }

  @override
  Future<Garment> updateGarment({
    required String uid,
    required String id,
    required Map<String, dynamic> campos,
  }) async {
    updateCalls++;
    lastUid = uid;
    lastId = id;
    lastCampos = Map<String, dynamic>.from(campos);
    if (failUpdate) {
      throw const GarmentServiceException(WardrobeMessages.editError);
    }
    return Garment.fromMap(<String, dynamic>{
      'id': id,
      'photo_path': campos['photo_path'] ?? _originalPhoto,
      'categoria': campos['categoria'] ?? 'calzado',
      'es_favorita': campos['es_favorita'] ?? false,
      'activa': true,
      'created_at': '2026-11-21T10:00:00Z',
    });
  }

  @override
  Future<void> removeStoredPhoto(String path) async {
    removedPaths.add(path);
    if (failRemoveOld && path == _originalPhoto) {
      throw Exception('storage');
    }
    if (failRemoveNew && path == _newPhotoPath) {
      throw Exception('storage');
    }
  }
}

Garment _garment() => Garment.fromMap(<String, dynamic>{
  'id': 'g-1',
  'photo_path': _originalPhoto,
  'categoria': 'calzado',
  'nombre_etiqueta': 'Tenis azules',
  'subcategoria': 'tenis',
  'estilo': 'deportivo',
  'clima': 'templado',
  'ocasiones': <String>['diario'],
  'color_dominante': 'azul',
  'color': 'azul',
  'es_favorita': true,
  'created_at': '2026-11-21T10:00:00Z',
  'activa': true,
});

void main() {
  group('RegisterViewModel en modo edición (P16 / RF-210)', () {
    test('precarga metadatos y guarda con UPDATE del uid de sesión', () async {
      final service = _EditService();
      final vm = RegisterViewModel.forEdit(
        garmentService: service,
        uid: 'uid-sesion',
        garment: _garment(),
      );

      expect(vm.isEditing, isTrue);
      expect(vm.form.categoria, 'calzado');
      expect(vm.form.nombreEtiqueta, 'Tenis azules');
      expect(vm.form.esFavorita, isTrue);
      // El color guardado se conserva: no hay detección automática.
      expect(vm.form.colorDominante, 'azul');

      expect(await vm.save(), isTrue);
      expect(service.updateCalls, 1);
      expect(service.insertCalls, 0);
      expect(service.lastUid, 'uid-sesion');
      expect(service.lastId, 'g-1');
      expect(service.lastCampos!.containsKey('photo_path'), isFalse);
      expect(service.removedPaths, isEmpty);
      expect(vm.status, RegisterState.exito);
    });

    test(
      'con foto nueva: UPDATE incluye photo_path y borra solo la antigua',
      () async {
        final service = _EditService();
        final vm = RegisterViewModel.forEdit(
          garmentService: service,
          uid: 'uid-sesion',
          garment: _garment(),
        );
        vm.setNewPhoto(
          const PreparedPhoto(
            localPath: '/tmp/nuevo.png',
            storagePath: _newPhotoPath,
            signedUrl: 'https://firmado/nuevo',
          ),
        );

        expect(await vm.save(), isTrue);
        expect(service.lastCampos!['photo_path'], _newPhotoPath);
        expect(service.removedPaths, <String>[_originalPhoto]);
        expect(service.insertCalls, 0);
        expect(vm.status, RegisterState.exito);
      },
    );

    test(
      'falla el UPDATE: rollback borra la nueva y conserva la original',
      () async {
        final service = _EditService(failUpdate: true);
        final vm = RegisterViewModel.forEdit(
          garmentService: service,
          uid: 'uid-sesion',
          garment: _garment(),
        );
        vm.setNewPhoto(
          const PreparedPhoto(
            localPath: '/tmp/nuevo.png',
            storagePath: _newPhotoPath,
            signedUrl: 'https://firmado/nuevo',
          ),
        );

        expect(await vm.save(), isFalse);
        expect(vm.status, RegisterState.error);
        expect(service.removedPaths, <String>[_newPhotoPath]);
        expect(service.removedPaths, isNot(contains(_originalPhoto)));
        expect(vm.errorMessage, WardrobeMessages.editError);
        expect(vm.rollbackFailed, isFalse);
      },
    );

    test(
      'falla también la compensación: se informa sin simular éxito',
      () async {
        final service = _EditService(failUpdate: true, failRemoveNew: true);
        final vm = RegisterViewModel.forEdit(
          garmentService: service,
          uid: 'uid-sesion',
          garment: _garment(),
        );
        vm.setNewPhoto(
          const PreparedPhoto(
            localPath: '/tmp/nuevo.png',
            storagePath: _newPhotoPath,
            signedUrl: 'https://firmado/nuevo',
          ),
        );

        expect(await vm.save(), isFalse);
        expect(vm.rollbackFailed, isTrue);
        expect(vm.errorMessage, contains(WardrobeMessages.rollbackError));
      },
    );

    test('sin cambio de foto, un fallo del UPDATE no borra nada', () async {
      final service = _EditService(failUpdate: true);
      final vm = RegisterViewModel.forEdit(
        garmentService: service,
        uid: 'uid-sesion',
        garment: _garment(),
      );
      expect(await vm.save(), isFalse);
      expect(service.removedPaths, isEmpty);
      expect(vm.errorMessage, WardrobeMessages.editError);
    });

    test(
      'fallo al borrar la antigua conserva fila y foto y lo reporta',
      () async {
        final service = _EditService(failRemoveOld: true);
        final vm = RegisterViewModel.forEdit(
          garmentService: service,
          uid: 'uid-sesion',
          garment: _garment(),
        );
        vm.setNewPhoto(
          const PreparedPhoto(
            localPath: '/tmp/nuevo.png',
            storagePath: _newPhotoPath,
            signedUrl: 'https://firmado/nuevo',
          ),
        );

        expect(await vm.save(), isTrue);
        expect(vm.orphanCleanupPending, isTrue);
        expect(vm.errorMessage, isNull);
      },
    );

    test(
      '«Conservar la foto actual» descarta la nueva y reintento es UPDATE',
      () async {
        final service = _EditService();
        final vm = RegisterViewModel.forEdit(
          garmentService: service,
          uid: 'uid-sesion',
          garment: _garment(),
        );
        vm.setNewPhoto(
          const PreparedPhoto(
            localPath: '/tmp/nuevo.png',
            storagePath: _newPhotoPath,
            signedUrl: 'https://firmado/nuevo',
          ),
        );
        vm.clearNewPhoto();
        expect(vm.newPhoto, isNull);
        expect(vm.previewPhoto.storagePath, _originalPhoto);

        await vm.save();
        await vm.retry();
        expect(service.updateCalls, 2);
        expect(service.insertCalls, 0);
      },
    );
  });
}
