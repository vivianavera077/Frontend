import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/capture_view_model.dart';
import 'package:stylemate/features/wardrobe/view_models/gallery_view_model.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';

class _Picker implements PhotoPickerPort {
  _Picker(this.bytes);

  final Uint8List bytes;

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
    bytes: bytes,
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

RegisterViewModel _registro(PreparedPhoto prepared) => RegisterViewModel(
  garmentService: _Service(),
  uid: 'uid-1',
  photo: prepared,
  photoBytes: prepared.bytes,
);

void main() {
  test(
    'cámara: el original recuperado alimenta PreparedPhoto y el registro',
    () async {
      final original = Uint8List.fromList(const <int>[1, 2, 3, 4]);
      final vm = CaptureViewModel(
        picker: _Picker(original),
        garmentService: _Service(),
        uid: 'uid-1',
      );
      await vm.start();
      await vm.capture();
      await vm.applyCroppedBytes(Uint8List.fromList(const <int>[9, 9]));
      await vm.restoreOriginal();

      final prepared = await vm.confirm();
      expect(prepared!.bytes, original);

      final registro = _registro(prepared);
      expect(registro.form.photo, same(prepared));
      expect(registro.status, RegisterState.form);
    },
  );

  test(
    'cámara: los bytes recortados alimentan PreparedPhoto y el registro',
    () async {
      final cropped = Uint8List.fromList(const <int>[7, 7, 7]);
      final vm = CaptureViewModel(
        picker: _Picker(Uint8List.fromList(const <int>[1, 2, 3, 4])),
        garmentService: _Service(),
        uid: 'uid-1',
      );
      await vm.start();
      await vm.capture();
      await vm.applyCroppedBytes(cropped);

      final prepared = await vm.confirm();
      expect(prepared!.bytes, cropped);

      final registro = _registro(prepared);
      expect(registro.form.photo, same(prepared));
      expect(registro.status, RegisterState.form);
    },
  );

  test(
    'galería: el original recuperado llega al registro sin guardar la prenda',
    () async {
      final original = Uint8List.fromList(const <int>[5, 6, 7]);
      final vm = GalleryViewModel(
        picker: _Picker(original),
        garmentService: _Service(),
        uid: 'uid-1',
      );
      await vm.start();
      await vm.pick();
      await vm.applyCroppedBytes(Uint8List.fromList(const <int>[0]));
      await vm.restoreOriginal();

      final prepared = await vm.confirm();
      expect(prepared!.bytes, original);

      final registro = _registro(prepared);
      expect(registro.form.photo, same(prepared));
      expect(registro.status, RegisterState.form);
    },
  );
}
