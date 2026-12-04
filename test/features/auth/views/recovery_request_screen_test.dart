import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/services/supabase_auth_gateway.dart';
import 'package:stylemate/features/auth/views/recovery_request_screen.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_text_field.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';

class _FakeGateway extends SupabaseAuthGateway {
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
  Object? error;

  @override
  Future<void> sendPasswordReset(String email) async {
    resetCalls++;
    if (error != null) {
      throw error!;
    }
  }
}

Future<_FakeGateway> _pumpRequest(
  WidgetTester tester, {
  _FakeGateway? gateway,
  VoidCallback? onBackToLogin,
}) async {
  final fake = gateway ?? _FakeGateway();
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: RecoveryRequestScreen(gateway: fake, onBackToLogin: onBackToLogin),
    ),
  );
  await tester.pumpAndSettle();
  return fake;
}

void main() {
  group('P09 — solicitar recuperación (RF-112)', () {
    testWidgets('muestra logotipo, cabecera y campo de correo', (tester) async {
      await _pumpRequest(tester);

      expect(find.byType(StyleMateLogo), findsOneWidget);
      expect(find.text('Recupera tu cuenta'), findsOneWidget);
      expect(find.text('Restablece tu contraseña'), findsOneWidget);
      final fields = tester.widgetList<StyleMateTextField>(
        find.byType(StyleMateTextField),
      );
      expect(fields, hasLength(1));
      expect(fields.first.label, 'Correo electrónico');
      final button = tester.widget<StyleMateButton>(
        find.byType(StyleMateButton),
      );
      expect(button.label, 'Enviar enlace');
    });

    testWidgets('correo inválido muestra error sin enviar', (tester) async {
      final gateway = await _pumpRequest(tester);

      await tester.enterText(find.byType(TextField), 'correo-invalido');
      await tester.tap(find.text('Enviar enlace'));
      await tester.pumpAndSettle();

      expect(gateway.resetCalls, 0);
      expect(
        find.text('Ingresa un correo electrónico válido.'),
        findsOneWidget,
      );
    });

    testWidgets('confirmación neutral no revela si existe la cuenta', (
      tester,
    ) async {
      final gateway = await _pumpRequest(tester);

      await tester.enterText(find.byType(TextField), 'usuaria@correo.com');
      await tester.tap(find.text('Enviar enlace'));
      await tester.pumpAndSettle();

      expect(gateway.resetCalls, 1);
      expect(find.text('Revisa tu correo'), findsWidgets);
      expect(find.textContaining('Si existe una cuenta'), findsOneWidget);
      expect(find.textContaining('usuaria@correo.com'), findsOneWidget);
      expect(find.text('Solicitar otro enlace'), findsOneWidget);

      await tester.tap(find.text('Solicitar otro enlace'));
      await tester.pumpAndSettle();
      expect(find.text('Enviar enlace'), findsOneWidget);
      expect(gateway.resetCalls, 1);
    });

    testWidgets('error conserva el correo y avisa del límite por hora', (
      tester,
    ) async {
      final gateway = _FakeGateway()
        ..error = const AuthGatewayException(
          code: 'over_email_send_rate_limit',
        );
      await _pumpRequest(tester, gateway: gateway);

      await tester.enterText(find.byType(TextField), 'usuaria@correo.com');
      await tester.tap(find.text('Enviar enlace'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('No pudimos enviar el enlace'),
        findsOneWidget,
      );
      expect(
        find.text('Por seguridad, el envío tiene un límite por hora.'),
        findsOneWidget,
      );
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, 'usuaria@correo.com');
    });

    testWidgets('volver al inicio de sesión usa el callback', (tester) async {
      var calls = 0;
      await _pumpRequest(tester, onBackToLogin: () => calls++);

      await tester.tap(find.text('Volver al inicio de sesión'));
      await tester.pumpAndSettle();

      expect(calls, 1);
    });
  });
}
