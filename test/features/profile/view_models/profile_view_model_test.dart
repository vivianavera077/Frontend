import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/services/profile_service.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/session/data/session_repository.dart';
import 'package:stylemate/features/session/models/session_status.dart';

class _FakeSessionRepository implements SessionRepository {
  _FakeSessionRepository({this.currentProfile});

  @override
  SessionStatus initialStatus = SessionStatus.authenticated;

  @override
  ProfileData? currentProfile;

  @override
  Stream<SessionStatus> get statusChanges =>
      const Stream<SessionStatus>.empty();

  @override
  Future<void> signOut() async {}
}

class _FakeProfileService implements ProfileService {
  _FakeProfileService({
    this.row = const ProfileRow(),
    this.fetchError,
    this.saveError,
  });

  final ProfileRow row;
  final Object? fetchError;
  final Object? saveError;

  int fetchCalls = 0;
  int updateCalls = 0;
  String? lastUserId;
  String? lastName;
  List<String>? lastEstilos;
  List<String>? lastColores;
  String? lastTono;
  Completer<void>? pendingUpdate;

  @override
  Future<ProfileRow> fetchOwn(String userId) async {
    fetchCalls++;
    lastUserId = userId;
    if (fetchError != null) {
      throw fetchError!;
    }
    return row;
  }

  @override
  Future<void> updatePreferences(
    String userId, {
    required String? nombre,
    required List<String> estilos,
    required List<String> colores,
    required String? tono,
    int? repeticionUmbralDias,
  }) async {
    updateCalls++;
    lastUserId = userId;
    lastName = nombre;
    lastEstilos = estilos;
    lastColores = colores;
    lastTono = tono;
    if (pendingUpdate != null) {
      await pendingUpdate!.future;
    }
    if (saveError != null) {
      throw saveError!;
    }
  }

  @override
  Future<int> fetchRepeticionUmbral(String userId) async => 7;
  @override
  Future<int?> fetchRepeticionUmbralPersistido(String userId) async =>
      await fetchRepeticionUmbral(userId);

  @override
  Future<bool> updateRepeticionUmbral(String userId, int dias) async => false;
}

ProfileData _sessionProfile() => ProfileData.fromSession(
  userId: 'user-1',
  email: 'ana@ejemplo.com',
  metadata: <String, dynamic>{'nombre': 'Ana'},
);

const ProfileRow _ownRow = ProfileRow(
  nombre: 'Ana',
  estilos: <String>['casual'],
  colores: <String>['azul'],
  tono: 'claro',
);

void main() {
  group('ProfileViewModel.load (TASK-005)', () {
    test('lee la fila propia con el UID de la sesión', () async {
      final service = _FakeProfileService(row: _ownRow);
      final vm = ProfileViewModel(
        sessionRepository: _FakeSessionRepository(
          currentProfile: _sessionProfile(),
        ),
        profileService: service,
      );
      addTearDown(vm.dispose);

      await vm.load();

      expect(vm.status, ProfileLoadStatus.ready);
      expect(service.fetchCalls, 1);
      expect(service.lastUserId, 'user-1');
      expect(vm.data!.email, 'ana@ejemplo.com');
      expect(vm.data!.name, 'Ana');
      expect(vm.data!.estilos, <String>['casual']);
      expect(vm.data!.colores, <String>['azul']);
      expect(vm.data!.tono, 'claro');
    });

    test('sin sesión informa error y no consulta el servicio', () async {
      final service = _FakeProfileService();
      final vm = ProfileViewModel(
        sessionRepository: _FakeSessionRepository(),
        profileService: service,
      );
      addTearDown(vm.dispose);

      await vm.load();

      expect(vm.status, ProfileLoadStatus.error);
      expect(vm.errorMessage, ProfileViewModel.noSessionMessage);
      expect(service.fetchCalls, 0);
    });

    test('fallo del servicio expone mensaje sin datos residuales', () async {
      final service = _FakeProfileService(
        fetchError: const ProfileServiceException('sin conexión'),
      );
      final vm = ProfileViewModel(
        sessionRepository: _FakeSessionRepository(
          currentProfile: _sessionProfile(),
        ),
        profileService: service,
      );
      addTearDown(vm.dispose);

      await vm.load();

      expect(vm.status, ProfileLoadStatus.error);
      expect(vm.errorMessage, 'sin conexión');
      // Un fallo de red no borra la identidad de la sesión: el perfil conserva
      // correo/nombre y solo pierde las preferencias no cargadas.
      expect(vm.data?.email, isNotNull);
      expect(vm.data!.hasPreferences, isFalse);
    });
  });

  group('ProfileViewModel.save (TASK-005)', () {
    test(
      'guarda el borrador con un solo UPDATE y refleja los valores',
      () async {
        final service = _FakeProfileService(row: _ownRow);
        final vm = ProfileViewModel(
          sessionRepository: _FakeSessionRepository(
            currentProfile: _sessionProfile(),
          ),
          profileService: service,
        );
        addTearDown(vm.dispose);
        await vm.load();
        vm.startEditing();

        vm.setNombre('  Luisa  ');
        vm.toggleEstilo('deportivo');
        vm.toggleColor('negro');
        vm.setTono('oscuro');
        final saved = await vm.save();

        expect(saved, isTrue);
        expect(service.updateCalls, 1);
        expect(service.lastUserId, 'user-1');
        expect(service.lastName, 'Luisa');
        expect(service.lastEstilos, <String>['casual', 'deportivo']);
        expect(service.lastColores, <String>['negro', 'azul']);
        expect(service.lastTono, 'oscuro');
        expect(vm.status, ProfileLoadStatus.ready);
        expect(vm.data!.name, 'Luisa');
        expect(vm.data!.tono, 'oscuro');
      },
    );

    test(
      'nombre en blanco se guarda como nulo y muestra «Sin nombre»',
      () async {
        final service = _FakeProfileService(row: _ownRow);
        final vm = ProfileViewModel(
          sessionRepository: _FakeSessionRepository(
            currentProfile: _sessionProfile(),
          ),
          profileService: service,
        );
        addTearDown(vm.dispose);
        await vm.load();

        vm.setNombre('   ');
        await vm.save();

        expect(service.lastName, isNull);
        expect(vm.data!.name, 'Sin nombre');
      },
    );

    test('un segundo guardado durante el primero se descarta', () async {
      final completer = Completer<void>();
      final service = _FakeProfileService(row: _ownRow)
        ..pendingUpdate = completer;
      final vm = ProfileViewModel(
        sessionRepository: _FakeSessionRepository(
          currentProfile: _sessionProfile(),
        ),
        profileService: service,
      );
      addTearDown(vm.dispose);
      await vm.load();

      final first = vm.save();
      final second = await vm.save();

      expect(second, isFalse);
      expect(service.updateCalls, 1);
      completer.complete();
      await first;
      expect(vm.status, ProfileLoadStatus.ready);
    });

    test(
      'fallo al guardar conserva el borrador y no altera los datos',
      () async {
        final service = _FakeProfileService(
          row: _ownRow,
          saveError: const ProfileServiceException('sin conexión'),
        );
        final vm = ProfileViewModel(
          sessionRepository: _FakeSessionRepository(
            currentProfile: _sessionProfile(),
          ),
          profileService: service,
        );
        addTearDown(vm.dispose);
        await vm.load();
        vm.setNombre('Luisa');

        final saved = await vm.save();

        expect(saved, isFalse);
        expect(vm.status, ProfileLoadStatus.error);
        expect(vm.errorMessage, 'sin conexión');
        expect(vm.draftNombre, 'Luisa');
        expect(vm.data!.name, 'Ana');
      },
    );

    test('descartar restaura el borrador desde el perfil cargado', () async {
      final vm = ProfileViewModel(
        sessionRepository: _FakeSessionRepository(
          currentProfile: _sessionProfile(),
        ),
        profileService: _FakeProfileService(row: _ownRow),
      );
      addTearDown(vm.dispose);
      await vm.load();

      vm.setNombre('Otro nombre');
      vm.toggleEstilo('deportivo');
      vm.setTono(null);
      vm.startEditing();

      expect(vm.draftNombre, 'Ana');
      expect(vm.draftEstilos, <String>['casual']);
      expect(vm.draftTono, 'claro');
    });

    test('IDs desconocidos se ignoran y deseleccionar es reversible', () async {
      final vm = ProfileViewModel(
        sessionRepository: _FakeSessionRepository(
          currentProfile: _sessionProfile(),
        ),
        profileService: _FakeProfileService(row: _ownRow),
      );
      addTearDown(vm.dispose);
      await vm.load();

      vm.toggleEstilo('inventado');
      vm.toggleColor('inexistente');
      vm.setTono('inventado');
      expect(vm.draftEstilos, <String>['casual']);
      expect(vm.draftColores, <String>['azul']);
      expect(vm.draftTono, 'claro');

      vm.toggleEstilo('casual');
      vm.toggleColor('azul');
      vm.setTono(null);
      expect(vm.draftEstilos, isEmpty);
      expect(vm.draftColores, isEmpty);
      expect(vm.draftTono, isNull);
    });
  });
}
