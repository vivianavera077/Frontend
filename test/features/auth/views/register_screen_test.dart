import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/models/auth_models.dart';
import 'package:stylemate/data/repositories/auth_repository.dart';
import 'package:stylemate/features/auth/views/register_screen.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_card.dart';
import 'package:stylemate/features/auth/widgets/auth_text_field.dart';

class FakeAuthRepository implements AuthRepository {
  int registerCalls = 0;

  @override
  Future<AuthResult> register({required RegistrationPayload payload}) async {
    registerCalls++;
    return AuthResult.pendingVerification(email: payload.email);
  }

  @override
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    return AuthResult.success(userId: 'user-1', email: email);
  }
}

Future<FakeAuthRepository> pumpRegister(WidgetTester tester) async {
  final repository = FakeAuthRepository();
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: RegisterScreen(repository: repository),
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

void main() {
  group('P02 — pantalla de registro', () {
    testWidgets('tarjeta con los cuatro campos y el enlace al login', (
      tester,
    ) async {
      await pumpRegister(tester);

      expect(find.byType(AuthCard), findsOneWidget);
      expect(find.text('CREA TU ESTILO'), findsOneWidget);
      expect(find.text('Crear cuenta'), findsOneWidget);

      final fields = tester
          .widgetList<StyleMateTextField>(find.byType(StyleMateTextField))
          .toList();
      expect(fields.map((field) => field.label).toList(), [
        'Nombre',
        'Correo electrónico',
        'Contraseña',
        'Confirmar contraseña',
      ]);
      expect(fields[0].optional, isTrue);
      expect(fields[1].optional, isFalse);

      expect(find.text('¿Ya tienes cuenta? Inicia sesión'), findsOneWidget);
    });

    testWidgets('usa el fondo claro del inicio de sesión, no negro', (
      tester,
    ) async {
      await pumpRegister(tester);

      final Scaffold registro = tester.widget<Scaffold>(
        find.byType(Scaffold).first,
      );
      expect(registro.backgroundColor, StyleMateColors.oldMoneyBackground);
      expect(registro.backgroundColor, isNot(Colors.black));
    });

    testWidgets('la casilla de términos no está premarcada', (tester) async {
      final repository = await pumpRegister(tester);

      expect(find.byIcon(Icons.check), findsNothing);
      expect(find.text('La aceptación es obligatoria.'), findsOneWidget);

      final button = tester.widget<StyleMateButton>(
        find.byType(StyleMateButton),
      );
      expect(button.label, 'Registrar cuenta');
      expect(button.enabled, isFalse);

      await tester.tap(
        find.text('Acepto los Términos de Uso y la Política de Privacidad.'),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(repository.registerCalls, 0);
    });

    testWidgets('ambas contraseñas se pueden mostrar', (tester) async {
      await pumpRegister(tester);

      expect(find.byTooltip('Mostrar contraseña'), findsOneWidget);
      expect(find.byTooltip('Mostrar confirmación'), findsOneWidget);

      await tester.tap(find.byTooltip('Mostrar contraseña'));
      await tester.tap(find.byTooltip('Mostrar confirmación'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Ocultar contraseña'), findsOneWidget);
      expect(find.byTooltip('Ocultar confirmación'), findsOneWidget);
    });

    testWidgets('valida en vivo correo, contraseñas y términos', (
      tester,
    ) async {
      await pumpRegister(tester);

      await tester.enterText(find.byType(TextField).at(1), 'ana@correo');
      await tester.enterText(find.byType(TextField).at(2), 'abc');
      await tester.enterText(find.byType(TextField).at(3), 'xyz');
      await tester.pumpAndSettle();

      expect(
        find.text('Ingresa un correo electrónico válido.'),
        findsOneWidget,
      );
      expect(
        find.text('La contraseña debe tener al menos 8 caracteres.'),
        findsOneWidget,
      );
      expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);
      expect(find.text('Debes aceptar para continuar.'), findsOneWidget);
    });

    testWidgets('registro válido termina en «Cuenta creada»', (tester) async {
      final repository = await pumpRegister(tester);

      await tester.enterText(find.byType(TextField).at(0), 'Ana');
      await tester.enterText(find.byType(TextField).at(1), 'ana@ejemplo.com');
      await tester.enterText(find.byType(TextField).at(2), 'Password123');
      await tester.enterText(find.byType(TextField).at(3), 'Password123');
      await tester.pumpAndSettle();
      await tester.tap(
        find.text('Acepto los Términos de Uso y la Política de Privacidad.'),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Registrar cuenta'));
      await tester.pumpAndSettle();

      expect(repository.registerCalls, 1);
      expect(find.text('Cuenta creada'), findsOneWidget);
      expect(find.textContaining('ana@ejemplo.com'), findsOneWidget);
    });

    testWidgets('sin credenciales avisa de la configuración pendiente', (
      tester,
    ) async {
      await pumpRegister(tester);

      expect(find.text('Configuración pendiente'), findsOneWidget);
    });
  });
}
