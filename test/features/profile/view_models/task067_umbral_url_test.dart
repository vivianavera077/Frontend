import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/core/config/api_config_service.dart';
import 'package:stylemate/data/services/profile_service.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/session/data/session_repository.dart';
import 'package:stylemate/features/session/models/session_status.dart';

class _Memoria implements ApiConfigStorage {
  String? valor;

  @override
  Future<String?> read() async => valor;

  @override
  Future<void> write(String value) async => valor = value;
}

class _Sesion implements SessionRepository {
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

class _Perfil implements ProfileService {
  int umbral = 7;
  bool grabar = true;
  bool fallaLectura = false;
  final List<int> escritos = <int>[];

  @override
  Future<ProfileRow> fetchOwn(String userId) async =>
      ProfileRow(nombre: 'Ana', repeticionUmbralDias: umbral);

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
  Future<bool> updateRepeticionUmbral(String userId, int dias) async {
    if (!grabar) {
      return false;
    }
    escritos.add(dias);
    umbral = dias;
    return true;
  }

  @override
  Future<int?> fetchRepeticionUmbralPersistido(String userId) async =>
      fallaLectura ? null : umbral;
}

void main() {
  ProfileViewModel vmPara(
    _Perfil perfil,
    ApiConfigService config, {
    http.Client? client,
  }) {
    final sesion = _Sesion()
      ..currentProfile = const ProfileData(userId: 'u-1', email: 'a@b.c');
    return ProfileViewModel(
      sessionRepository: sesion,
      profileService: perfil,
      apiConfig: config,
      healthService: ApiHealthService(
        client: client ?? MockClient((_) async => http.Response('{}', 200)),
        apiConfig: config,
        accessTokenProvider: () => null,
      ),
    );
  }

  test('TASK-067: load toma el umbral de una sola lectura', () async {
    final perfil = _Perfil()..umbral = 14;
    final vm = vmPara(
      perfil,
      ApiConfigService(storage: _Memoria(), defaultBaseUrl: 'http://a.test'),
    );
    await vm.load();
    expect(vm.status, ProfileLoadStatus.ready);
    expect(vm.repeticionUmbralDias, 14);
    expect(vm.data?.repeticionUmbralDias, 14);
  });

  test('TASK-067: guardar solo confirma tras volver a leer el valor', () async {
    final perfil = _Perfil();
    final vm = vmPara(
      perfil,
      ApiConfigService(storage: _Memoria(), defaultBaseUrl: 'http://a.test'),
    );
    await vm.load();
    expect(await vm.guardarUmbral(30), isTrue);
    expect(perfil.escritos, <int>[30]);
    expect(vm.repeticionUmbralDias, 30);
    expect(vm.avisoUmbral, 'Aviso configurado a 30 días.');
  });

  test('TASK-067: fallo de escritura o lectura muestra mensaje real', () async {
    final sinEscritura = _Perfil()..grabar = false;
    final vm1 = vmPara(
      sinEscritura,
      ApiConfigService(storage: _Memoria(), defaultBaseUrl: 'http://a.test'),
    );
    await vm1.load();
    expect(await vm1.guardarUmbral(3), isFalse);
    expect(vm1.repeticionUmbralDias, 7);
    expect(
      vm1.avisoUmbral,
      'No pudimos guardar el umbral. Tu aviso sigue en 7 días.',
    );

    final sinLectura = _Perfil()..fallaLectura = true;
    final vm2 = vmPara(
      sinLectura,
      ApiConfigService(storage: _Memoria(), defaultBaseUrl: 'http://a.test'),
    );
    await vm2.load();
    expect(await vm2.guardarUmbral(14), isFalse);
    expect(vm2.repeticionUmbralDias, 7);
    expect(vm2.avisoUmbral, contains('No pudimos guardar el umbral'));
  });

  test(
    'TASK-067: URL configurada se persiste, se prueba y la usan los clientes',
    () async {
      final memoria = _Memoria();
      final config = ApiConfigService(
        storage: memoria,
        defaultBaseUrl: 'http://10.0.2.2:3000',
      );
      final vm = vmPara(
        _Perfil(),
        config,
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/health');
          return http.Response(
            '{"status":"ok","servicio":"StyleMate"}',
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        }),
      );
      await vm.load();
      expect(vm.direccionServidor, 'http://10.0.2.2:3000');

      await vm.probarConexion('http://192.168.1.50:3000/');
      expect(memoria.valor, 'http://192.168.1.50:3000');
      expect(vm.direccionServidor, 'http://192.168.1.50:3000');
      expect(vm.avisoConexion, ApiHealthMensajes.ok);
      expect(vm.avisoConexion, isNot(contains('192.168.1.50')));

      http.Request? vista;
      final historial = DefaultHistoryService(
        apiBaseUrlProvider: config,
        remote: HttpHistoryRemote(
          apiBaseUrlProvider: config,
          client: MockClient((request) async {
            vista = request;
            return http.Response(
              '{"data":[]}',
              200,
              headers: <String, String>{'content-type': 'application/json'},
            );
          }),
          accessTokenProvider: () => 'jwt-de-prueba',
        ),
      );
      await historial.cargarHistorial();
      expect(vista!.url.host, '192.168.1.50');
    },
  );

  test('TASK-067: fallo de transporte nunca dice «Sin conexión»', () async {
    final config = ApiConfigService(
      storage: _Memoria(),
      defaultBaseUrl: 'http://10.0.2.2:3000',
    );
    final vm = vmPara(
      _Perfil(),
      config,
      client: MockClient((_) async => throw const SocketException('sin ruta')),
    );
    await vm.load();
    await vm.probarConexion('http://10.0.2.2:3000');
    expect(vm.estadoConexion, ApiHealthEstado.transporte);
    expect(vm.avisoConexion, ApiHealthMensajes.transporte);
    expect(vm.avisoConexion, isNot(contains('Sin conexión')));
  });
}
