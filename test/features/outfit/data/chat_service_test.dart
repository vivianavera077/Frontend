import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/features/outfit/data/chat_service.dart';

void main() {
  ChatService servicio(
    Future<http.Response> Function(http.Request) responder, {
    String? token = 'jwt-1',
    String baseUrl = 'https://api.test/',
  }) => ChatService(
    client: MockClient(responder),
    baseUrl: baseUrl,
    accessTokenProvider: () => token,
  );

  const mensaje = ChatMensaje.usuaria('¿Qué color combina con un jean azul?');

  test('envía el JWT y solo los últimos seis mensajes al endpoint', () async {
    late http.Request capturada;
    final chat = servicio((request) async {
      capturada = request;
      return http.Response(
        jsonEncode(<String, Object?>{'message': '  Usa tonos neutros.  '}),
        200,
      );
    });
    final mensajes = <ChatMensaje>[
      for (var i = 0; i < 8; i++)
        // El último mensaje lleva outfit: la API solo debe recibir
        // role/content, nunca el outfit de la memoria local.
        i == 7
            ? ChatMensaje.asistente(
                'm$i',
                outfitData: const OutfitData(
                  titulo: 'Casual',
                  prendas: <OutfitDataPrenda>[
                    OutfitDataPrenda(garmentId: 'g-secreto', rol: 'superior'),
                  ],
                ),
              )
            : ChatMensaje(
                role: i.isEven ? 'user' : 'assistant',
                content: 'm$i',
              ),
    ];

    final respuesta = await chat.responder(mensajes);

    expect(respuesta.message, 'Usa tonos neutros.');
    expect(respuesta.outfitData, isNull);
    expect(capturada.method, 'POST');
    expect(capturada.url.toString(), 'https://api.test/api/v1/chat');
    expect(capturada.headers['Authorization'], 'Bearer jwt-1');
    expect(capturada.headers['Content-Type'], startsWith('application/json'));
    final cuerpo = jsonDecode(capturada.body) as Map<String, dynamic>;
    final enviados = cuerpo['messages'] as List<dynamic>;
    expect(enviados, hasLength(6));
    expect((enviados.first as Map<String, dynamic>)['content'], 'm2');
    expect((enviados.last as Map<String, dynamic>)['content'], 'm7');
    for (final enviado in enviados) {
      final mapa = enviado as Map<String, dynamic>;
      expect(mapa.keys.toSet(), <String>{'role', 'content'});
    }
    expect(cuerpo.keys, <String>['messages']);
    expect(capturada.body, isNot(contains('outfit_data')));
    expect(capturada.body, isNot(contains('g-secreto')));
    // La clave de Groq vive solo en el backend.
    expect(capturada.body, isNot(contains('GROQ')));
  });

  test('parsea message y outfit_data del contrato TASK-172', () async {
    final chat = servicio(
      (_) async => http.Response(
        jsonEncode(<String, Object?>{
          'message': 'Te armé esta combinación.',
          'outfit_data': <String, Object?>{
            'titulo': 'Casual',
            'explicacion': 'Equilibrio entre tonos neutros.',
            'prendas': <Object?>[
              <String, Object?>{'garmentId': 'g-1', 'rol': 'superior'},
              <String, Object?>{'garmentId': 'g-2', 'rol': 'inferior'},
              <String, Object?>{'garmentId': 'g-3', 'rol': 'calzado'},
              <String, Object?>{'garmentId': 'g-4', 'rol': 'cartera'},
              <String, Object?>{'garmentId': 'g-5', 'rol': 'accesorio'},
            ],
            'disponible': true,
          },
          'reply': 'alias que no debe ganar',
        }),
        200,
      ),
    );

    final respuesta = await chat.responder(<ChatMensaje>[mensaje]);

    expect(respuesta.message, 'Te armé esta combinación.');
    final outfit = respuesta.outfitData!;
    expect(outfit.titulo, 'Casual');
    expect(outfit.explicacion, 'Equilibrio entre tonos neutros.');
    expect(outfit.prendas.map((prenda) => prenda.garmentId), <String>[
      'g-1',
      'g-2',
      'g-3',
      'g-4',
      'g-5',
    ]);
    expect(outfit.disponible, isTrue);
  });

  test('tolera reply como alias temporal de message', () async {
    final chat = servicio(
      (_) async => http.Response('{"reply":"  Hola  "}', 200),
    );

    final respuesta = await chat.responder(<ChatMensaje>[mensaje]);

    expect(respuesta.message, 'Hola');
    expect(respuesta.outfitData, isNull);
  });

  test('outfit_data nulo o inválido no rompe la respuesta', () async {
    for (final cuerpo in <String>[
      '{"message":"ok","outfit_data":null}',
      '{"message":"ok","outfit_data":"raro"}',
      '{"message":"ok","outfit_data":{"prendas":"no es lista"}}',
      '{"message":"ok","outfit_data":{"titulo":"X","prendas":[]}}',
      '{"message":"ok","outfit_data":{"prendas":[{"garmentId":"","rol":"top"}]}}',
    ]) {
      final chat = servicio((_) async => http.Response(cuerpo, 200));
      final respuesta = await chat.responder(<ChatMensaje>[mensaje]);
      expect(respuesta.message, 'ok', reason: cuerpo);
      expect(respuesta.outfitData, isNull, reason: cuerpo);
    }
  });

  test('menos de seis mensajes se envían completos y en orden', () async {
    late http.Request capturada;
    final chat = servicio((request) async {
      capturada = request;
      return http.Response('{"message":"ok"}', 200);
    });

    await chat.responder(<ChatMensaje>[
      const ChatMensaje.usuaria('hola'),
      const ChatMensaje.asistente('¿en qué te ayudo?'),
      const ChatMensaje.usuaria('quiero un outfit'),
    ]);

    final enviados =
        (jsonDecode(capturada.body) as Map<String, dynamic>)['messages']
            as List<dynamic>;
    expect(enviados, hasLength(3));
    expect((enviados.last as Map<String, dynamic>)['role'], 'user');
  });

  test('traduce 401/403, 429, 502 y 503 a fallos tipados', () async {
    Future<ChatException> fallo(int estado) async {
      final chat = servicio((_) async => http.Response('{}', estado));
      try {
        await chat.responder(<ChatMensaje>[mensaje]);
        fail('Debió lanzar un fallo controlado');
      } on ChatException catch (error) {
        return error;
      }
    }

    expect(await fallo(401), isA<ChatSinSesion>());
    expect(await fallo(403), isA<ChatSinSesion>());
    expect(await fallo(429), isA<ChatLimite>());
    expect(await fallo(502), isA<ChatErrorServidor>());
    expect(await fallo(503), isA<ChatNoConfigurado>());
    expect(await fallo(500), isA<ChatErrorServidor>());
    expect(await fallo(400), isA<ChatErrorServidor>());
  });

  test('timeout y caída de red se traducen a sin conexión', () async {
    final porTimeout = servicio(
      (_) => Future<http.Response>.error(TimeoutException('sin respuesta')),
    );
    await expectLater(
      porTimeout.responder(<ChatMensaje>[mensaje]),
      throwsA(isA<ChatSinConexion>()),
    );

    final porRed = servicio(
      (_) => Future<http.Response>.error(http.ClientException('sin ruta')),
    );
    await expectLater(
      porRed.responder(<ChatMensaje>[mensaje]),
      throwsA(isA<ChatSinConexion>()),
    );
  });

  test('sin base o sin token no inventa una petición', () async {
    var llamadas = 0;
    final cliente = MockClient((_) async {
      llamadas++;
      return http.Response('{"message":"ok"}', 200);
    });
    final sinToken = ChatService(
      client: cliente,
      baseUrl: 'https://api.test',
      accessTokenProvider: () => null,
    );
    await expectLater(
      sinToken.responder(<ChatMensaje>[mensaje]),
      throwsA(isA<ChatSinSesion>()),
    );
    final sinBase = ChatService(
      client: cliente,
      baseUrl: '',
      accessTokenProvider: () => 'jwt',
    );
    await expectLater(
      sinBase.responder(<ChatMensaje>[mensaje]),
      throwsA(isA<ChatNoConfigurado>()),
    );
    expect(llamadas, 0);
  });

  test('una respuesta 200 inválida o vacía es error del servidor', () async {
    for (final cuerpo in <String>[
      '{}',
      '{"message":""}',
      '{"message":3}',
      '{"reply":""}',
      'no es json',
    ]) {
      final chat = servicio((_) async => http.Response(cuerpo, 200));
      await expectLater(
        chat.responder(<ChatMensaje>[mensaje]),
        throwsA(isA<ChatErrorServidor>()),
        reason: cuerpo,
      );
    }
  });

  test('sin mensajes válidos no llama al endpoint', () async {
    var llamadas = 0;
    final chat = servicio((_) async {
      llamadas++;
      return http.Response('{"message":"ok"}', 200);
    });
    await expectLater(
      chat.responder(const <ChatMensaje>[
        ChatMensaje(role: 'user', content: '   '),
      ]),
      throwsA(isA<ChatErrorServidor>()),
    );
    expect(llamadas, 0);
  });
}
