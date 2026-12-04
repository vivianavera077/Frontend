import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/services/profile_service.dart';
import 'package:stylemate/features/history/models/repeticion_umbral.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/session/data/session_repository.dart';
import 'package:stylemate/features/session/models/session_status.dart';

class _Sesion implements SessionRepository {
  @override
  SessionStatus initialStatus = SessionStatus.authenticated;

  @override
  ProfileData? currentProfile = const ProfileData(
    userId: 'u-1',
    email: 'a@b.c',
  );

  @override
  Stream<SessionStatus> get statusChanges =>
      const Stream<SessionStatus>.empty();

  @override
  Future<void> signOut() async {}
}

class _Servicio implements ProfileService {
  _Servicio({this.umbral = 7, this.grabar = true});

  int umbral = 7;
  bool grabar;
  final List<int> escritos = <int>[];

  @override
  Future<ProfileRow> fetchOwn(String userId) async =>
      ProfileRow(repeticionUmbralDias: umbral);

  @override
  Future<void> updatePreferences(
    String userId, {
    required String? nombre,
    required List<String> estilos,
    required List<String> colores,
    required String? tono,
    int? repeticionUmbralDias,
  }) async {}

  @override
  Future<int> fetchRepeticionUmbral(String userId) async => umbral;
  @override
  Future<int?> fetchRepeticionUmbralPersistido(String userId) async =>
      await fetchRepeticionUmbral(userId);

  @override
  Future<bool> updateRepeticionUmbral(String userId, int dias) async {
    if (!grabar) {
      return false;
    }
    escritos.add(dias);
    umbral = dias;
    return true;
  }
}

void main() {
  group('RF-609 — umbral de repetición en Perfil', () {
    test('valores cerrados 3/7/14/30 con default 7', () {
      expect(UmbralRepeticion.valores, <int>[3, 7, 14, 30]);
      expect(UmbralRepeticion.predeterminado, 7);
      expect(UmbralRepeticion.etiqueta(14), '14 días');
    });

    test('load lee el valor guardado del servicio', () async {
      final servicio = _Servicio(umbral: 14);
      final vm = ProfileViewModel(
        sessionRepository: _Sesion(),
        profileService: servicio,
      );
      await vm.load();
      expect(vm.status, ProfileLoadStatus.ready);
      expect(vm.repeticionUmbralDias, 14);
      expect(vm.data?.repeticionUmbralDias, 14);
    });

    test('guardar envía el valor elegido al backend', () async {
      final servicio = _Servicio();
      final vm = ProfileViewModel(
        sessionRepository: _Sesion(),
        profileService: servicio,
      );
      await vm.load();
      final ok = await vm.guardarUmbral(30);
      expect(ok, isTrue);
      expect(servicio.escritos, <int>[30]);
      expect(vm.repeticionUmbralDias, 30);
      expect(vm.avisoUmbral, contains('30 días'));
    });

    test('sin columna en BD degrada a 7 sin franja de error', () async {
      final servicio = _Servicio(umbral: 7, grabar: false);
      final vm = ProfileViewModel(
        sessionRepository: _Sesion(),
        profileService: servicio,
      );
      await vm.load();
      expect(vm.repeticionUmbralDias, 7);
      expect(vm.errorMessage, isNull);

      final ok = await vm.guardarUmbral(3);
      expect(ok, isFalse);
      expect(vm.repeticionUmbralDias, 7);
      expect(vm.avisoUmbral, contains('sigue en 7 días'));
      expect(vm.status, ProfileLoadStatus.ready);
    });

    test('un valor fuera del catálogo se descarta', () async {
      final servicio = _Servicio();
      final vm = ProfileViewModel(
        sessionRepository: _Sesion(),
        profileService: servicio,
      );
      await vm.load();
      expect(await vm.guardarUmbral(11), isFalse);
      expect(servicio.escritos, isEmpty);
      expect(vm.repeticionUmbralDias, 7);
    });
  });
}
