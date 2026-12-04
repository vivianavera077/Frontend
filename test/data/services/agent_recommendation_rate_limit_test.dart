import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';

/// TASK-020 (corrección 429): solo se prueba el parseo del tiempo de espera.
/// Ninguna credencial ni cabecera sensible se guarda ni se imprime.
AgentRecommendationService _servicio(
  http.Response Function(http.Request request) responder,
) => AgentRecommendationService(
  client: MockClient((request) async => responder(request)),
  baseUrl: 'http://localhost:3000/',
  accessTokenProvider: () => 'jwt-de-sesion',
);

http.Response _respuesta429([
  Map<String, String> cabeceras = const <String, String>{},
]) =>
    http.Response('{"error":{"code":"RATE_LIMITED"}}', 429, headers: cabeceras);

void main() {
  group('TASK-020 (429) — tiempo de espera del asistente', () {
    test('Retry-After en segundos se propaga como AgentRateLimited', () async {
      final servicio = _servicio(
        (request) => _respuesta429(<String, String>{
          'retry-after': '7',
          'ratelimit-limit': '10',
        }),
      );

      await expectLater(
        servicio.recommend(contexto: const <String, dynamic>{}),
        throwsA(
          isA<AgentRateLimited>().having(
            (error) => error.retryAfterSeconds,
            'segundos',
            7,
          ),
        ),
      );
    });

    test('sin Retry-After se usa RateLimit-Reset', () async {
      final servicio = _servicio(
        (request) => _respuesta429(<String, String>{'ratelimit-reset': '9'}),
      );

      await expectLater(
        servicio.recommend(contexto: const <String, dynamic>{}),
        throwsA(
          isA<AgentRateLimited>().having(
            (error) => error.retryAfterSeconds,
            'segundos',
            9,
          ),
        ),
      );
    });

    test('Retry-After prevalece y los valores se acotan', () async {
      final preferido = _servicio(
        (request) => _respuesta429(<String, String>{
          'retry-after': '3',
          'ratelimit-reset': '9',
        }),
      );
      await expectLater(
        preferido.recommend(contexto: const <String, dynamic>{}),
        throwsA(
          isA<AgentRateLimited>().having(
            (error) => error.retryAfterSeconds,
            'segundos',
            3,
          ),
        ),
      );

      final casos = <Map<String, String>, int>{
        <String, String>{'retry-after': '0'}: 1,
        <String, String>{'retry-after': '99999'}:
            AgentRecommendationService.esperaMaximaSegundos,
        <String, String>{'retry-after': 'fecha-http'}:
            AgentRecommendationService.esperaPorDefectoSegundos,
        <String, String>{}: AgentRecommendationService.esperaPorDefectoSegundos,
      };
      for (final entrada in casos.entries) {
        final acotado = _servicio((request) => _respuesta429(entrada.key));
        await expectLater(
          acotado.recommend(contexto: const <String, dynamic>{}),
          throwsA(
            isA<AgentRateLimited>().having(
              (error) => error.retryAfterSeconds,
              'segundos',
              entrada.value,
            ),
          ),
        );
      }
    });

    test('401, 404 y 503 son AgentServerException; 429 prevalece', () async {
      for (final estado in <int>[401, 404, 503]) {
        final servicio = _servicio(
          (request) => http.Response('{"error":{}}', estado),
        );
        await expectLater(
          servicio.recommend(contexto: const <String, dynamic>{}),
          throwsA(isA<AgentServerException>()),
        );
      }
      // El límite se comprueba antes que cualquier otro estado de error.
      final limitado = _servicio(
        (request) => _respuesta429(<String, String>{'retry-after': '4'}),
      );
      await expectLater(
        limitado.recommend(contexto: const <String, dynamic>{}),
        throwsA(
          isA<AgentRateLimited>().having(
            (error) => error.retryAfterSeconds,
            'segundos',
            4,
          ),
        ),
      );
    });

    test('sin red se tipifica como AgentConnectionException', () async {
      final sinRed = AgentRecommendationService(
        client: MockClient((request) async {
          throw TimeoutException('sin respuesta');
        }),
        baseUrl: 'http://localhost:3000/',
        accessTokenProvider: () => 'jwt-de-sesion',
      );
      expect(
        sinRed.recommend(contexto: const <String, dynamic>{}),
        throwsA(isA<AgentConnectionException>()),
      );
    });
  });
}
