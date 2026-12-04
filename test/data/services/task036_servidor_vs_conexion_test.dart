import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';

/// TASK-036: el cliente distingue «no se pudo conectar» de «el servidor
/// respondió con error». Ningún mensaje expone código, cuerpo, URL ni token.
AgentRecommendationService _servicio(
  Future<http.Response> Function(http.Request request) responder,
) => AgentRecommendationService(
  client: MockClient(responder),
  baseUrl: 'http://localhost:3000/',
  accessTokenProvider: () => 'jwt-de-sesion',
);

void main() {
  group('TASK-036 — error de servidor tipificado sin detalles', () {
    test(
      '401, 403, 404 y 5xx lanzan AgentServerException sin datos técnicos',
      () async {
        const cuerpo =
            '{"error":{"code":"DETALLE_INTERNO",'
            '"ip":"192.168.0.102","url":"http://interno.local/secreto"}}';
        for (final estado in <int>[401, 403, 404, 500, 503]) {
          final servicio = _servicio(
            (request) async => http.Response(cuerpo, estado),
          );
          try {
            await servicio.recommend(contexto: const <String, dynamic>{});
            fail('el estado $estado debía lanzar AgentServerException');
          } on AgentServerException catch (error) {
            expect(error.toString(), 'AgentServerException');
            expect(error.toString(), isNot(contains('$estado')));
            expect(error.toString(), isNot(contains('DETALLE_INTERNO')));
            expect(error.toString(), isNot(contains('192.168.0.102')));
            expect(error.toString(), isNot(contains('interno.local')));
          }
        }
      },
    );

    test('429 prevalece sobre cualquier otro estado de error', () async {
      final servicio = _servicio((request) async {
        return http.Response(
          '{"error":{"code":"RATE_LIMITED"}}',
          429,
          headers: <String, String>{'retry-after': '6'},
        );
      });

      await expectLater(
        servicio.recommend(contexto: const <String, dynamic>{}),
        throwsA(
          isA<AgentRateLimited>().having(
            (error) => error.retryAfterSeconds,
            'segundos',
            6,
          ),
        ),
      );
    });

    test(
      'SocketException, ClientException y timeout siguen siendo conexión',
      () async {
        final url = Uri.parse('http://192.168.0.102:3000');
        final casos = <Object>[
          const SocketException('host sin ruta'),
          http.ClientException('failed host lookup', url),
          TimeoutException('sin respuesta'),
        ];
        for (final caso in casos) {
          final servicio = _servicio((request) async => throw caso);
          await expectLater(
            servicio.recommend(contexto: const <String, dynamic>{}),
            throwsA(
              isA<AgentConnectionException>().having(
                (error) => error.toString(),
                'toString',
                'AgentConnectionException',
              ),
            ),
          );
        }
      },
    );

    test(
      'cuerpo roto o sin propuestas degrada a null (no es error del servidor)',
      () async {
        final roto = _servicio(
          (request) async => http.Response('no-es-json', 200),
        );
        expect(await roto.recommend(contexto: const {}), isNull);

        final vacio = _servicio((request) async {
          return http.Response('{"data":{"propuestas":[]}}', 200);
        });
        expect(await vacio.recommend(contexto: const {}), isNull);
      },
    );

    test(
      'feedback, reset y undo conservan su degradación ante error HTTP',
      () async {
        final servicio = _servicio(
          (request) async => http.Response('{"error":{}}', 503),
        );
        expect(
          await servicio.sendFeedback(propuestaId: 'x', valoracion: 1),
          isFalse,
        );
        expect(await servicio.resetPreferences(), isFalse);
        expect(await servicio.undoFeedback(), isFalse);
      },
    );
  });
}
