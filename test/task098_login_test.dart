import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/data/models/auth_models.dart';
import 'package:stylemate/data/repositories/auth_repository.dart';
import 'package:stylemate/features/auth/views/login_screen.dart';
import 'package:stylemate/features/auth/widgets/auth_alerta.dart';
import 'package:stylemate/features/auth/widgets/auth_success_panel.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({this.result, this.gate});

  AuthResult? result;
  Completer<AuthResult>? gate;
  int loginCalls = 0;
  String? lastEmail;
  String? lastPassword;

  @override
  Future<AuthResult> register({required RegistrationPayload payload}) async {
    return AuthResult.pendingVerification(email: payload.email);
  }

  @override
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    loginCalls++;
    lastEmail = email;
    lastPassword = password;
    final completer = gate;
    if (completer != null) {
      return completer.future;
    }
    return result ?? AuthResult.failure(errorMessage: 'invalid_credentials');
  }
}

Future<void> _pumpLogin(
  WidgetTester tester, {
  required AuthRepository repository,
  VoidCallback? onAuthenticated,
  VoidCallback? onRecoveryRequested,
  Size size = const Size(390, 844),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: LoginScreen(
        repository: repository,
        onAuthenticated: onAuthenticated,
        onRecoveryRequested: onRecoveryRequested,
      ),
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        );
      },
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _enterValidCredentials(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).at(0), '  Ana@Ejemplo.com  ');
  await tester.enterText(find.byType(TextField).at(1), 'Password123');
  await tester.pump();
}

void main() {
  testWidgets(
    'TASK-098 reconstruye el hero, la card, los campos y acciones exactos',
    (tester) async {
      final repository = _FakeAuthRepository();
      await _pumpLogin(
        tester,
        repository: repository,
        size: const Size(412, 900),
      );

      expect(find.byType(StyleMateLogo), findsOneWidget);
      expect(find.bySemanticsLabel('StyleMate'), findsOneWidget);
      // TASK-098 R07: la bienvenida redundante se eliminó del diseño aprobado.
      expect(find.text('Bienvenida a StyleMate'), findsNothing);
      expect(find.text('Tu estilo empieza aquí'), findsOneWidget);
      expect(
        find.text(
          'Organiza tu armario, crea outfits y recibe sugerencias con estilo.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Correo electrónico'), findsOneWidget);
      expect(find.text('Ingresa tu correo'), findsOneWidget);
      expect(find.textContaining('Contraseña'), findsOneWidget);
      expect(find.text('Ingresa tu contraseña'), findsOneWidget);
      expect(find.text('Iniciar sesión'), findsOneWidget);
      expect(find.text('¿Olvidaste tu contraseña?'), findsOneWidget);
      expect(find.text('¿No tienes cuenta? Crear cuenta'), findsOneWidget);
      expect(find.byTooltip('Mostrar contraseña'), findsOneWidget);
      expect(find.text('Entrar'), findsNothing);
      expect(find.text('Reintentar'), findsNothing);

      final logoImage = tester.widget<Image>(
        find.descendant(
          of: find.byType(StyleMateLogo),
          matching: find.byType(Image),
        ),
      );
      expect(
        (logoImage.image as AssetImage).assetName,
        StyleMateLogo.assetPath,
      );
      expect(
        StyleMateLogo.assetPath,
        'assets/images/stylemate_logo_oficial_transparente.png',
      );

      final assetImages = tester.widgetList<Image>(find.byType(Image));
      final watermarks = assetImages.where(
        (image) =>
            image.image is AssetImage &&
            (image.image as AssetImage).assetName == StyleMateLogo.assetPath,
      );
      expect(watermarks, hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'TASK-098 conserva autenticación, normalización, éxito y recuperación',
    (tester) async {
      final repository = _FakeAuthRepository(
        result: AuthResult.success(
          userId: 'usuaria-prueba',
          email: 'Ana@ejemplo.com',
        ),
      );
      var authenticatedCalls = 0;
      var recoveryCalls = 0;
      await _pumpLogin(
        tester,
        repository: repository,
        onAuthenticated: () => authenticatedCalls++,
        onRecoveryRequested: () => recoveryCalls++,
      );

      await _enterValidCredentials(tester);
      await tester.ensureVisible(find.text('¿Olvidaste tu contraseña?'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('¿Olvidaste tu contraseña?'));
      await tester.pumpAndSettle();
      expect(recoveryCalls, 1);
      expect(repository.loginCalls, 0);
      expect(find.byType(TextField).at(0), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).at(0)).controller?.text,
        '  Ana@Ejemplo.com  ',
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).at(1)).controller?.text,
        'Password123',
      );

      await tester.ensureVisible(find.byType(StyleMateButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Iniciar sesión'));
      await tester.pumpAndSettle();

      expect(repository.loginCalls, 1);
      expect(repository.lastEmail, 'Ana@ejemplo.com');
      expect(repository.lastPassword, 'Password123');
      expect(authenticatedCalls, 1);
      expect(find.byType(AuthSuccessPanel), findsOneWidget);
      expect(find.text('Sesión iniciada'), findsOneWidget);
      expect(find.text('Correo o contraseña incorrectos.'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'TASK-098 carga no bloquea datos, evita doble envío y expone Cargando',
    (tester) async {
      final gate = Completer<AuthResult>();
      final repository = _FakeAuthRepository(gate: gate);
      await _pumpLogin(tester, repository: repository);
      await _enterValidCredentials(tester);

      await tester.ensureVisible(find.byType(StyleMateButton));
      await tester.pump();
      await tester.tap(find.text('Iniciar sesión'));
      await tester.pump();

      final button = tester.widget<StyleMateButton>(
        find.byType(StyleMateButton),
      );
      expect(repository.loginCalls, 1);
      expect(button.isLoading, isTrue);
      expect(button.enabled, isFalse);
      expect(button.label, 'Iniciar sesión');
      expect(find.bySemanticsLabel('Cargando'), findsWidgets);
      expect(
        tester.widget<TextField>(find.byType(TextField).at(0)).enabled,
        isFalse,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).at(1)).enabled,
        isFalse,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).at(1)).controller?.text,
        'Password123',
      );
      expect(repository.loginCalls, 1);

      await tester.tap(find.text('Iniciar sesión'), warnIfMissed: false);
      await tester.pump();
      expect(repository.loginCalls, 1);

      gate.complete(
        AuthResult.success(userId: 'usuaria-prueba', email: 'Ana@ejemplo.com'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AuthSuccessPanel), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'TASK-098 error neutro conserva datos y permite reintentar sin duplicar',
    (tester) async {
      final repository = _FakeAuthRepository(
        result: AuthResult.failure(errorMessage: 'invalid_credentials'),
      );
      await _pumpLogin(tester, repository: repository);
      await _enterValidCredentials(tester);

      await tester.ensureVisible(find.byType(StyleMateButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Iniciar sesión'));
      await tester.pumpAndSettle();

      expect(find.byType(AuthAlerta), findsOneWidget);
      expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
      expect(find.text('invalid_credentials'), findsNothing);
      expect(find.text('Reintentar'), findsNothing);
      expect(find.text('Iniciar sesión'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).at(0)).controller?.text,
        '  Ana@Ejemplo.com  ',
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).at(1)).controller?.text,
        'Password123',
      );

      await tester.ensureVisible(find.byType(StyleMateButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Iniciar sesión'));
      await tester.pumpAndSettle();
      expect(repository.loginCalls, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'TASK-098 320 dp con fuente 200 % hace scroll sin desbordamiento',
    (tester) async {
      final repository = _FakeAuthRepository();
      await _pumpLogin(
        tester,
        repository: repository,
        size: const Size(320, 800),
        textScale: 2.0,
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      // TASK-098 R07: la bienvenida redundante se eliminó del diseño aprobado.
      expect(find.text('Bienvenida a StyleMate'), findsNothing);
      expect(find.text('Tu estilo empieza aquí'), findsOneWidget);
      expect(
        find.text(
          'Organiza tu armario, crea outfits y recibe sugerencias con estilo.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Correo electrónico'), findsOneWidget);
      expect(find.textContaining('Contraseña'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byType(StyleMateButton),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Iniciar sesión'), findsOneWidget);
      expect(find.text('¿Olvidaste tu contraseña?'), findsOneWidget);
      expect(find.text('¿No tienes cuenta? Crear cuenta'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
