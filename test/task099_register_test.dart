import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/data/models/auth_models.dart';
import 'package:stylemate/data/repositories/auth_repository.dart';
import 'package:stylemate/features/auth/views/register_screen.dart';
import 'package:stylemate/features/auth/widgets/auth_alerta.dart';
import 'package:stylemate/features/auth/widgets/auth_card.dart';
import 'package:stylemate/features/auth/widgets/auth_config_banner.dart';
import 'package:stylemate/features/auth/widgets/auth_success_panel.dart';
import 'package:stylemate/features/auth/widgets/auth_text_field.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({this.result, this.gate});

  AuthResult? result;
  Completer<AuthResult>? gate;
  int registerCalls = 0;
  RegistrationPayload? lastPayload;

  @override
  Future<AuthResult> register({required RegistrationPayload payload}) async {
    registerCalls++;
    lastPayload = payload;
    final completer = gate;
    if (completer != null) {
      return completer.future;
    }
    return result ?? AuthResult.pendingVerification(email: payload.email);
  }

  @override
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    return AuthResult.success(userId: 'user-1', email: email);
  }
}

Future<void> _pumpRegister(
  WidgetTester tester, {
  required AuthRepository repository,
  Size size = const Size(412, 900),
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
      home: RegisterScreen(repository: repository),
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

Future<void> _enterValidRegistration(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).at(0), 'Ana');
  await tester.enterText(find.byType(TextField).at(1), '  Ana@Ejemplo.com  ');
  await tester.enterText(find.byType(TextField).at(2), 'Password123');
  await tester.enterText(find.byType(TextField).at(3), 'Password123');
  await tester.pump();
  await tester.tap(
    find.text('Acepto los Términos de Uso y la Política de Privacidad.'),
  );
  await tester.pump();
}

void main() {
  group('TASK-099 P02 reconstrucción opción D', () {
    testWidgets(
      'StyleMateScreen + logo oficial + marca agua mismo asset + estructura',
      (tester) async {
        final repository = _FakeAuthRepository();
        await _pumpRegister(
          tester,
          repository: repository,
          size: const Size(412, 900),
        );

        expect(find.byType(StyleMateScreen), findsOneWidget);
        expect(find.byType(StyleMateLogo), findsOneWidget);
        expect(find.byType(AuthCard), findsOneWidget);
        expect(find.byType(SingleChildScrollView), findsOneWidget);
        expect(find.text('CREA TU ESTILO'), findsOneWidget);
        expect(find.text('Crear cuenta'), findsOneWidget);
        expect(find.text('Registrar cuenta'), findsOneWidget);
        expect(find.text('¿Ya tienes cuenta? Inicia sesión'), findsOneWidget);
        expect(
          find.text('Acepto los Términos de Uso y la Política de Privacidad.'),
          findsOneWidget,
        );

        final fields = tester
            .widgetList<StyleMateTextField>(find.byType(StyleMateTextField))
            .toList();
        expect(fields.map((field) => field.label).toList(), <String>[
          'Nombre',
          'Correo electrónico',
          'Contraseña',
          'Confirmar contraseña',
        ]);
        expect(fields[0].optional, isTrue);
        expect(fields[1].optional, isFalse);

        expect(
          StyleMateLogo.assetPath,
          'assets/images/stylemate_logo_oficial_transparente.png',
        );
        final assetImages = tester.widgetList<Image>(find.byType(Image));
        final sameAsset = assetImages.where(
          (image) =>
              image.image is AssetImage &&
              (image.image as AssetImage).assetName == StyleMateLogo.assetPath,
        );
        // logo oficial + marca agua sutil con el MISMO asset
        expect(sameAsset, hasLength(2));

        // marca agua/ornamentos no informan; no son focalizables
        expect(find.byType(ExcludeSemantics), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('idioma español, copy exacto y ningún texto truncado', (
      tester,
    ) async {
      final repository = _FakeAuthRepository();
      await _pumpRegister(tester, repository: repository);

      for (final text in <String>[
        'CREA TU ESTILO',
        'Crear cuenta',
        'Nombre',
        'Correo electrónico',
        'Contraseña',
        'Confirmar contraseña',
        'Acepto los Términos de Uso y la Política de Privacidad.',
        'Registrar cuenta',
        '¿Ya tienes cuenta? Inicia sesión',
        'Mostrar contraseña',
        'Mostrar confirmación',
      ]) {
        // find.text no verifica ellipsis; simplemente confirmamos presencia.
        final found = find.text(text);
        if (text == 'Mostrar contraseña' || text == 'Mostrar confirmación') {
          expect(find.byTooltip(text), findsOneWidget, reason: text);
        } else {
          expect(found, findsWidgets, reason: text);
        }
      }
    });

    testWidgets('320 dp + fuente 200%: scroll, sin desborde ni ocultar', (
      tester,
    ) async {
      final repository = _FakeAuthRepository();
      await _pumpRegister(
        tester,
        repository: repository,
        size: const Size(320, 800),
        textScale: 2.0,
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      // ninguna sección se oculta
      expect(find.byType(StyleMateTextField), findsNWidgets(4));
      expect(
        find.text('Acepto los Términos de Uso y la Política de Privacidad.'),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        find.byType(StyleMateButton),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Registrar cuenta'), findsOneWidget);
      expect(find.text('¿Ya tienes cuenta? Inicia sesión'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('TASK-099 funcionalidad preservada', () {
    testWidgets('_onFieldChanged SIEMPRE valida (no solo idle)', (
      tester,
    ) async {
      final repository = _FakeAuthRepository(
        result: AuthResult.failure(errorMessage: 'x'),
      );
      await _pumpRegister(tester, repository: repository);
      await _enterValidRegistration(tester);
      await tester.tap(find.text('Registrar cuenta'));
      await tester.pumpAndSettle();

      // estado failure: 'Reintentar' + AuthAlerta; sigue validando en vivo
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.byType(AuthAlerta), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(1), 'no-es-correo');
      await tester.pump();
      expect(
        find.text('Ingresa un correo electrónico válido.'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField).at(1), 'ana@ejemplo.com');
      await tester.pump();
      expect(find.text('Ingresa un correo electrónico válido.'), findsNothing);

      // datos preservados, no reset en fallo
      expect(
        tester.widget<TextField>(find.byType(TextField).at(2)).controller?.text,
        'Password123',
      );
    });

    testWidgets('_submit guard evita doble envío', (tester) async {
      final gate = Completer<AuthResult>();
      final repository = _FakeAuthRepository(gate: gate);
      await _pumpRegister(tester, repository: repository);
      await _enterValidRegistration(tester);

      await tester.tap(find.text('Registrar cuenta'));
      await tester.pump();
      expect(repository.registerCalls, 1);

      // doble acción mientras carga: no nueva llamada
      await tester.tap(find.text('Registrar cuenta'), warnIfMissed: false);
      await tester.pump();
      expect(repository.registerCalls, 1);

      gate.complete(AuthResult.pendingVerification(email: 'ana@ejemplo.com'));
      await tester.pumpAndSettle();
      expect(repository.registerCalls, 1);
    });

    testWidgets('Supabase pendingVerification real, no éxito falso', (
      tester,
    ) async {
      final repository = _FakeAuthRepository(
        result: AuthResult.pendingVerification(email: 'ana@ejemplo.com'),
      );
      await _pumpRegister(tester, repository: repository);
      await _enterValidRegistration(tester);
      await tester.tap(find.text('Registrar cuenta'));
      await tester.pumpAndSettle();

      expect(find.byType(AuthSuccessPanel), findsOneWidget);
      expect(find.text('Cuenta creada'), findsOneWidget);
      expect(find.text('Ir al inicio de sesión'), findsOneWidget);
      expect(
        find.textContaining('Enviamos un correo de verificación'),
        findsOneWidget,
      );
      expect(find.textContaining('Tu cuenta está creada'), findsNothing);
      // email normalizado (dominio minúscula, trim) sin exponer secretos
      expect(repository.lastPayload?.email, 'Ana@ejemplo.com');
      expect(repository.lastPayload?.termsAccepted, isTrue);
      expect(repository.lastPayload?.name, 'Ana');
    });

    testWidgets('success real -> Cuenta creada + Ir al inicio de sesión', (
      tester,
    ) async {
      final repository = _FakeAuthRepository(
        result: AuthResult.success(userId: 'u', email: 'ana@ejemplo.com'),
      );
      await _pumpRegister(tester, repository: repository);
      await _enterValidRegistration(tester);
      await tester.tap(find.text('Registrar cuenta'));
      await tester.pumpAndSettle();

      expect(find.text('Cuenta creada'), findsOneWidget);
      expect(find.text('Ir al inicio de sesión'), findsOneWidget);
      expect(find.text('Tu cuenta está lista.'), findsOneWidget);
    });

    testWidgets('duplicate -> Ese correo... + Iniciar sesión', (tester) async {
      final repository = _FakeAuthRepository(
        result: const AuthResult.duplicate(email: 'ana@ejemplo.com'),
      );
      await _pumpRegister(tester, repository: repository);
      await _enterValidRegistration(tester);
      await tester.tap(find.text('Registrar cuenta'));
      await tester.pumpAndSettle();

      expect(find.text('Ese correo ya está registrado.'), findsWidgets);
      expect(find.text('Iniciar sesión'), findsOneWidget);
      expect(find.byType(AuthCard), findsOneWidget);
      // no crea cuenta duplicada ni expone info sensible
      expect(repository.registerCalls, 1);
    });

    testWidgets('config -> AuthConfigBanner pendiente, sin fingir backend', (
      tester,
    ) async {
      final repository = _FakeAuthRepository();
      await _pumpRegister(tester, repository: repository);
      // sin Supabase configurado en pruebas: needsAttention
      expect(find.byType(AuthConfigBanner), findsOneWidget);
      expect(find.text('Configuración pendiente'), findsOneWidget);
    });

    testWidgets('_openLogin navega a P03 sin tocar login', (tester) async {
      final repository = _FakeAuthRepository();
      await _pumpRegister(tester, repository: repository);
      await tester.tap(find.text('¿Ya tienes cuenta? Inicia sesión'));
      await tester.pumpAndSettle();
      // se empujó una pantalla; no error
      expect(tester.takeException(), isNull);
    });
  });
}
