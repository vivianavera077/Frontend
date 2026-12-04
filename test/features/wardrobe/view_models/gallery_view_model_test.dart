import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/gallery_view_model.dart';

class _FakePicker implements PhotoPickerPort {
  _FakePicker({this.permission = PhotoPermission.granted, this.result});

  PhotoPermission permission;
  PhotoPickResult? result;

  @override
  Future<PhotoPermission> requestCameraPermission() async => permission;

  @override
  Future<PhotoPermission> requestGalleryPermission() async => permission;

  @override
  Future<PhotoPickResult> takePhoto() async =>
      result ?? const PhotoPickResult(PhotoPickStatus.cancelled);

  @override
  Future<PhotoPickResult> pickFromGallery() async =>
      result ?? const PhotoPickResult(PhotoPickStatus.cancelled);

  @override
  Future<void> openSettings() async {}
}

class _FakeService extends GarmentService {
  @override
  Future<List<Garment>> listMine(String uid) async => const [];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) async => PreparedPhoto(
    localPath: localPath,
    storagePath: '$uid/y.$extension',
    signedUrl: 'https://firmado',
  );
}

GalleryViewModel _vm(_FakePicker picker) => GalleryViewModel(
  picker: picker,
  garmentService: _FakeService(),
  uid: 'uid-1',
);

void main() {
  test('permiso concedido habilita el selector', () async {
    final vm = _vm(_FakePicker());
    await vm.start();
    expect(vm.status, GalleryState.selecting);
  });

  test('permiso denegado explica el motivo', () async {
    final vm = _vm(_FakePicker(permission: PhotoPermission.denied));
    await vm.start();
    expect(vm.status, GalleryState.denied);
    expect(vm.message, WardrobeMessages.galleryDenied);
  });

  test('seleccionar muestra vista previa y usar devuelve la foto', () async {
    final picker = _FakePicker(
      result: const PhotoPickResult(
        PhotoPickStatus.picked,
        localPath: '/tmp/galeria.jpg',
        extension: 'jpg',
      ),
    );
    final vm = _vm(picker);
    await vm.start();
    await vm.pick();
    expect(vm.status, GalleryState.previewing);

    final prepared = await vm.confirm();
    expect(prepared?.storagePath, 'uid-1/y.jpg');
  });

  test('imagen no admitida informa motivo y permite elegir otra', () async {
    final picker = _FakePicker(
      result: const PhotoPickResult(
        PhotoPickStatus.unsupported,
        message: WardrobeMessages.unsupportedImage,
      ),
    );
    final vm = _vm(picker);
    await vm.start();
    await vm.pick();
    expect(vm.status, GalleryState.unsupported);
    expect(vm.message, WardrobeMessages.unsupportedImage);

    vm.chooseAnother();
    expect(vm.status, GalleryState.selecting);
  });

  test('cancelar vuelve al selector sin borrar el permiso', () async {
    final vm = _vm(_FakePicker());
    await vm.start();
    vm.cancel();
    expect(vm.status, GalleryState.selecting);
  });

  test('recuperar original devuelve la foto sin recortar', () async {
    final original = Uint8List.fromList(const <int>[1, 3, 5, 7]);
    final picker = _FakePicker(
      result: PhotoPickResult(
        PhotoPickStatus.picked,
        localPath: '/tmp/galeria.jpg',
        extension: 'jpg',
        bytes: original,
      ),
    );
    final vm = _vm(picker);
    await vm.start();
    await vm.pick();
    expect(vm.canRestoreOriginal, isTrue);

    await vm.applyCroppedBytes(Uint8List.fromList(const <int>[8, 8]));
    expect(vm.preview!.bytes, isNot(original));

    await vm.restoreOriginal();
    expect(vm.status, GalleryState.previewing);
    expect(vm.preview!.bytes, original);
    expect(vm.preparedPhoto, isNull);
  });

  test('elegir otra descarta el original cacheado', () async {
    final original = Uint8List.fromList(const <int>[9, 9]);
    final picker = _FakePicker(
      result: PhotoPickResult(
        PhotoPickStatus.picked,
        localPath: '/tmp/x.jpg',
        extension: 'jpg',
        bytes: original,
      ),
    );
    final vm = _vm(picker);
    await vm.start();
    await vm.pick();
    vm.chooseAnother();
    expect(vm.status, GalleryState.selecting);
    expect(vm.canRestoreOriginal, isFalse);
    await vm.restoreOriginal();
    expect(vm.preview, isNull);
  });
}
