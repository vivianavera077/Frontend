import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/capture_view_model.dart';
import 'package:stylemate/features/wardrobe/view_models/gallery_view_model.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';

class _Picker implements PhotoPickerPort {
  @override
  Future<PhotoPermission> requestCameraPermission() async =>
      PhotoPermission.granted;

  @override
  Future<PhotoPermission> requestGalleryPermission() async =>
      PhotoPermission.granted;

  @override
  Future<PhotoPickResult> takePhoto() async => PhotoPickResult(
    PhotoPickStatus.picked,
    localPath: '/tmp/foto.jpg',
    extension: 'jpg',
    bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
  );

  @override
  Future<PhotoPickResult> pickFromGallery() async => takePhoto();

  @override
  Future<void> openSettings() async {}
}

class _Service extends GarmentService {
  @override
  Future<List<Garment>> listMine(String uid) async => const <Garment>[];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) async => PreparedPhoto(
    localPath: localPath,
    storagePath: '$uid/x.$extension',
    signedUrl: 'https://firmado',
  );
}

void main() {
  test(
    'cámara: el recorte sustituye la vista previa y llega al registro',
    () async {
      final vm = CaptureViewModel(
        picker: _Picker(),
        garmentService: _Service(),
        uid: 'uid',
      );
      await vm.start();
      await vm.capture();
      final originales = vm.preview!.bytes!;
      final recortados = Uint8List.fromList(const <int>[9, 8, 7]);

      await vm.applyCroppedBytes(recortados);
      expect(vm.preview!.bytes, recortados);
      expect(vm.preview!.bytes, isNot(same(originales)));

      final prepared = await vm.confirm();
      expect(prepared!.bytes, recortados);
    },
  );

  test(
    'galería: el recorte sustituye la vista previa y llega al registro',
    () async {
      final vm = GalleryViewModel(
        picker: _Picker(),
        garmentService: _Service(),
        uid: 'uid',
      );
      await vm.start();
      await vm.pick();
      final recortados = Uint8List.fromList(const <int>[5, 6, 7]);
      await vm.applyCroppedBytes(recortados);

      final prepared = await vm.confirm();
      expect(prepared!.bytes, recortados);
    },
  );

  test('el color se elige manualmente sobre los bytes recortados', () async {
    final recortados = Uint8List.fromList(const <int>[11, 22, 33]);
    final vm = RegisterViewModel(
      garmentService: _Service(),
      uid: 'uid',
      photo: PreparedPhoto(
        localPath: '/tmp/x.jpg',
        storagePath: 'uid/x.jpg',
        signedUrl: 'https://firmado',
      ),
      photoBytes: recortados,
    );

    vm.setColorId('azul');
    expect(vm.form.colorDominante, 'azul');
    expect(vm.form.photo.storagePath, 'uid/x.jpg');
    expect(vm.status, RegisterState.form);
  });
}
