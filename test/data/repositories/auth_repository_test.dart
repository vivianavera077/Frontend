import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/models/auth_models.dart';
import 'package:stylemate/data/repositories/auth_repository.dart';
import 'package:stylemate/data/services/auth_error_messages.dart';
import 'package:stylemate/data/services/supabase_auth_gateway.dart';

/// Cliente Supabase falso e inyectable: nunca abre red ni inicializa el SDK.
class _FakeAuthGateway extends SupabaseAuthGateway {
  _FakeAuthGateway({
    this.isAvailable = true,
    this.signUpResult,
    this.signInResult,
    this.signUpError,
    this.signInError,
  });

  @override
  bool isAvailable;

  final AuthGatewayResult? signUpResult;
  final AuthGatewayResult? signInResult;
  final AuthGatewayException? signUpError;
  final AuthGatewayException? signInError;

  int signUpCalls = 0;
  int signInCalls = 0;
  String? lastName;
  String? lastEmail;
  String? lastPassword;

  @override
  Future<AuthGatewayResult> signUp({
    required String email,
    required String password,
    String? nombre,
  }) async {
    signUpCalls++;
    lastEmail = email;
    lastPassword = password;
    lastName = nombre;
    if (signUpError != null) {
      throw signUpError!;
    }
    return signUpResult ??
        const AuthGatewayResult(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          emailConfirmed: false,
          sessionEstablished: false,
        );
  }

  @override
  Future<AuthGatewayResult> signInWithPassword({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    lastEmail = email;
    lastPassword = password;
    if (signInError != null) {
      throw signInError!;
    }
    return signInResult ??
        const AuthGatewayResult(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          emailConfirmed: true,
          sessionEstablished: true,
        );
  }
}

const _payload = RegistrationPayload(
  name: 'Ana',
  email: 'ana@ejemplo.com',
  password: 'Password123',
  termsAccepted: true,
);

void main() {
  group('SupabaseAuthRepository — sin configuración no hay autenticación', () {
    test('registro devuelve unavailable sin llamar al SDK', () async {
      final gateway = _FakeAuthGateway(isAvailable: false);
      final repository = SupabaseAuthRepository(gateway: gateway);

      final result = await repository.register(payload: _payload);

      expect(result.type, AuthResultType.unavailable);
      expect(result.errorMessage, AuthErrorMessages.notConfigured);
      expect(result.isSuccess, isFalse);
      expect(gateway.signUpCalls, 0);
    });

    test('inicio de sesión devuelve unavailable y no simula sesión', () async {
      final gateway = _FakeAuthGateway(isAvailable: false);
      final repository = SupabaseAuthRepository(gateway: gateway);

      final result = await repository.login(
        email: 'ana@ejemplo.com',
        password: 'Password123',
      );

      expect(result.type, AuthResultType.unavailable);
      expect(result.userId, isNull);
      expect(result.isSuccess, isFalse);
      expect(gateway.signInCalls, 0);
    });
  });

  group('SupabaseAuthRepository — registro directo (RF-101)', () {
    test(
      'correo sin confirmar deja la verificación pendiente (D-01)',
      () async {
        final gateway = _FakeAuthGateway();
        final repository = SupabaseAuthRepository(gateway: gateway);

        final result = await repository.register(payload: _payload);

        expect(result.type, AuthResultType.pendingVerification);
        expect(result.email, 'ana@ejemplo.com');
        expect(result.userId, isNull);
        expect(gateway.lastEmail, 'ana@ejemplo.com');
        expect(gateway.lastPassword, 'Password123');
        expect(gateway.lastName, 'Ana');
      },
    );

    test('correo confirmado devuelve éxito con el usuario real', () async {
      final gateway = _FakeAuthGateway(
        signUpResult: const AuthGatewayResult(
          userId: 'user-42',
          email: 'ana@ejemplo.com',
          emailConfirmed: true,
          sessionEstablished: true,
        ),
      );
      final repository = SupabaseAuthRepository(gateway: gateway);

      final result = await repository.register(payload: _payload);

      expect(result.type, AuthResultType.success);
      expect(result.userId, 'user-42');
      expect(gateway.signUpCalls, 1);
    });

    test('cuenta existente se traduce a duplicado', () async {
      final codes = ['user_already_exists', 'email_taken'];
      for (final code in codes) {
        final repository = SupabaseAuthRepository(
          gateway: _FakeAuthGateway(
            signUpError: AuthGatewayException(code: code),
          ),
        );
        final result = await repository.register(payload: _payload);
        expect(result.type, AuthResultType.duplicate);
        expect(result.email, 'ana@ejemplo.com');
      }
    });

    test(
      'correo inválido o dominio no autorizado son datos inválidos',
      () async {
        final cases = <String, String>{
          'email_address_invalid': AuthErrorMessages.emailInvalid,
          'email_address_not_authorized': AuthErrorMessages.emailNotAuthorized,
        };
        for (final entry in cases.entries) {
          final repository = SupabaseAuthRepository(
            gateway: _FakeAuthGateway(
              signUpError: AuthGatewayException(code: entry.key),
            ),
          );
          final result = await repository.register(payload: _payload);
          expect(result.type, AuthResultType.invalidData);
          expect(result.errorMessage, entry.value);
        }
      },
    );

    test('límite de envío de correo se traduce a no disponible', () async {
      final repository = SupabaseAuthRepository(
        gateway: _FakeAuthGateway(
          signUpError: const AuthGatewayException(
            code: 'over_email_send_rate_limit',
            statusCode: '429',
          ),
        ),
      );

      final result = await repository.register(payload: _payload);

      expect(result.type, AuthResultType.unavailable);
      expect(result.errorMessage, AuthErrorMessages.rateLimited);
    });
  });

  group('SupabaseAuthRepository — inicio de sesión directo (RF-103)', () {
    test('sesión real del SDK devuelve éxito', () async {
      final gateway = _FakeAuthGateway();
      final repository = SupabaseAuthRepository(gateway: gateway);

      final result = await repository.login(
        email: 'ana@ejemplo.com',
        password: 'Password123',
      );

      expect(result.type, AuthResultType.success);
      expect(result.userId, 'user-1');
      expect(gateway.signInCalls, 1);
    });

    test('sin sesión persistida no se inventa un ingreso', () async {
      final repository = SupabaseAuthRepository(
        gateway: _FakeAuthGateway(
          signInResult: const AuthGatewayResult(
            userId: 'user-1',
            email: 'ana@ejemplo.com',
            emailConfirmed: true,
            sessionEstablished: false,
          ),
        ),
      );

      final result = await repository.login(
        email: 'ana@ejemplo.com',
        password: 'Password123',
      );

      expect(result.type, AuthResultType.unavailable);
      expect(result.errorMessage, AuthErrorMessages.sessionFailed);
    });

    test('credenciales inválidas usan mensaje neutro en español', () async {
      final repository = SupabaseAuthRepository(
        gateway: _FakeAuthGateway(
          signInError: const AuthGatewayException(code: 'invalid_credentials'),
        ),
      );

      final result = await repository.login(
        email: 'ana@ejemplo.com',
        password: 'Password123',
      );

      expect(result.type, AuthResultType.failure);
      expect(result.errorMessage, AuthErrorMessages.invalidCredentials);
    });

    test('correo sin confirmar muestra mensaje explícito', () async {
      final repository = SupabaseAuthRepository(
        gateway: _FakeAuthGateway(
          signInError: const AuthGatewayException(code: 'email_not_confirmed'),
        ),
      );

      final result = await repository.login(
        email: 'ana@ejemplo.com',
        password: 'Password123',
      );

      expect(result.type, AuthResultType.invalidData);
      expect(result.errorMessage, AuthErrorMessages.emailNotConfirmed);
    });
  });

  test(
    'ApiAuthRepository conserva el nombre y delega en Supabase directo',
    () async {
      final gateway = _FakeAuthGateway();
      final repository = ApiAuthRepository(gateway: gateway);

      final result = await repository.register(payload: _payload);

      expect(result.type, AuthResultType.pendingVerification);
      expect(gateway.signUpCalls, 1);
    },
  );
}
