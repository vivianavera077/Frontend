import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/data/services/auth_api_service.dart';

AuthApiService buildService(
  Future<http.Response> Function(http.Request request) handler,
) {
  return AuthApiService(
    client: MockClient(handler),
    baseUrl: 'http://localhost:3000/',
  );
}

void main() {
  group('AuthApiService — contrato de la API Express v0.1.0', () {
    test('registro envía el contrato y lee el usuario creado', () async {
      late http.Request captured;
      final service = buildService((request) async {
        captured = request;
        return http.Response(
          jsonEncode({
            'data': {
              'user': {
                'id': 'user-1',
                'email': 'ana@ejemplo.com',
                'email_confirmed_at': null,
              },
            },
          }),
          201,
        );
      });

      final user = await service.register(
        email: 'ana@ejemplo.com',
        password: 'Password123',
        name: '  Ana  ',
      );

      expect(
        captured.url.toString(),
        'http://localhost:3000/api/v1/auth/register',
      );
      expect(captured.headers['Content-Type'], contains('application/json'));

      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['email'], 'ana@ejemplo.com');
      expect(body['password'], 'Password123');
      expect(body['confirmPassword'], 'Password123');
      expect(body['consent'], isTrue);
      expect(body['nombre'], 'Ana');

      expect(user.id, 'user-1');
      expect(user.email, 'ana@ejemplo.com');
      expect(user.emailConfirmedAt, isNull);
    });

    test('registro sin nombre no envía la clave nombre', () async {
      late Map<String, dynamic> body;
      final service = buildService((request) async {
        body = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'data': {
              'user': {
                'id': 'user-1',
                'email': 'ana@ejemplo.com',
                'email_confirmed_at': '2026-11-20T10:00:00Z',
              },
            },
          }),
          201,
        );
      });

      final user = await service.register(
        email: 'ana@ejemplo.com',
        password: 'Password123',
      );

      expect(body.containsKey('nombre'), isFalse);
      expect(user.emailConfirmedAt, '2026-11-20T10:00:00Z');
    });

    test('inicio de sesión lee los tokens de la sesión', () async {
      final service = buildService((request) async {
        expect(
          request.url.toString(),
          'http://localhost:3000/api/v1/auth/login',
        );
        return http.Response(
          jsonEncode({
            'data': {
              'session': {
                'access_token': 'access-token',
                'refresh_token': 'refresh-token',
              },
              'user': {'id': 'user-1', 'email': 'ana@ejemplo.com'},
            },
          }),
          200,
        );
      });

      final result = await service.login(
        email: 'ana@ejemplo.com',
        password: 'Password123',
      );

      expect(result.user.id, 'user-1');
      expect(result.session.accessToken, 'access-token');
      expect(result.session.refreshToken, 'refresh-token');
    });

    test('401 INVALID_CREDENTIALS se convierte en AuthApiException', () async {
      final service = buildService(
        (request) async => http.Response(
          jsonEncode({
            'error': {
              'code': 'INVALID_CREDENTIALS',
              'message': 'Correo o contraseña incorrectos.',
            },
          }),
          401,
        ),
      );

      await expectLater(
        service.login(email: 'ana@ejemplo.com', password: 'Password123'),
        throwsA(
          isA<AuthApiException>()
              .having((e) => e.code, 'code', 'INVALID_CREDENTIALS')
              .having((e) => e.statusCode, 'statusCode', 401),
        ),
      );
    });

    test('400 VALIDATION_ERROR conserva los detalles por campo', () async {
      final service = buildService(
        (request) async => http.Response(
          jsonEncode({
            'error': {
              'code': 'VALIDATION_ERROR',
              'message': 'Los datos enviados no son válidos.',
              'details': [
                {
                  'path': 'password',
                  'message': 'La contraseña debe tener al menos 8 caracteres.',
                },
              ],
            },
          }),
          400,
        ),
      );

      try {
        await service.register(email: 'ana@ejemplo.com', password: 'abc');
        fail('Se esperaba AuthApiException');
      } on AuthApiException catch (error) {
        expect(error.code, 'VALIDATION_ERROR');
        expect(error.details, hasLength(1));
        expect(error.details.first.path, 'password');
        expect(
          error.details.first.message,
          'La contraseña debe tener al menos 8 caracteres.',
        );
      }
    });

    test('503 AUTH_UNAVAILABLE conserva el código del contrato', () async {
      final service = buildService(
        (request) async => http.Response(
          jsonEncode({
            'error': {
              'code': 'AUTH_UNAVAILABLE',
              'message': 'El servicio de cuentas no está disponible.',
            },
          }),
          503,
        ),
      );

      await expectLater(
        service.register(email: 'ana@ejemplo.com', password: 'Password123'),
        throwsA(
          isA<AuthApiException>().having(
            (e) => e.code,
            'code',
            'AUTH_UNAVAILABLE',
          ),
        ),
      );
    });

    test('cuerpo no JSON produce un código HTTP_<status>', () async {
      final service = buildService(
        (request) async => http.Response('<html>error</html>', 500),
      );

      await expectLater(
        service.login(email: 'ana@ejemplo.com', password: 'Password123'),
        throwsA(
          isA<AuthApiException>().having((e) => e.code, 'code', 'HTTP_500'),
        ),
      );
    });

    test(
      'respuesta 200 sin el contrato esperado es UNEXPECTED_RESPONSE',
      () async {
        final service = buildService(
          (request) async => http.Response(jsonEncode({'data': {}}), 200),
        );

        await expectLater(
          service.login(email: 'ana@ejemplo.com', password: 'Password123'),
          throwsA(
            isA<AuthApiException>().having(
              (e) => e.code,
              'code',
              'UNEXPECTED_RESPONSE',
            ),
          ),
        );
      },
    );

    test('fallo de red se reporta como NETWORK_UNAVAILABLE', () async {
      final service = buildService(
        (request) async => throw http.ClientException('sin conexión'),
      );

      await expectLater(
        service.login(email: 'ana@ejemplo.com', password: 'Password123'),
        throwsA(
          isA<AuthApiException>().having(
            (e) => e.code,
            'code',
            'NETWORK_UNAVAILABLE',
          ),
        ),
      );
    });
  });
}
