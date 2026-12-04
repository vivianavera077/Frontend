import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/core/config/api_config_service.dart';

class _Memoria implements ApiConfigStorage {
  String? valor;

  @override
  Future<String?> read() async => valor;

  @override
  Future<void> write(String value) async => valor = value;
}

void main() {
  group('TASK-067 — dirección de API persistida', () {
    test(
      'load usa la persistida y guardar normaliza sin barra final',
      () async {
        final memoria = _Memoria()..valor = 'http://192.168.1.50:3000/';
        final config = ApiConfigService(
          storage: memoria,
          defaultBaseUrl: 'http://10.0.2.2:3000',
        );
        await config.load();
        expect(config.baseUrl, 'http://192.168.1.50:3000');

        await config.guardarBaseUrl('https://stylemate.test/api/');
        expect(config.baseUrl, 'https://stylemate.test/api');
        expect(memoria.valor, 'https://stylemate.test/api');
      },
    );

    test('URL vacía o sin esquema se rechaza sin persistir', () async {
      final memoria = _Memoria();
      final config = ApiConfigService(
        storage: memoria,
        defaultBaseUrl: 'http://10.0.2.2:3000',
      );
      for (final valor in <String>['', '   ', 'stylemate.test:3000']) {
        await expectLater(
          config.guardarBaseUrl(valor),
          throwsA(isA<ApiConfigException>()),
        );
      }
      expect(memoria.valor, isNull);
      expect(config.baseUrl, 'http://10.0.2.2:3000');
    });
  });

  group('TASK-067 — GET /api/v1/health', () {
    ApiHealthService servicio(
      Future<http.Response> Function(http.Request) responder, {
      required ApiBaseUrlProvider config,
    }) => ApiHealthService(
      client: MockClient(responder),
      apiConfig: config,
      accessTokenProvider: () => null,
    );

    test('éxito con cuerpo acordado', () async {
      final memoria = _Memoria();
      final config = ApiConfigService(
        storage: memoria,
        defaultBaseUrl: 'http://servidor.test:3000',
      );
      http.Request? vista;
      final resultado = await servicio((request) async {
        vista = request;
        return http.Response(
          '{"status":"ok","servicio":"StyleMate"}',
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }, config: config).probarConexion();
      expect(resultado.estado, ApiHealthEstado.ok);
      expect(resultado.mensaje, ApiHealthMensajes.ok);
      expect(vista!.url.path, '/api/v1/health');
      expect(vista!.url.host, 'servidor.test');
    });

    test(
      'transporte, sesión, 5xx y cuerpo roto se distinguen sin IP ni token',
      () async {
        final config = ApiConfigService(
          storage: _Memoria()..valor = 'http://192.168.1.50:3000',
          defaultBaseUrl: 'http://10.0.2.2:3000',
        );
        await config.load();

        final transporte = await servicio(
          (_) async => throw const SocketException('failed host lookup'),
          config: config,
        ).probarConexion();
        expect(transporte.estado, ApiHealthEstado.transporte);
        expect(transporte.mensaje, ApiHealthMensajes.transporte);
        expect(transporte.mensaje, isNot(contains('192.168.1.50')));

        final sesion = await servicio(
          (_) async => http.Response('{}', 401),
          config: config,
        ).probarConexion();
        expect(sesion.estado, ApiHealthEstado.sesionVencida);
        expect(sesion.mensaje, ApiHealthMensajes.sesionVencida);

        final caido = await servicio(
          (_) async => http.Response('{}', 503),
          config: config,
        ).probarConexion();
        expect(caido.estado, ApiHealthEstado.servicioNoDisponible);
        expect(caido.mensaje, ApiHealthMensajes.servicioNoDisponible);

        final roto = await servicio(
          (_) async => http.Response('no-es-json', 200),
          config: config,
        ).probarConexion();
        expect(roto.estado, ApiHealthEstado.respuestaInvalida);
        expect(roto.mensaje, ApiHealthMensajes.respuestaInvalida);
      },
    );
  });
}
