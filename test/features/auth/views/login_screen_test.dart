import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/models/auth_models.dart';
import 'package:stylemate/data/repositories/auth_repository.dart';
import 'package:stylemate/features/auth/views/login_screen.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_text_field.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';
import 'package:stylemate/features/session/views/auth_gate.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.loginResult});

  AuthResult? loginResult;
  int loginCalls = 0;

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
    return loginResult ??
        AuthResult.failure(errorMessage: 'invalid_credentials');
  }
}

Future<FakeAuthRepository> pumpLogin(
  WidgetTester tester, {
  AuthResult? loginResult,
}) async {
  final repository = FakeAuthRepository(loginResult: loginResult);
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: LoginScreen(repository: repository),
    ),
  );
  await tester.pumpAndSettle();
  return repository;
}

void main() {
  group('P03 — pantalla de inicio de sesión', () {
    testWidgets('muestra el logotipo oficial y no un placeholder', (
      tester,
    ) async {
      await pumpLogin(tester);

      expect(find.byType(StyleMateLogo), findsOneWidget);
      final image = tester.widget<Image>(
        find.descendant(
          of: find.byType(StyleMateLogo),
          matching: find.byType(Image),
        ),
      );
      expect(
        (image.image as AssetImage).assetName,
        'assets/images/stylemate_logo_oficial_transparente.png',
      );
      // Ninguna letra «S» suelta como logotipo.
      expect(find.text('S'), findsNothing);
    });

    testWidgets('cabecera, campos obligatorios y enlace al registro', (
      tester,
    ) async {
      await pumpLogin(tester);

      // TASK-098 R07: la bienvenida redundante se eliminó del diseño
      // aprobado; «Tu estilo empieza aquí» es la única introducción.
      expect(find.text('Bienvenida a StyleMate'), findsNothing);
      expect(find.text('Tu estilo empieza aquí'), findsOneWidget);
      expect(find.text('Iniciar sesión'), findsOneWidget);
      expect(
        find.text(
          'Organiza tu armario, crea outfits y recibe sugerencias con estilo.',
        ),
        findsOneWidget,
      );

      final fields = tester
          .widgetList<StyleMateTextField>(find.byType(StyleMateTextField))
          .toList();
      expect(fields, hasLength(2));
      expect(fields[0].label, 'Correo electrónico');
      expect(fields[0].hintText, 'Ingresa tu correo');
      expect(fields[0].optional, isFalse);
      expect(fields[1].label, 'Contraseña');
      expect(fields[1].hintText, 'Ingresa tu contraseña');

      expect(find.text('¿No tienes cuenta? Crear cuenta'), findsOneWidget);
      final button = tester.widget<StyleMateButton>(
        find.byType(StyleMateButton),
      );
      expect(button.label, 'Iniciar sesión');
      expect(button.enabled, isFalse);
    });

    testWidgets('el enlace de recuperación existe y navega a P09 sin iniciar '
        'sesión', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      var authenticatedCalled = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: LoginScreen(
            repository: FakeAuthRepository(),
            onAuthenticated: () => authenticatedCalled = true,
          ),
          routes: <String, WidgetBuilder>{
            SessionRoutes.recoveryRequest: (_) => const KeyedSubtree(
              key: Key('recovery-request'),
              child: SizedBox.shrink(),
            ),
          },
        ),
      );
      await tester.pumpAndSettle();

      final recoveryLink = find.text('¿Olvidaste tu contraseña?');
      expect(recoveryLink, findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'Olvidaste tu contraseña.*recuperación')),
        findsOneWidget,
      );

      await tester.tap(recoveryLink);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('recovery-request')), findsOneWidget);
      expect(authenticatedCalled, isFalse);
    });

    testWidgets('la contraseña se puede mostrar y ocultar', (tester) async {
      await pumpLogin(tester);

      expect(find.byTooltip('Mostrar contraseña'), findsOneWidget);
      await tester.tap(find.byTooltip('Mostrar contraseña'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Ocultar contraseña'), findsOneWidget);

      final field = tester
          .widgetList<StyleMateTextField>(find.byType(StyleMateTextField))
          .elementAt(1);
      expect(field.obscureText, isFalse);
    });

    testWidgets('sin SDK inicializado avisa de la configuración pendiente', (
      tester,
    ) async {
      await pumpLogin(tester);

      // TASK-031: la configuración pública ya viene compilada en el APK; en
      // esta prueba de widget el aviso aparece porque el SDK no se inicializa,
      // no porque falten las variables. Nunca se muestra la clave.
      expect(find.text('Configuración pendiente'), findsOneWidget);
      expect(find.textContaining('no se pudo inicializar'), findsOneWidget);
      expect(find.textContaining('sb_publishable_'), findsNothing);
    });

    testWidgets('la validación se muestra junto al campo', (tester) async {
      final repository = await pumpLogin(tester);

      await tester.enterText(find.byType(TextField).at(0), 'ana@correo');
      await tester.enterText(find.byType(TextField).at(1), 'abc');
      await tester.pumpAndSettle();

      expect(
        find.text('Ingresa un correo electrónico válido.'),
        findsOneWidget,
      );
      expect(
        find.text('La contraseña debe tener al menos 8 caracteres.'),
        findsOneWidget,
      );
      expect(repository.loginCalls, 0);
    });

    testWidgets('ante credenciales inválidas conserva los campos', (
      tester,
    ) async {
      await pumpLogin(
        tester,
        loginResult: AuthResult.failure(errorMessage: 'invalid_credentials'),
      );

      await tester.enterText(find.byType(TextField).at(0), 'ana@ejemplo.com');
      await tester.enterText(find.byType(TextField).at(1), 'Password123');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Iniciar sesión'));
      await tester.pumpAndSettle();

      expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
      // Las entradas se conservan: los dos campos siguen visibles.
      expect(find.byType(StyleMateTextField), findsNWidgets(2));
      expect(find.text('Iniciar sesión'), findsOneWidget);
      expect(find.text('Reintentar'), findsNothing);
    });

    testWidgets('con credenciales válidas muestra la sesión iniciada', (
      tester,
    ) async {
      final repository = await pumpLogin(
        tester,
        loginResult: AuthResult.success(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
        ),
      );

      await tester.enterText(find.byType(TextField).at(0), 'ana@ejemplo.com');
      await tester.enterText(find.byType(TextField).at(1), 'Password123');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Iniciar sesión'));
      await tester.pumpAndSettle();

      expect(repository.loginCalls, 1);
      expect(find.text('Sesión iniciada'), findsOneWidget);
    });
  });
}
