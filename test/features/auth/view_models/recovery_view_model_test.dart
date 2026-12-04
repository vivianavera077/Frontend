import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/services/supabase_auth_gateway.dart';
import 'package:stylemate/features/auth/view_models/recovery_view_model.dart';

class _FakeRecoveryGateway extends SupabaseAuthGateway {
  @override
  bool get isAvailable => true;

  @override
  Future<AuthGatewayResult> signUp({
    required String email,
    required String password,
    String? nombre,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<AuthGatewayResult> signInWithPassword({
    required String email,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  int resetCalls = 0;
  int updateCalls = 0;
  int signOutCalls = 0;
  String? lastEmail;
  String? lastPassword;
  Completer<void>? pendingReset;
  Object? resetError;
  Object? updateError;

  @override
  Future<void> sendPasswordReset(String email) async {
    resetCalls++;
    lastEmail = email;
    final pending = pendingReset;
    if (pending != null) {
      await pending.future;
    }
    if (resetError != null) {
      throw resetError!;
    }
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    updateCalls++;
    lastPassword = newPassword;
    if (updateError != null) {
      throw updateError!;
    }
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

void main() {
  group('RecoveryViewModel — P09 solicitud (RF-112)', () {
    test('rechaza correo inválido sin contactar al proveedor', () async {
      final gateway = _FakeRecoveryGateway();
      final viewModel = RecoveryViewModel(gateway: gateway);
      viewModel.emailController.text = 'correo-invalido';

      await viewModel.requestLink();

      expect(gateway.resetCalls, 0);
      expect(viewModel.fieldErrors['email'], isNotNull);
      expect(viewModel.status, RecoveryStatus.idle);
      viewModel.dispose();
    });

    test(
      'éxito envía el correo normalizado y confirma con mensaje neutral',
      () async {
        final gateway = _FakeRecoveryGateway();
        final viewModel = RecoveryViewModel(gateway: gateway);
        viewModel.emailController.text = '  Usuaria@StyleMate.COM ';

        await viewModel.requestLink();

        expect(gateway.resetCalls, 1);
        expect(gateway.lastEmail, 'Usuaria@stylemate.com');
        expect(viewModel.status, RecoveryStatus.sent);
        expect(viewModel.sentMessage, contains('Si existe una cuenta'));
        expect(viewModel.sentMessage, contains('Usuaria@stylemate.com'));
        viewModel.dispose();
      },
    );

    test(
      'fallo de red mantiene el correo y el mismo mensaje neutral',
      () async {
        final gateway = _FakeRecoveryGateway()
          ..resetError = const AuthGatewayException(code: 'network_error');
        final viewModel = RecoveryViewModel(gateway: gateway);
        viewModel.emailController.text = 'usuaria@correo.com';

        await viewModel.requestLink();

        expect(viewModel.status, RecoveryStatus.error);
        expect(viewModel.errorMessage, RecoveryViewModel.sendErrorMessage);
        expect(viewModel.errorMessage, isNot(contains('no encontrada')));
        expect(viewModel.emailController.text, 'usuaria@correo.com');
        viewModel.dispose();
      },
    );

    test('límite por hora no revela existencia de cuenta', () async {
      final gateway = _FakeRecoveryGateway()
        ..resetError = const AuthGatewayException(
          code: 'over_email_send_rate_limit',
        );
      final viewModel = RecoveryViewModel(gateway: gateway);
      viewModel.emailController.text = 'usuaria@correo.com';

      await viewModel.requestLink();

      expect(viewModel.status, RecoveryStatus.error);
      expect(viewModel.errorMessage, RecoveryViewModel.sendErrorMessage);
      expect(RecoveryViewModel.limitNote, contains('límite por hora'));
      viewModel.dispose();
    });

    test('bloquea el doble envío mientras hay una petición en curso', () async {
      final pending = Completer<void>();
      final gateway = _FakeRecoveryGateway()..pendingReset = pending;
      final viewModel = RecoveryViewModel(gateway: gateway);
      viewModel.emailController.text = 'usuaria@correo.com';

      final first = viewModel.requestLink();
      expect(viewModel.isSending, isTrue);
      await viewModel.requestLink();
      expect(gateway.resetCalls, 1);

      pending.complete();
      await first;
      expect(viewModel.status, RecoveryStatus.sent);
      viewModel.dispose();
    });
  });

  group('RecoveryViewModel — P10 nueva contraseña (RF-112)', () {
    test('rechaza contraseña corta y confirmación distinta', () async {
      final gateway = _FakeRecoveryGateway();
      final viewModel = RecoveryViewModel(gateway: gateway);
      viewModel.passwordController.text = 'corta';
      viewModel.confirmPasswordController.text = 'corta';

      await viewModel.submitNewPassword();
      expect(viewModel.fieldErrors['password'], isNotNull);
      expect(gateway.updateCalls, 0);

      viewModel.passwordController.text = 'password123';
      viewModel.confirmPasswordController.text = 'password124';
      await viewModel.submitNewPassword();
      expect(viewModel.fieldErrors['confirmPassword'], isNotNull);
      expect(gateway.updateCalls, 0);
      viewModel.dispose();
    });

    test('éxito guarda, cierra la sesión temporal y avisa al gate', () async {
      final gateway = _FakeRecoveryGateway();
      var completed = 0;
      final viewModel = RecoveryViewModel(
        gateway: gateway,
        onCompleted: () => completed++,
      );
      viewModel.passwordController.text = 'password123';
      viewModel.confirmPasswordController.text = 'password123';

      await viewModel.submitNewPassword();

      expect(gateway.updateCalls, 1);
      expect(gateway.lastPassword, 'password123');
      expect(gateway.signOutCalls, 1);
      expect(viewModel.status, RecoveryStatus.success);
      expect(completed, 1);
      expect(viewModel.passwordController.text, isEmpty);
      expect(viewModel.confirmPasswordController.text, isEmpty);
      viewModel.dispose();
    });

    test('enlace caducado muestra error y permite pedir otro', () async {
      final gateway = _FakeRecoveryGateway()
        ..updateError = const AuthGatewayException(code: 'otp_expired');
      final viewModel = RecoveryViewModel(gateway: gateway);
      viewModel.passwordController.text = 'password123';
      viewModel.confirmPasswordController.text = 'password123';

      await viewModel.submitNewPassword();

      expect(viewModel.status, RecoveryStatus.invalidLink);
      expect(viewModel.errorMessage, RecoveryViewModel.invalidLinkMessage);
      expect(gateway.signOutCalls, 0);
      viewModel.dispose();
    });

    test('linkValid=false arranca en enlace inválido sin campos', () {
      final viewModel = RecoveryViewModel(
        gateway: _FakeRecoveryGateway(),
        linkValid: false,
      );
      expect(viewModel.status, RecoveryStatus.invalidLink);
      expect(viewModel.errorMessage, RecoveryViewModel.invalidLinkMessage);
      viewModel.dispose();
    });
  });
}
