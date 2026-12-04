import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';

/// TASK-032: la pérdida de red/timeout se tipifica SOLO en la consulta de
/// recomendaciones. El contrato HTTP, el JWT y los demás endpoints no cambian.
void main() {
  AgentRecommendationService servicio(
    Future<http.Response> Function(http.Request request) handler,
  ) => AgentRecommendationService(
    client: MockClient(handler),
    baseUrl: 'http://localhost:3000/',
    accessTokenProvider: () => 'jwt-de-sesion',
  );

  group('TASK-032 — error de conexión tipificado en el cliente', () {
    test(
      'timeout lanza AgentConnectionException sin filtrar detalles',
      () async {
        final service = servicio((request) async {
          throw TimeoutException('http://192.168.0.102:3000 no responde');
        });

        await expectLater(
          service.recommend(contexto: const <String, dynamic>{}),
          throwsA(
            isA<AgentConnectionException>().having(
              (error) => error.toString(),
              'toString',
              'AgentConnectionException',
            ),
          ),
        );
      },
    );

    test('ClientException (red caída) también se tipifica', () async {
      final service = servicio((request) async {
        throw http.ClientException('failed host lookup', request.url);
      });
      await expectLater(
        service.recommend(contexto: const <String, dynamic>{}),
        throwsA(isA<AgentConnectionException>()),
      );
    });

    test('respuesta HTTP de error se tipifica sin filtrar detalles', () async {
      final service = servicio((request) async {
        return http.Response(
          '{"error":{"code":"DETALLE_INTERNO","ip":"192.168.0.102"}}',
          503,
        );
      });

      await expectLater(
        service.recommend(contexto: const <String, dynamic>{}),
        throwsA(
          isA<AgentServerException>().having(
            (error) => error.toString(),
            'toString',
            'AgentServerException',
          ),
        ),
      );
    });

    test('feedback/reset/undo siguen degradando sin lanzar', () async {
      final service = servicio((request) async {
        throw TimeoutException('sin respuesta');
      });
      expect(
        await service.sendFeedback(propuestaId: 'x', valoracion: 1),
        isFalse,
      );
      expect(await service.resetPreferences(), isFalse);
      expect(await service.undoFeedback(), isFalse);
    });

    test('rutas y cabeceras siguen siendo las del contrato', () async {
      final rutas = <String>[];
      final service = servicio((request) async {
        rutas.add(request.url.path);
        expect(request.headers['Authorization'], 'Bearer jwt-de-sesion');
        return http.Response('{"data":{"propuestas":[]}}', 200);
      });
      await service.recommend(contexto: const {});
      await service.sendFeedback(propuestaId: 'x', valoracion: 1);
      await service.resetPreferences();
      await service.undoFeedback();
      expect(rutas, <String>[
        '/api/v1/agent/recommend',
        '/api/v1/agent/feedback',
        '/api/v1/agent/preferences/reset',
        '/api/v1/agent/feedback/undo',
      ]);
    });
  });
}
