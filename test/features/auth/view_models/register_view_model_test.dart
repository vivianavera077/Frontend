import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/models/auth_models.dart';
import 'package:stylemate/data/repositories/auth_repository.dart';
import 'package:stylemate/features/auth/view_models/register_view_model.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({this.registerResult});
  final Future<AuthResult>? registerResult;
  int registerCallCount = 0;
  int loginCallCount = 0;
  Future<AuthResult>? loginResult;

  @override
  Future<AuthResult> register({required RegistrationPayload payload}) async {
    registerCallCount++;
    return registerResult ?? AuthResult.failure(errorMessage: 'auth_failure');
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
  group('RegisterViewModel — RF-101 + RF-102', () {
    test('estado inicial: formulario inválido sin envío', () {
      final viewModel = RegisterViewModel(repository: _FakeAuthRepository());

      expect(viewModel.status, RegisterStatus.idle);
      expect(viewModel.isFormValid, isFalse);
      expect(viewModel.isLoading, isFalse);
    });

    test('no envía datos inválidos', () async {
      final fake = _FakeAuthRepository();
      final viewModel = RegisterViewModel(repository: fake);

      viewModel.emailController.text = 'ana@corre';
      viewModel.passwordController.text = 'abc';
      viewModel.confirmPasswordController.text = 'xyz';
      viewModel.termsAccepted = false;

      await viewModel.submit();

      expect(fake.registerCallCount, 0);
      expect(viewModel.status, RegisterStatus.idle);
      expect(viewModel.fieldErrors['email'], isNotNull);
      expect(viewModel.fieldErrors['password'], isNotNull);
      expect(viewModel.fieldErrors['confirmPassword'], isNotNull);
      expect(viewModel.fieldErrors['terms'], isNotNull);
    });

    test(
      'envía registro válido y transiciona a éxito con verificación pendiente',
      () async {
        final fake = _FakeAuthRepository(
          registerResult: Future<AuthResult>.value(
            AuthResult.pendingVerification(email: 'ana@ejemplo.com'),
          ),
        );
        final viewModel = RegisterViewModel(repository: fake);

        viewModel.nameController.text = 'Ana';
        viewModel.emailController.text = 'ana@ejemplo.com';
        viewModel.passwordController.text = 'Password123';
        viewModel.confirmPasswordController.text = 'Password123';
        viewModel.termsAccepted = true;

        expect(viewModel.validate(), isTrue);
        expect(viewModel.isFormValid, isTrue);
        await viewModel.submit();

        expect(fake.registerCallCount, 1);
        expect(viewModel.status, RegisterStatus.success);
        expect(viewModel.successMessage, contains('ana@ejemplo.com'));
      },
    );

    test('maneja correo duplicado con estado neutro', () async {
      final fake = _FakeAuthRepository(
        registerResult: Future<AuthResult>.value(
          AuthResult.duplicate(email: 'ana@ejemplo.com'),
        ),
      );
      final viewModel = RegisterViewModel(repository: fake);

      viewModel.emailController.text = 'ana@ejemplo.com';
      viewModel.passwordController.text = 'Password123';
      viewModel.confirmPasswordController.text = 'Password123';
      viewModel.termsAccepted = true;

      await viewModel.submit();

      expect(viewModel.status, RegisterStatus.duplicate);
      expect(viewModel.duplicateMessage, isNotNull);
    });

    test('evita doble envío mientras está en carga', () async {
      final completer = Completer<AuthResult>();
      final fake = _FakeAuthRepository(registerResult: completer.future);
      final viewModel = RegisterViewModel(repository: fake);

      viewModel.emailController.text = 'ana@ejemplo.com';
      viewModel.passwordController.text = 'Password123';
      viewModel.confirmPasswordController.text = 'Password123';
      viewModel.termsAccepted = true;

      final first = viewModel.submit();
      final second = viewModel.submit();
      completer.complete(
        AuthResult.pendingVerification(email: 'ana@ejemplo.com'),
      );
      await first;
      await second;

      expect(fake.registerCallCount, 1);
    });
  });
}
