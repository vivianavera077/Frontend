import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';

const String token = 'jwt-de-sesion';

AgentRecommendationService buildService(
  Future<http.Response> Function(http.Request request) handler, {
  String? tokenProvider = token,
}) => AgentRecommendationService(
  client: MockClient(handler),
  baseUrl: 'http://localhost:3000/',
  accessTokenProvider: () => tokenProvider,
);

Map<String, dynamic> respuestaValida() => <String, dynamic>{
  'data': {
    'propuestas': [
      {
        'propuestaIds': ['top-1', 'pantalon-1', 'z-tenis'],
        'razones': ['Prenda real y disponible.'],
        'explicacion': 'Conjunto formado por tus prendas.',
        'confianza': 0.7,
      },
    ],
    'explicacion': 'Ordenado por tus valoraciones.',
    'modeloVersion': 'v1',
  },
};

void main() {
  group('AgentRecommendationService — consumo opcional con JWT', () {
    test('recommend envía contexto con Bearer y parsea la respuesta', () async {
      late http.Request capturada;
      final service = buildService((request) async {
        capturada = request;
        return http.Response(jsonEncode(respuestaValida()), 200);
      });

      final resultado = await service.recommend(
        contexto: <String, dynamic>{
          'ocasion': 'universidad',
          'ancla': 'top-1',
          'modo': 'completo',
          'maxPropuestas': 3,
        },
      );

      expect(resultado, isNotNull);
      expect(resultado!.propuestas, hasLength(1));
      expect(resultado.propuestas.first.propuestaIds, <String>[
        'top-1',
        'pantalon-1',
        'z-tenis',
      ]);
      expect(resultado.propuestas.first.confianza, 0.7);
      expect(resultado.explicacion, 'Ordenado por tus valoraciones.');
      expect(resultado.modeloVersion, 'v1');
      expect(capturada.method, 'POST');
      expect(
        capturada.url.toString(),
        'http://localhost:3000/api/v1/agent/recommend',
      );
      expect(capturada.headers['Authorization'], 'Bearer $token');
      final cuerpo = jsonDecode(capturada.body) as Map<String, dynamic>;
      expect(cuerpo.containsKey('contexto'), isTrue);
      expect(cuerpo.containsKey('userId'), isFalse);
      expect(cuerpo.containsKey('user_id'), isFalse);
    });

    test('401, 404 y 503 se tipifican como AgentServerException', () async {
      for (final estado in <int>[401, 404, 503]) {
        final service = buildService(
          (request) async => http.Response(
            jsonEncode(<String, dynamic>{
              'error': <String, dynamic>{'code': 'UNAVAILABLE'},
            }),
            estado,
          ),
        );
        await expectLater(
          service.recommend(contexto: <String, dynamic>{}),
          throwsA(
            isA<AgentServerException>().having(
              (error) => error.toString(),
              'toString',
              'AgentServerException',
            ),
          ),
        );
      }
    });

    test('sin token y cuerpo inválido degradan; timeout se tipifica', () async {
      var llamadas = 0;
      final sinToken = buildService((request) async {
        llamadas++;
        return http.Response(jsonEncode(respuestaValida()), 200);
      }, tokenProvider: null);
      expect(await sinToken.recommend(contexto: const {}), isNull);
      expect(llamadas, 0);

      // TASK-032: timeout se tipifica solo en recommend; las acciones de
      // feedback/reset/undo siguen degradando sin lanzar.
      final timeout = buildService((request) async {
        throw TimeoutException('sin respuesta');
      });
      expect(
        timeout.recommend(contexto: const {}),
        throwsA(isA<AgentConnectionException>()),
      );
      expect(
        await timeout.sendFeedback(propuestaId: 'x', valoracion: 1),
        isFalse,
      );

      final roto = buildService(
        (request) async => http.Response('no-es-json', 200),
      );
      expect(await roto.recommend(contexto: const {}), isNull);
    });

    test(
      'feedback envía valoración y contexto filtrado; estados de error',
      () async {
        late http.Request capturada;
        final ok = buildService((request) async {
          capturada = request;
          return http.Response('{"data":{"registrado":true}}', 200);
        });
        final enviado = await ok.sendFeedback(
          propuestaId: 'top-1|pantalon-1',
          valoracion: 1,
          contexto: <String, dynamic>{
            'ocasion': 'universidad',
            'userId': 'otra-cuenta',
            'user_id': 'otra-cuenta',
          },
        );

        expect(enviado, isTrue);
        expect(
          capturada.url.toString(),
          'http://localhost:3000/api/v1/agent/feedback',
        );
        final cuerpo = jsonDecode(capturada.body) as Map<String, dynamic>;
        expect(cuerpo['propuestaId'], 'top-1|pantalon-1');
        expect(cuerpo['valoracion'], 1);
        expect((cuerpo['contexto'] as Map).containsKey('userId'), isFalse);
        expect((cuerpo['contexto'] as Map).containsKey('user_id'), isFalse);

        final caido = buildService((request) async => http.Response('{}', 503));
        expect(
          await caido.sendFeedback(propuestaId: 'x', valoracion: -1),
          isFalse,
        );
        expect(
          await caido.sendFeedback(propuestaId: 'x', valoracion: 0),
          isFalse,
        );
      },
    );

    test('feedback reenvía comentario opcional hasta 280 caracteres', () async {
      late http.Request capturada;
      final service = buildService((request) async {
        capturada = request;
        return http.Response('{"data":{"registrado":true}}', 200);
      });
      final enviado = await service.sendFeedback(
        propuestaId: 'top-1',
        valoracion: -1,
        contexto: <String, dynamic>{
          'motivo': 'color',
          'comentario': 'c' * 400,
          'userId': 'otra-cuenta',
        },
      );

      expect(enviado, isTrue);
      final cuerpo = jsonDecode(capturada.body) as Map<String, dynamic>;
      final contexto = cuerpo['contexto'] as Map<String, dynamic>;
      expect(contexto['motivo'], 'color');
      expect((contexto['comentario'] as String).length, 280);
      expect(contexto.containsKey('userId'), isFalse);
    });

    test(
      'resetPreferences usa la ruta correcta y devuelve false si falla',
      () async {
        late http.Request capturada;
        final ok = buildService((request) async {
          capturada = request;
          return http.Response('{"data":{"feedback_conservado":true}}', 200);
        });
        expect(await ok.resetPreferences(), isTrue);
        expect(
          capturada.url.toString(),
          'http://localhost:3000/api/v1/agent/preferences/reset',
        );
        final cuerpo = jsonDecode(capturada.body) as Map<String, dynamic>;
        expect(cuerpo.containsKey('userId'), isFalse);

        final caido = buildService((request) async => http.Response('{}', 503));
        expect(await caido.resetPreferences(), isFalse);
      },
    );

    test(
      'RF-326 undoFeedback usa la ruta correcta, JWT y parseo defensivo',
      () async {
        late http.Request capturada;
        final ok = buildService((request) async {
          capturada = request;
          return http.Response('{"data":{"deshecho":true}}', 200);
        });
        expect(await ok.undoFeedback(), isTrue);
        expect(
          capturada.url.toString(),
          'http://localhost:3000/api/v1/agent/feedback/undo',
        );
        expect(capturada.method, 'POST');
        expect(capturada.headers['Authorization'], 'Bearer $token');
        final cuerpo = jsonDecode(capturada.body) as Map<String, dynamic>;
        expect(cuerpo.containsKey('userId'), isFalse);
        expect(cuerpo.containsKey('user_id'), isFalse);
        expect(cuerpo.isEmpty, isTrue);

        final noDeshecho = buildService(
          (request) async => http.Response('{"data":{"deshecho":false}}', 200),
        );
        expect(await noDeshecho.undoFeedback(), isFalse);

        final sinCuerpo = buildService(
          (request) async => http.Response('no-es-json', 200),
        );
        expect(await sinCuerpo.undoFeedback(), isTrue);

        for (final estado in <int>[401, 503]) {
          final caido = buildService(
            (request) async => http.Response('{"error":{"code":"X"}}', estado),
          );
          expect(await caido.undoFeedback(), isFalse);
        }

        var llamadas = 0;
        final sinToken = buildService((request) async {
          llamadas++;
          return http.Response('{"data":{"deshecho":true}}', 200);
        }, tokenProvider: null);
        expect(await sinToken.undoFeedback(), isFalse);
        expect(llamadas, 0);
      },
    );

    test('sin secretos: la única credencial es el JWT de la sesión', () async {
      late http.Request capturada;
      final service = buildService((request) async {
        capturada = request;
        return http.Response(jsonEncode(respuestaValida()), 200);
      });
      await service.recommend(contexto: const {});
      expect(capturada.headers['Authorization'], 'Bearer $token');
      expect(capturada.headers.containsKey('service_role'), isFalse);
      expect(capturada.headers.containsKey('apikey'), isFalse);
    });
  });
}
