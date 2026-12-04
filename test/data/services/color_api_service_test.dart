import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/data/color_api_service.dart';

const String token = 'jwt-de-sesion';

ColorApiService buildService(
  Future<http.Response> Function(http.Request request) handler, {
  String? tokenProvider = token,
}) => ColorApiService(
  client: MockClient(handler),
  baseUrl: 'http://localhost:3000/',
  accessTokenProvider: () => tokenProvider,
);

void main() {
  group('ColorApiService — POST dominante con JWT de sesión', () {
    test(
      'envía bytes con Authorization y octet-stream y lee la respuesta',
      () async {
        late http.Request captured;
        final service = buildService((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'data': {
                'color_id': 'azul',
                'color_nombre': 'Azul',
                'hex_origen': '#1A5FB4',
                'confianza': 0.86,
              },
            }),
            200,
          );
        });
        final bytes = Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, 0x00]);

        final result = await service.detect(bytes);

        expect(result, isNotNull);
        expect(result!.colorId, 'azul');
        expect(result.colorNombre, 'Azul');
        expect(result.hexOrigen, '#1A5FB4');
        expect(result.confianza, 0.86);
        expect(captured.method, 'POST');
        expect(
          captured.url.toString(),
          'http://localhost:3000/api/v1/garments/dominant-color',
        );
        expect(captured.headers['Authorization'], 'Bearer $token');
        expect(captured.headers['Content-Type'], 'application/octet-stream');
        expect(captured.bodyBytes, bytes);
      },
    );

    test('401, 404 y color_id nulo degradan a null sin lanzar', () async {
      for (final status in <int>[401, 404]) {
        final service = buildService(
          (request) async => http.Response(
            jsonEncode({
              'error': {'code': 'UNAUTHORIZED'},
            }),
            status,
          ),
        );
        expect(await service.detect(Uint8List.fromList(<int>[1])), isNull);
      }
      final withoutId = buildService(
        (request) async => http.Response(
          jsonEncode({
            'data': {'color_id': null},
          }),
          200,
        ),
      );
      expect(await withoutId.detect(Uint8List.fromList(<int>[1])), isNull);
    });

    test('sin token, bytes vacíos, cuerpo inválido o timeout: null', () async {
      var calls = 0;
      final noToken = buildService((request) async {
        calls++;
        return http.Response('{}', 200);
      }, tokenProvider: null);
      expect(await noToken.detect(Uint8List.fromList(<int>[1])), isNull);
      expect(calls, 0);

      final broken = buildService(
        (request) async => http.Response('no-es-json', 200),
      );
      expect(await broken.detect(Uint8List.fromList(<int>[1])), isNull);

      final timeout = buildService((request) async {
        throw TimeoutException('sin respuesta');
      });
      expect(await timeout.detect(Uint8List.fromList(<int>[1])), isNull);

      final empty = buildService((request) async => http.Response('{}', 200));
      expect(await empty.detect(Uint8List(0)), isNull);
    });

    test('sin secretos: la única credencial es el JWT de la sesión', () async {
      late http.Request captured;
      final service = buildService((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'data': {'color_id': 'negro'},
          }),
          200,
        );
      });
      await service.detect(Uint8List.fromList(<int>[1]));
      expect(captured.headers['Authorization'], 'Bearer $token');
      expect(captured.headers.containsKey('service_role'), isFalse);
      expect(captured.headers.containsKey('apikey'), isFalse);
    });
  });
}
