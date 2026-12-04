import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/capture_view_model.dart';

class _FakePicker implements PhotoPickerPort {
  _FakePicker({this.permission = PhotoPermission.granted, this.result});

  PhotoPermission permission;
  PhotoPickResult? result;
  int settingsCalls = 0;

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
  Future<void> openSettings() async {
    settingsCalls++;
  }
}

class _FakeService extends GarmentService {
  _FakeService({this.error});

  final Object? error;
  int calls = 0;

  @override
  Future<List<Garment>> listMine(String uid) async => const [];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) async {
    calls++;
    if (error != null) {
      throw error!;
    }
    return PreparedPhoto(
      localPath: localPath,
      storagePath: '$uid/x.$extension',
      signedUrl: 'https://firmado',
    );
  }
}

CaptureViewModel _vm(_FakePicker picker, _FakeService service) =>
    CaptureViewModel(picker: picker, garmentService: service, uid: 'uid-1');

void main() {
  test('permiso concedido habilita la captura', () async {
    final vm = _vm(_FakePicker(), _FakeService());
    await vm.start();
    expect(vm.status, CaptureState.ready);
  });

  test('permiso denegado explica el motivo y no cierra', () async {
    final picker = _FakePicker(permission: PhotoPermission.permanentlyDenied);
    final vm = _vm(picker, _FakeService());
    await vm.start();
    expect(vm.status, CaptureState.denied);
    expect(vm.message, WardrobeMessages.cameraDenied);
    await vm.openSettings();
    expect(picker.settingsCalls, 1);
  });

  test('capturar muestra vista previa y repetir la descarta', () async {
    final picker = _FakePicker(
      result: const PhotoPickResult(
        PhotoPickStatus.picked,
        localPath: '/tmp/foto.jpg',
        extension: 'jpg',
      ),
    );
    final vm = _vm(picker, _FakeService());
    await vm.start();
    await vm.capture();
    expect(vm.status, CaptureState.reviewing);
    expect(vm.preview?.localPath, '/tmp/foto.jpg');

    vm.retake();
    expect(vm.status, CaptureState.ready);
    expect(vm.preview, isNull);
  });

  test('formato no admitido informa el motivo', () async {
    final picker = _FakePicker(
      result: const PhotoPickResult(
        PhotoPickStatus.unsupported,
        message: WardrobeMessages.unsupportedImage,
      ),
    );
    final vm = _vm(picker, _FakeService());
    await vm.start();
    await vm.capture();
    expect(vm.status, CaptureState.error);
    expect(vm.message, WardrobeMessages.unsupportedImage);
  });

  test('confirmar sube la foto y devuelve el resultado listo', () async {
    final picker = _FakePicker(
      result: const PhotoPickResult(
        PhotoPickStatus.picked,
        localPath: '/tmp/foto.png',
        extension: 'png',
      ),
    );
    final service = _FakeService();
    final vm = _vm(picker, service);
    await vm.start();
    await vm.capture();
    final prepared = await vm.confirm();

    expect(service.calls, 1);
    expect(prepared?.storagePath, 'uid-1/x.png');
    expect(vm.preparedPhoto, isNotNull);
  });

  test('fallo de subida deja error sin perder la vista previa', () async {
    final picker = _FakePicker(
      result: const PhotoPickResult(
        PhotoPickStatus.picked,
        localPath: '/tmp/foto.jpg',
        extension: 'jpg',
      ),
    );
    final vm = _vm(
      picker,
      _FakeService(error: const GarmentServiceException('fallo')),
    );
    await vm.start();
    await vm.capture();
    final prepared = await vm.confirm();

    expect(prepared, isNull);
    expect(vm.status, CaptureState.error);
    expect(vm.preview, isNotNull);
  });

  test('recuperar original restaura los bytes previos al recorte', () async {
    final original = Uint8List.fromList(const <int>[1, 2, 3, 4]);
    final picker = _FakePicker(
      result: PhotoPickResult(
        PhotoPickStatus.picked,
        localPath: '/tmp/original.jpg',
        extension: 'jpg',
        bytes: original,
      ),
    );
    final vm = _vm(picker, _FakeService());
    await vm.start();
    await vm.capture();
    expect(vm.originalBytes, original);
    expect(vm.canRestoreOriginal, isTrue);

    await vm.applyCroppedBytes(Uint8List.fromList(const <int>[9, 9, 9]));
    expect(vm.preview!.bytes, isNot(original));

    await vm.restoreOriginal();
    expect(vm.status, CaptureState.reviewing);
    expect(vm.preview!.bytes, original);
    expect(vm.canRestoreOriginal, isTrue);
  });

  test(
    'recuperar original no repite la subida y puede volver a usar la foto',
    () async {
      final original = Uint8List.fromList(const <int>[5, 6, 7, 8]);
      final picker = _FakePicker(
        result: PhotoPickResult(
          PhotoPickStatus.picked,
          localPath: '/tmp/original.png',
          extension: 'png',
          bytes: original,
        ),
      );
      final service = _FakeService();
      final vm = _vm(picker, service);
      await vm.start();
      await vm.capture();
      await vm.applyCroppedBytes(Uint8List.fromList(const <int>[1]));
      await vm.confirm();
      expect(service.calls, 1);

      await vm.restoreOriginal();
      expect(vm.preparedPhoto, isNull);

      final prepared = await vm.confirm();
      expect(service.calls, 2);
      expect(prepared!.bytes, original);
    },
  );

  test(
    'repetir limpia el original cacheado para no mezclar dos fotos',
    () async {
      final original = Uint8List.fromList(const <int>[2, 4, 6]);
      final picker = _FakePicker(
        result: PhotoPickResult(
          PhotoPickStatus.picked,
          localPath: '/tmp/a.jpg',
          extension: 'jpg',
          bytes: original,
        ),
      );
      final vm = _vm(picker, _FakeService());
      await vm.start();
      await vm.capture();
      expect(vm.canRestoreOriginal, isTrue);

      vm.retake();
      expect(vm.status, CaptureState.ready);
      expect(vm.canRestoreOriginal, isFalse);
      await vm.restoreOriginal();
      expect(vm.preview, isNull);
    },
  );
}
