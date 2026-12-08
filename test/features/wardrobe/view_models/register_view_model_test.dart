import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/data/photo_compressor.dart';
import 'package:stylemate/features/wardrobe/data/photo_validator.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';

const PreparedPhoto photo = PreparedPhoto(
  localPath: '/tmp/foto.png',
  storagePath: 'uid-1/foto.png',
  signedUrl: 'https://firmado/foto.png',
);

class _FakeService extends GarmentService {
  _FakeService({this.failTimes = 0, this.removeError = false});

  int failTimes;
  bool removeError;
  int insertCalls = 0;
  int updateCalls = 0;
  int removeCalls = 0;
  String? lastUid;
  String? lastPhotoPath;
  String? lastCategoria;
  String? lastColor;
  bool? lastFavorita;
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
    lastUid = uid;
    lastPhotoPath = photoPath;
    lastCategoria = categoria;
    lastColor = color;
    lastFavorita = esFavorita;
    if (failTimes > 0) {
      failTimes--;
      throw Exception('network');
    }
    return Garment.fromMap(<String, dynamic>{
      'id': 'g-1',
      'photo_path': photoPath,
      'categoria': categoria,
      'es_favorita': esFavorita,
      'created_at': '2026-11-21T10:00:00Z',
    });
  }

  @override
  Future<void> removeStoredPhoto(String path) async {
    removeCalls++;
    removedPaths.add(path);
    if (removeError) {
      throw Exception('storage');
    }
  }

  @override
  Future<Garment> updateGarment({
    required String uid,
    required String id,
    required Map<String, dynamic> campos,
  }) async {
    updateCalls++;
    return Garment.fromMap(<String, dynamic>{
      'id': id,
      'photo_path': 'uid-1/foto.png',
      'categoria': 'calzado',
      'created_at': '2026-11-21T10:00:00Z',
    });
  }
}

class _ValidValidator extends PhotoValidator {
  @override
  PhotoValidationResult validate(
    Uint8List bytes, {
    int maxBytes = PhotoValidator.defaultMaxBytes,
  }) => const PhotoValidationResult(PhotoValidationStatus.valid);
}

class _BadValidator extends PhotoValidator {
  @override
  PhotoValidationResult validate(
    Uint8List bytes, {
    int maxBytes = PhotoValidator.defaultMaxBytes,
  }) => const PhotoValidationResult(
    PhotoValidationStatus.unsupported,
    message: WardrobeMessages.unsupportedImage,
  );
}

class _CountingCompressor extends PhotoCompressor {
  int calls = 0;

  @override
  Future<Uint8List> compress(
    Uint8List bytes, {
    required String extension,
  }) async {
    calls++;
    return bytes;
  }
}

RegisterViewModel _vmFor(
  _FakeService service, {
  String uid = 'uid-1',
  bool uploadedInThisFlow = false,
  PhotoValidator? validator,
  PhotoCompressor? compressor,
  Uint8List? bytes,
}) => RegisterViewModel(
  garmentService: service,
  uid: uid,
  photo: photo,
  photoBytes: bytes,
  validator: validator,
  compressor: compressor,
  uploadedInThisFlow: uploadedInThisFlow,
);

void main() {
  group('RegisterViewModel (RF-204/205/206)', () {
    test('categoría vacía aborta sin insertar', () async {
      final service = _FakeService();
      final vm = _vmFor(service);
      addTearDown(vm.dispose);

      final ok = await vm.save();

      expect(ok, isFalse);
      expect(vm.status, RegisterState.error);
      expect(vm.errorMessage, WardrobeMessages.categoryRequired);
      expect(service.insertCalls, 0);
    });

    test('en edición, categoría vacía tampoco actualiza', () async {
      final service = _FakeService();
      final vm = RegisterViewModel.forEdit(
        garmentService: service,
        uid: 'uid-1',
        garment: Garment.fromMap(<String, dynamic>{
          'id': 'g-1',
          'photo_path': 'uid-1/g.png',
          'categoria': 'calzado',
          'created_at': '2026-11-21T10:00:00Z',
        }).copyWith(categoria: ''),
      );
      addTearDown(vm.dispose);

      final ok = await vm.save();

      expect(ok, isFalse);
      expect(vm.status, RegisterState.error);
      expect(vm.errorMessage, WardrobeMessages.categoryRequired);
      expect(service.updateCalls, 0);
      expect(service.insertCalls, 0);
    });

    test(
      'flujo válido valida, comprime y guarda con el UID de sesión',
      () async {
        final service = _FakeService();
        final compressor = _CountingCompressor();
        final vm =
            _vmFor(
                service,
                validator: _ValidValidator(),
                compressor: compressor,
                bytes: Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF]),
              )
              ..setCategoria('calzado')
              ..setColor(' rojo ')
              ..setFavorita(true);
        addTearDown(vm.dispose);

        final ok = await vm.save();

        expect(ok, isTrue);
        expect(vm.status, RegisterState.exito);
        expect(compressor.calls, 1);
        expect(service.insertCalls, 1);
        expect(service.lastUid, 'uid-1');
        expect(service.lastPhotoPath, photo.storagePath);
        expect(service.lastCategoria, 'calzado');
        expect(service.lastColor, 'rojo');
        expect(service.lastFavorita, isTrue);
        expect(service.removeCalls, 0);
      },
    );

    test(
      'foto pendiente reutilizada: fallo del INSERT no borra la foto',
      () async {
        final service = _FakeService(failTimes: 1);
        final vm = _vmFor(service)..setCategoria('vestidos');
        addTearDown(vm.dispose);

        expect(await vm.save(), isFalse);
        expect(vm.status, RegisterState.error);
        expect(service.removeCalls, 0);

        // Reintento exitoso: una sola fila creada, sin duplicado previo.
        expect(await vm.retry(), isTrue);
        expect(vm.status, RegisterState.exito);
        expect(service.insertCalls, 2);
        expect(service.removeCalls, 0);
      },
    );

    test('foto subida en este flujo: rollback borra solo esa ruta', () async {
      final service = _FakeService(failTimes: 1);
      final vm = _vmFor(service, uploadedInThisFlow: true)
        ..setCategoria('faldas');
      addTearDown(vm.dispose);

      expect(await vm.save(), isFalse);
      expect(service.removeCalls, 1);
      expect(service.removedPaths, <String>[photo.storagePath]);
      expect(vm.rollbackFailed, isFalse);
    });

    test('rollback fallido se informa sin simular éxito', () async {
      final service = _FakeService(failTimes: 1, removeError: true);
      final vm = _vmFor(service, uploadedInThisFlow: true)
        ..setCategoria('faldas');
      addTearDown(vm.dispose);

      expect(await vm.save(), isFalse);
      expect(vm.status, RegisterState.error);
      expect(vm.rollbackFailed, isTrue);
      expect(vm.errorMessage, contains(WardrobeMessages.rollbackError));
    });

    test('contenido inválido o compresión fallida no insertan', () async {
      final badService = _FakeService();
      final bad = _vmFor(
        badService,
        validator: _BadValidator(),
        bytes: Uint8List.fromList(<int>[1, 2, 3]),
      )..setCategoria('shorts');
      addTearDown(bad.dispose);
      expect(await bad.save(), isFalse);
      expect(badService.insertCalls, 0);

      final throwingService = _FakeService();
      final throwing = _vmFor(
        throwingService,
        validator: _ValidValidator(),
        compressor: _ThrowingCompressor(),
        bytes: Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF]),
      )..setCategoria('shorts');
      addTearDown(throwing.dispose);
      expect(await throwing.save(), isFalse);
      expect(throwing.errorMessage, WardrobeMessages.compressionError);
      expect(throwingService.insertCalls, 0);
    });

    test('sin sesión aborta antes de insertar', () async {
      final service = _FakeService();
      final vm = _vmFor(service, uid: '')..setCategoria('accesorios');
      addTearDown(vm.dispose);

      expect(await vm.save(), isFalse);
      expect(vm.errorMessage, WardrobeMessages.noSession);
      expect(service.insertCalls, 0);
    });
  });
}

class _ThrowingCompressor extends PhotoCompressor {
  @override
  Future<Uint8List> compress(
    Uint8List bytes, {
    required String extension,
  }) async => throw Exception('fallo inesperado');
}
