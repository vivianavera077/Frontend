import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/services/auth_api_service.dart';
import 'package:stylemate/data/services/auth_error_messages.dart';

void main() {
  group('AuthErrorMessages — mensajes en español del contrato', () {
    test('servicio no disponible y ruta inexistente', () {
      expect(
        AuthErrorMessages.forApiError(
          const AuthApiException(
            code: AuthApiErrorCode.authUnavailable,
            message: 'x',
            statusCode: 503,
          ),
        ),
        AuthErrorMessages.unavailable,
      );
      expect(
        AuthErrorMessages.forApiError(
          const AuthApiException(
            code: AuthApiErrorCode.routeNotFound,
            message: 'x',
            statusCode: 404,
          ),
        ),
        AuthErrorMessages.unavailable,
      );
    });

    test('correo duplicado y credenciales inválidas', () {
      expect(
        AuthErrorMessages.forApiError(
          const AuthApiException(
            code: AuthApiErrorCode.emailTaken,
            message: 'x',
            statusCode: 409,
          ),
        ),
        AuthErrorMessages.emailTaken,
      );
      expect(
        AuthErrorMessages.forApiError(
          const AuthApiException(
            code: AuthApiErrorCode.invalidCredentials,
            message: 'x',
            statusCode: 401,
          ),
        ),
        AuthErrorMessages.invalidCredentials,
      );
    });

    test('red, límite de intentos y sesión', () {
      for (final code in const [
        AuthApiErrorCode.networkUnavailable,
        AuthApiErrorCode.networkTimeout,
      ]) {
        expect(
          AuthErrorMessages.forApiError(
            AuthApiException(code: code, message: 'x'),
          ),
          AuthErrorMessages.network,
        );
      }
      expect(
        AuthErrorMessages.forApiError(
          const AuthApiException(
            code: AuthApiErrorCode.rateLimited,
            message: 'x',
            statusCode: 429,
          ),
        ),
        AuthErrorMessages.rateLimited,
      );
      expect(
        AuthErrorMessages.forApiError(
          const AuthApiException(
            code: AuthApiErrorCode.sessionFailed,
            message: 'x',
          ),
        ),
        AuthErrorMessages.sessionFailed,
      );
    });

    test('validación usa el primer detalle y si falta el genérico', () {
      expect(
        AuthErrorMessages.forApiError(
          const AuthApiException(
            code: AuthApiErrorCode.validationError,
            message: 'x',
            statusCode: 400,
            details: [
              AuthApiFieldError(
                path: 'email',
                message: 'El correo no tiene un formato válido.',
              ),
            ],
          ),
        ),
        'El correo no tiene un formato válido.',
      );
      expect(
        AuthErrorMessages.forApiError(
          const AuthApiException(
            code: AuthApiErrorCode.validationError,
            message: 'x',
            statusCode: 400,
          ),
        ),
        AuthErrorMessages.invalidData,
      );
    });

    test('código desconocido usa el mensaje genérico', () {
      expect(
        AuthErrorMessages.forApiError(
          const AuthApiException(code: 'OTRO', message: 'x'),
        ),
        AuthErrorMessages.generic,
      );
    });
  });
}
