import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/services/supabase_auth_gateway.dart';
import 'package:stylemate/features/auth/views/recovery_new_password_screen.dart';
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

  int updateCalls = 0;
  int signOutCalls = 0;
  String? lastPassword;
  Object? error;

  @override
  Future<void> updatePassword(String newPassword) async {
    updateCalls++;
    lastPassword = newPassword;
    if (error != null) {
      throw error!;
    }
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

Future<_FakeGateway> _pumpNewPassword(
  WidgetTester tester, {
  _FakeGateway? gateway,
  VoidCallback? onCompleted,
  bool linkValid = true,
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
      home: RecoveryNewPasswordScreen(
        gateway: fake,
        onCompleted: onCompleted,
        linkValid: linkValid,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fake;
}

Future<void> _fill(WidgetTester tester, String password) async {
  final fields = find.byType(TextField);
  await tester.enterText(fields.at(0), password);
  await tester.enterText(fields.at(1), password);
}

void main() {
  group('P10 — nueva contraseña (RF-112)', () {
    testWidgets('enlace válido muestra dos campos y acción de guardar', (
      tester,
    ) async {
      await _pumpNewPassword(tester);

      expect(find.byType(StyleMateLogo), findsOneWidget);
      expect(find.text('Crea una contraseña nueva'), findsOneWidget);
      final fields = tester
          .widgetList<StyleMateTextField>(find.byType(StyleMateTextField))
          .toList();
      expect(fields, hasLength(2));
      expect(fields[0].label, 'Nueva contraseña');
      expect(fields[1].label, 'Confirmar contraseña');
      final button = tester.widget<StyleMateButton>(
        find.byType(StyleMateButton),
      );
      expect(button.label, 'Guardar contraseña');
    });

    testWidgets('contraseña corta se rechaza antes de llamar al SDK', (
      tester,
    ) async {
      final gateway = await _pumpNewPassword(tester);

      await _fill(tester, 'corta');
      await tester.tap(find.text('Guardar contraseña'));
      await tester.pumpAndSettle();

      expect(gateway.updateCalls, 0);
      expect(
        find.text('La contraseña debe tener al menos 8 caracteres.'),
        findsWidgets,
      );
    });

    testWidgets('confirmación distinta se rechaza', (tester) async {
      final gateway = await _pumpNewPassword(tester);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'password123');
      await tester.enterText(fields.at(1), 'password124');
      await tester.tap(find.text('Guardar contraseña'));
      await tester.pumpAndSettle();

      expect(gateway.updateCalls, 0);
      expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);
    });

    testWidgets('éxito cierra la sesión temporal y avisa al gate', (
      tester,
    ) async {
      final gateway = _FakeGateway();
      var completed = 0;
      await _pumpNewPassword(
        tester,
        gateway: gateway,
        onCompleted: () => completed++,
      );

      await _fill(tester, 'password123');
      await tester.tap(find.text('Guardar contraseña'));
      await tester.pumpAndSettle();

      expect(gateway.updateCalls, 1);
      expect(gateway.lastPassword, 'password123');
      expect(gateway.signOutCalls, 1);
      expect(completed, 1);
      expect(find.text('Contraseña actualizada'), findsOneWidget);
      expect(find.text('Ir al inicio de sesión'), findsOneWidget);
    });

    testWidgets('enlace inválido no muestra campos y ofrece reenviar', (
      tester,
    ) async {
      await _pumpNewPassword(tester, linkValid: false);

      expect(find.text('Enlace no disponible'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Solicitar otro enlace'), findsOneWidget);
    });

    testWidgets('OTP caducado al guardar lleva al estado de enlace inválido', (
      tester,
    ) async {
      final gateway = _FakeGateway()
        ..error = const AuthGatewayException(code: 'otp_expired');
      await _pumpNewPassword(tester, gateway: gateway);

      await _fill(tester, 'password123');
      await tester.tap(find.text('Guardar contraseña'));
      await tester.pumpAndSettle();

      expect(gateway.signOutCalls, 0);
      expect(find.text('Enlace no disponible'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('solicitar otro enlace vuelve a P09', (tester) async {
      final gateway = _FakeGateway();
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: RecoveryNewPasswordScreen(gateway: gateway, linkValid: false),
          routes: <String, WidgetBuilder>{
            '/recovery-request': (_) =>
                const Scaffold(body: Center(child: Text('P09 STUB'))),
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Solicitar otro enlace'));
      await tester.pumpAndSettle();

      expect(find.text('P09 STUB'), findsOneWidget);
    });
  });
}
