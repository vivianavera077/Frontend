import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/models/auth_models.dart';
import 'package:stylemate/data/repositories/auth_repository.dart';
import 'package:stylemate/features/auth/view_models/login_view_model.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({this.loginResult});
  final Future<AuthResult>? loginResult;
  int loginCallCount = 0;
  int registerCallCount = 0;

  @override
  Future<AuthResult> register({required RegistrationPayload payload}) async {
    registerCallCount++;
    return AuthResult.failure(errorMessage: 'not_implemented');
  }

  @override
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    loginCallCount++;
    return loginResult ??
        AuthResult.failure(errorMessage: 'invalid_credentials');
  }
}

void main() {
  group('LoginViewModel — RF-103 (inicio de sesión)', () {
    test('estado inicial: formulario inválido sin envío', () {
      final viewModel = LoginViewModel(repository: _FakeAuthRepository());

      expect(viewModel.status, LoginStatus.idle);
      expect(viewModel.isFormValid, isFalse);
      expect(viewModel.isLoading, isFalse);
      expect(viewModel.errorMessage, isNull);
    });

    test('no envía credenciales vacías', () async {
      final fake = _FakeAuthRepository();
      final viewModel = LoginViewModel(repository: fake);

      await viewModel.submit();

      expect(fake.loginCallCount, 0);
      expect(viewModel.status, LoginStatus.idle);
    });

    test('envía credenciales válidas y transiciona a sesión exitosa', () async {
      final fake = _FakeAuthRepository(
        loginResult: Future<AuthResult>.value(
          AuthResult.success(userId: 'user-1', email: 'ana@ejemplo.com'),
        ),
      );
      final viewModel = LoginViewModel(repository: fake);

      viewModel.emailController.text = 'ana@ejemplo.com';
      viewModel.passwordController.text = 'Password123';
      expect(viewModel.validate(), isTrue);
      expect(viewModel.isFormValid, isTrue);

      await viewModel.submit();

      expect(fake.loginCallCount, 1);
      expect(viewModel.status, LoginStatus.success);
      expect(viewModel.errorMessage, isNull);
    });

    test('muestra mensaje neutro ante credenciales inválidas', () async {
      final fake = _FakeAuthRepository();
      final viewModel = LoginViewModel(repository: fake);

      viewModel.emailController.text = 'ana@ejemplo.com';
      viewModel.passwordController.text = 'Password123';

      await viewModel.submit();

      expect(viewModel.status, LoginStatus.failure);
      expect(viewModel.errorMessage, 'Correo o contraseña incorrectos.');
    });

    test('evita doble envío mientras está en carga', () async {
      final completer = Completer<AuthResult>();
      final fake = _FakeAuthRepository(loginResult: completer.future);
      final viewModel = LoginViewModel(repository: fake);

      viewModel.emailController.text = 'ana@ejemplo.com';
      viewModel.passwordController.text = 'Password123';

      final first = viewModel.submit();
      final second = viewModel.submit();
      completer.complete(
        AuthResult.failure(errorMessage: 'invalid_credentials'),
      );
      await first;
      await second;

      expect(fake.loginCallCount, 1);
    });
  });
}
