import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/features/stats/data/stats_service.dart';

import '../support/fake_stats_service.dart';

void main() {
  http.Response json(Object body, {int status = 200}) => http.Response(
    jsonEncode(body),
    status,
    headers: <String, String>{'content-type': 'application/json'},
  );

  test(
    'el adaptador envía solo JWT y la ventana civil, nunca un user_id',
    () async {
      http.Request? capturado;
      final remote = HttpStatsRemote(
        client: MockClient((request) async {
          capturado = request;
          return json(estadisticasDePrueba());
        }),
        baseUrl: 'http://servidor.invalid',
        accessTokenProvider: () => 'jwt-falso-de-prueba',
      );

      final dato = await DefaultStatsService(remote: remote)
          .cargar(desde: '2026-11-01', hasta: '2026-11-28', hoy: '2026-11-28');

      expect(dato.totales.prendasActuales, 12);
      expect(capturado!.method, 'GET');
      expect(capturado!.url.path, '/api/v1/stats');
      expect(capturado!.url.queryParameters['desde'], '2026-11-01');
      expect(capturado!.url.queryParameters['hasta'], '2026-11-28');
      expect(capturado!.url.queryParameters['hoy'], '2026-11-28');
      expect(capturado!.headers['Authorization'], 'Bearer jwt-falso-de-prueba');
      expect(capturado!.url.queryParameters.containsKey('userId'), isFalse);
      expect(capturado!.url.queryParameters.containsKey('user_id'), isFalse);
    },
  );

  test('sin token no se lanza ninguna petición', () async {
    var peticiones = 0;
    final servicio = DefaultStatsService(
      remote: HttpStatsRemote(
        client: MockClient((_) async {
          peticiones++;
          return json(estadisticasDePrueba());
        }),
        baseUrl: 'http://servidor.invalid',
        accessTokenProvider: () => null,
      ),
    );
    await expectLater(
      servicio.cargar(
        desde: '2026-11-01',
        hasta: '2026-11-28',
        hoy: '2026-11-28',
      ),
      throwsA(
        isA<StatsServiceException>().having(
          (error) => error.message,
          'mensaje',
          StatsMessages.noSession,
        ),
      ),
    );
    expect(peticiones, 0);
  });

  test('una fecha civil inválida se rechaza antes de tocar la red', () async {
    var peticiones = 0;
    final servicio = DefaultStatsService(
      remote: HttpStatsRemote(
        client: MockClient((_) async {
          peticiones++;
          return json(estadisticasDePrueba());
        }),
        baseUrl: 'http://servidor.invalid',
        accessTokenProvider: () => 'jwt-falso-de-prueba',
      ),
    );
    await expectLater(
      servicio.cargar(
        desde: '2026-02-31',
        hasta: '2026-11-28',
        hoy: '2026-11-28',
      ),
      throwsA(
        isA<StatsServiceException>().having(
          (error) => error.message,
          'mensaje',
          StatsMessages.fechaInvalida,
        ),
      ),
    );
    expect(peticiones, 0);
  });

  test(
    '401/403 se tipifica como sesión vencida para retirar cifras cacheadas',
    () async {
      for (final estado in <int>[401, 403]) {
        final servicio = DefaultStatsService(
          remote: HttpStatsRemote(
            client: MockClient(
              (_) async => json(<String, dynamic>{}, status: estado),
            ),
            baseUrl: 'http://servidor.invalid',
            accessTokenProvider: () => 'jwt-falso-de-prueba',
          ),
        );
        await expectLater(
          servicio.cargar(
            desde: '2026-11-01',
            hasta: '2026-11-28',
            hoy: '2026-11-28',
          ),
          throwsA(
            isA<StatsServiceException>()
                .having((error) => error.sesionVencida, 'sesionVencida', isTrue)
                .having(
                  (error) => error.message,
                  'mensaje',
                  StatsMessages.sesionVencida,
                ),
          ),
        );
      }
    },
  );

  test(
    'errores de red y respuestas rotas no filtran detalles técnicos',
    () async {
      final servicio = DefaultStatsService(
        remote: HttpStatsRemote(
          client: MockClient((_) async => http.Response('no es json', 200)),
          baseUrl: 'http://servidor.invalid',
          accessTokenProvider: () => 'jwt-falso-de-prueba',
        ),
      );
      await expectLater(
        servicio.cargar(
          desde: '2026-11-01',
          hasta: '2026-11-28',
          hoy: '2026-11-28',
        ),
        throwsA(
          isA<StatsServiceException>().having(
            (error) => error.message,
            'mensaje',
            StatsMessages.respuestaInvalida,
          ),
        ),
      );
      expect(StatsMessages.respuestaInvalida, isNot(contains('http')));
      expect(
        StatsMessages.respuestaInvalida,
        isNot(contains('servidor.invalid')),
      );
    },
  );

  test('el puerto inyectable permite probar sin red', () async {
    final puertos = <Map<String, String>>[];
    final servicio = DefaultStatsService(
      remote: _PuertoDePrueba(llamadas: puertos),
    );
    final dato = await servicio.cargar(
      desde: '2026-11-01',
      hasta: '2026-11-28',
      hoy: '2026-11-28',
    );
    expect(dato.totales.eventosUso, 5);
    expect(puertos.single['desde'], '2026-11-01');
  });
}

class _PuertoDePrueba implements StatsRemote {
  _PuertoDePrueba({required this.llamadas});

  final List<Map<String, String>> llamadas;

  @override
  Future<Object?> fetchStats({
    required String desde,
    required String hasta,
    required String hoy,
  }) async {
    llamadas.add(<String, String>{'desde': desde, 'hasta': hasta, 'hoy': hoy});
    return estadisticasDePrueba();
  }
}
