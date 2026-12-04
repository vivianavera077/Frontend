import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/deactivate_view_model.dart';
import 'package:stylemate/features/wardrobe/view_models/favorite_view_model.dart';

class _ActionsService extends GarmentService {
  _ActionsService({this.error});

  final Object? error;
  Completer<void>? gate;
  int calls = 0;
  String? lastUid;
  String? lastId;
  Map<String, dynamic>? lastCampos;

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
    calls++;
    lastUid = uid;
    lastId = id;
    lastCampos = Map<String, dynamic>.from(campos);
    if (gate != null) {
      await gate!.future;
    }
    if (error != null) {
      throw error!;
    }
    return Garment.fromMap(<String, dynamic>{
      'id': id,
      'photo_path': 'uid-1/g.jpg',
      'categoria': 'faldas',
      'es_favorita': campos['es_favorita'] ?? false,
      'activa': campos['activa'] ?? true,
      'created_at': '2026-11-21T10:00:00Z',
    });
  }
}

Garment _garment({bool favorite = false, String? photoUrl}) =>
    Garment.fromMap(<String, dynamic>{
      'id': 'g-1',
      'photo_path': 'uid-1/g.jpg',
      'categoria': 'faldas',
      'es_favorita': favorite,
      'created_at': '2026-11-21T10:00:00Z',
      'activa': true,
    }, photoUrl: photoUrl);

void main() {
  group('FavoriteViewModel (RF-212)', () {
    test('lee el estado previo, escribe el contrario y notifica', () async {
      final service = _ActionsService();
      Garment? updated;
      final vm = FavoriteViewModel(
        garmentService: service,
        uid: 'uid-sesion',
        initialGarment: _garment(),
        onUpdated: (g) => updated = g,
      );

      expect(await vm.toggle(), isTrue);
      expect(service.lastUid, 'uid-sesion');
      expect(service.lastId, 'g-1');
      expect(service.lastCampos, <String, dynamic>{'es_favorita': true});
      expect(vm.esFavorita, isTrue);
      expect(updated, isNotNull);

      await vm.toggle();
      expect(service.lastCampos, <String, dynamic>{'es_favorita': false});
      expect(vm.esFavorita, isFalse);
    });

    test(
      'conserva la URL firmada tras el toggle (la foto no desaparece)',
      () async {
        const url = 'https://firmada.example/uid-1/g.jpg?token=abc';
        // El servicio de UPDATE no devuelve fotoUrl (fake homónimo arriba): el
        // ViewModel debe conservar la URL firmada que ya tenía la prenda.
        final vm = FavoriteViewModel(
          garmentService: _ActionsService(),
          uid: 'uid-sesion',
          initialGarment: _garment(photoUrl: url),
        );

        expect(vm.garment.photoUrl, url);
        expect(await vm.toggle(), isTrue);
        expect(vm.esFavorita, isTrue);
        expect(vm.garment.photoUrl, url);
      },
    );

    test('doble toggle durante la carga se ignora', () async {
      final service = _ActionsService()..gate = Completer<void>();
      final vm = FavoriteViewModel(
        garmentService: service,
        uid: 'uid-sesion',
        initialGarment: _garment(),
      );

      final first = vm.toggle();
      expect(vm.isLoading, isTrue);
      final second = await vm.toggle();
      expect(second, isFalse);
      service.gate!.complete();
      await first;
      expect(service.calls, 1);
      expect(vm.esFavorita, isTrue);
    });

    test('fallo conserva el estado anterior y expone el error', () async {
      final vm = FavoriteViewModel(
        garmentService: _ActionsService(error: Exception('sin red')),
        uid: 'uid-sesion',
        initialGarment: _garment(favorite: true),
      );
      expect(await vm.toggle(), isFalse);
      expect(vm.esFavorita, isTrue);
      expect(vm.hasError, isTrue);
      expect(vm.errorMessage, WardrobeMessages.favoriteError);
    });

    test('sin sesión no consulta el servicio', () async {
      final service = _ActionsService();
      final vm = FavoriteViewModel(
        garmentService: service,
        uid: '',
        initialGarment: _garment(),
      );
      expect(await vm.toggle(), isFalse);
      expect(service.calls, 0);
      expect(vm.errorMessage, WardrobeMessages.noSession);
    });
  });

  group('DeactivateViewModel (RF-211)', () {
    test('confirma la baja con uid de sesión y pasa a éxito', () async {
      final service = _ActionsService();
      final vm = DeactivateViewModel(
        garmentService: service,
        uid: 'uid-sesion',
        garment: _garment(),
      );

      expect(vm.state, DeactivateState.confirmacion);
      expect(await vm.confirm(), isTrue);
      expect(service.lastUid, 'uid-sesion');
      expect(service.lastId, 'g-1');
      expect(service.lastCampos, <String, dynamic>{'activa': false});
      expect(vm.state, DeactivateState.exito);
    });

    test(
      'fallo permite reintentar sin duplicar confirmaciones en curso',
      () async {
        final service = _ActionsService()..gate = Completer<void>();
        final vm = DeactivateViewModel(
          garmentService: service,
          uid: 'uid-sesion',
          garment: _garment(),
        );
        final first = vm.confirm();
        expect(vm.isBajando, isTrue);
        expect(await vm.confirm(), isFalse);
        service.gate!.complete();
        expect(await first, isTrue);
        expect(service.calls, 1);

        final failing = DeactivateViewModel(
          garmentService: _ActionsService(error: Exception('sin red')),
          uid: 'uid-sesion',
          garment: _garment(),
        );
        expect(await failing.confirm(), isFalse);
        expect(failing.state, DeactivateState.error);
        expect(failing.errorMessage, WardrobeMessages.deactivateError);
        expect(await failing.retry(), isFalse);
      },
    );

    test('cancelar vuelve a confirmación sin escribir en la base', () async {
      final service = _ActionsService();
      final vm = DeactivateViewModel(
        garmentService: service,
        uid: 'uid-sesion',
        garment: _garment(),
      );
      vm.cancel();
      expect(vm.state, DeactivateState.confirmacion);
      expect(service.calls, 0);
    });
  });
}
