import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';

const _originalPhoto = 'uid/original.jpg';
const _newPhotoPath = 'uid/nuevo.png';
const _newSignedUrl = 'https://firmado/nuevo';

class _EditService extends GarmentService {
  _EditService({this.failUpdate = false});

  final bool failUpdate;
  int updateCalls = 0;
  int insertCalls = 0;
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
    lastCampos = Map<String, dynamic>.from(campos);
    if (failUpdate) {
      throw const GarmentServiceException(WardrobeMessages.editError);
    }
    return Garment.fromMap(<String, dynamic>{
      'id': id,
      'photo_path': campos['photo_path'] ?? _originalPhoto,
      'categoria': 'calzado',
      'es_favorita': campos['es_favorita'] ?? false,
      'created_at': '2026-11-21T10:00:00Z',
      'activa': true,
    });
  }

  @override
  Future<void> removeStoredPhoto(String path) async {
    removedPaths.add(path);
  }
}

Garment _garment() => Garment.fromMap(<String, dynamic>{
  'id': 'g-1',
  'photo_path': _originalPhoto,
  'categoria': 'calzado',
  'subcategoria': 'botas',
  'nombre_etiqueta': 'Botas negras',
  'color': 'Negro',
  'color_dominante': 'negro',
  'es_favorita': true,
  'created_at': '2026-11-21T10:00:00Z',
  'activa': true,
});

PreparedPhoto _newPhoto({Uint8List? bytes}) => PreparedPhoto(
  localPath: '/tmp/nuevo.png',
  storagePath: _newPhotoPath,
  signedUrl: _newSignedUrl,
  bytes: bytes,
);

RegisterViewModel _buildVm(_EditService service) => RegisterViewModel.forEdit(
  garmentService: service,
  uid: 'uid-sesion',
  garment: _garment(),
);

void main() {
  group('RF-222 — reemplazo de foto con color manual, rollback y sin detección', () {
    test('el color elegido a mano hace SOLO UPDATE de la misma fila', () async {
      final service = _EditService();
      final vm = _buildVm(service);
      addTearDown(vm.dispose);

      vm.setNewPhoto(_newPhoto(bytes: Uint8List.fromList(<int>[1, 2, 3, 4])));
      vm.setColorId('rojo');
      expect(vm.form.colorDominante, 'rojo');

      expect(await vm.save(), isTrue);
      expect(service.insertCalls, 0);
      expect(service.updateCalls, 1);
      expect(service.lastCampos!['photo_path'], _newPhotoPath);
      expect(service.lastCampos!['color_dominante'], 'rojo');
      // TASK-085: `garments` no tiene columna `estilos`; solo `estilo`.
      expect(service.lastCampos!.containsKey('estilos'), isFalse);
      expect(service.lastCampos!['estilo'], isNull);
      // Borra solo la antigua y conserva la URL firmada de la nueva.
      expect(service.removedPaths, <String>[_originalPhoto]);
      expect(vm.registeredGarment!.photoPath, _newPhotoPath);
      expect(vm.registeredGarment!.photoUrl, _newSignedUrl);
    });

    test(
      'falla el UPDATE: rollback borra la nueva y conserva la original',
      () async {
        final service = _EditService(failUpdate: true);
        final vm = _buildVm(service);
        addTearDown(vm.dispose);

        vm.setNewPhoto(_newPhoto(bytes: Uint8List.fromList(<int>[9, 8])));
        expect(await vm.save(), isFalse);

        expect(service.updateCalls, 1);
        expect(service.insertCalls, 0);
        expect(service.removedPaths, <String>[_newPhotoPath]);
        expect(service.removedPaths, isNot(contains(_originalPhoto)));
        expect(vm.status, RegisterState.error);
        expect(vm.rollbackFailed, isFalse);
        expect(vm.registeredGarment, isNull);
      },
    );

    test(
      'sin bytes recortados conserva el color guardado y repone igual la foto',
      () async {
        final service = _EditService();
        final vm = _buildVm(service);
        addTearDown(vm.dispose);

        vm.setNewPhoto(_newPhoto());
        expect(await vm.save(), isTrue);

        expect(service.lastCampos!['photo_path'], _newPhotoPath);
        expect(service.removedPaths, <String>[_originalPhoto]);
        expect(vm.form.colorDominante, 'negro');
      },
    );
  });
}
