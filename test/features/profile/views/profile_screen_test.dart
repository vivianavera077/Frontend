import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/services/profile_service.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/profile/views/profile_screen.dart';
import 'package:stylemate/features/session/data/session_repository.dart';
import 'package:stylemate/features/session/models/session_status.dart';

class _FakeSessionRepository implements SessionRepository {
  _FakeSessionRepository({this.currentProfile});

  @override
  SessionStatus initialStatus = SessionStatus.authenticated;

  @override
  ProfileData? currentProfile;

  final StreamController<SessionStatus> _controller =
      StreamController<SessionStatus>.broadcast(sync: true);

  @override
  Stream<SessionStatus> get statusChanges => _controller.stream;

  @override
  Future<void> signOut() async =>
      _controller.add(SessionStatus.unauthenticated);

  void close() => _controller.close();
}

class _FakeProfileService implements ProfileService {
  _FakeProfileService(this.profile);

  final ProfileData? profile;

  @override
  Future<ProfileRow> fetchOwn(String userId) async => ProfileRow(
    nombre: profile?.nombre,
    estilos: profile?.estilos ?? const <String>[],
    colores: profile?.colores ?? const <String>[],
    tono: profile?.tono,
  );

  @override
  Future<void> updatePreferences(
    String userId, {
    required String? nombre,
    required List<String> estilos,
    required List<String> colores,
    required String? tono,
    int? repeticionUmbralDias,
  }) async {}

  @override
  Future<int> fetchRepeticionUmbral(String userId) async => 7;
  @override
  Future<int?> fetchRepeticionUmbralPersistido(String userId) async =>
      await fetchRepeticionUmbral(userId);

  @override
  Future<bool> updateRepeticionUmbral(String userId, int dias) async => false;
}

class _CallCounter {
  int signOutCalls = 0;
  int verGuardadosCalls = 0;
}

/// Servicio que nunca responde: verifica que la pantalla no gire para siempre.
class _ServicioColgado implements ProfileService {
  @override
  Future<ProfileRow> fetchOwn(String userId) => Completer<ProfileRow>().future;

  @override
  Future<void> updatePreferences(
    String userId, {
    required String? nombre,
    required List<String> estilos,
    required List<String> colores,
    required String? tono,
    int? repeticionUmbralDias,
  }) async {}

  @override
  Future<int> fetchRepeticionUmbral(String userId) async => 7;

  @override
  Future<int?> fetchRepeticionUmbralPersistido(String userId) async => 7;

  @override
  Future<bool> updateRepeticionUmbral(String userId, int dias) async => false;
}

Future<_CallCounter> _pumpProfile(
  WidgetTester tester, {
  required ProfileData? profile,
  VoidCallback? onVerGuardados,
}) async {
  final repo = _FakeSessionRepository(currentProfile: profile);
  final viewModel = ProfileViewModel(
    sessionRepository: repo,
    profileService: _FakeProfileService(profile),
  );
  final counter = _CallCounter();

  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    repo.close();
    viewModel.dispose();
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: ProfileScreen(
        viewModel: viewModel,
        onSignOutRequested: () async {
          counter.signOutCalls++;
        },
        onVerGuardados: onVerGuardados ?? () => counter.verGuardadosCalls++,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return counter;
}

void main() {
  group('P04 — perfil propio (RF-106)', () {
    testWidgets('muestra nombre, correo y preferencias vacías honestas', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );

      expect(find.byType(StyleMateLogo), findsOneWidget);
      expect(find.text('Mi perfil'), findsOneWidget);
      expect(find.text('Ana'), findsOneWidget);
      expect(find.text('ana@ejemplo.com'), findsOneWidget);
      // Las preferencias viven en su pestaña; el acceso a editar es el lápiz.
      expect(find.text(ProfileData.emptyPreferencesMessage), findsNothing);
      await tester.tap(find.byKey(const ValueKey('perfil-segmento-1')));
      await tester.pumpAndSettle();
      expect(find.text(ProfileData.emptyPreferencesMessage), findsOneWidget);
      expect(
        find.byKey(const ValueKey('perfil-ajustes-icono')),
        findsOneWidget,
      );
    });

    testWidgets('metadata vacía muestra «Sin nombre» sin inventar datos', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-2',
          metadata: <String, dynamic>{'nombre': '   '},
        ),
      );

      expect(find.text(ProfileData.fallbackName), findsOneWidget);
      expect(find.text('Sin correo'), findsOneWidget);
    });

    testWidgets('el engranaje abre Ajustes con Editar perfil', (tester) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );

      await tester.tap(find.byKey(const ValueKey('perfil-ajustes-icono')));
      await tester.pumpAndSettle();

      expect(find.text('Ajustes'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('ajustes-editar-perfil')),
        findsOneWidget,
      );
      expect(find.text('Editar perfil'), findsOneWidget);
    });

    testWidgets('sin sesión muestra error con reintento', (tester) async {
      await _pumpProfile(tester, profile: null);

      expect(
        find.textContaining('No pudimos cargar tu perfil'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(StyleMateButton, 'Reintentar'),
        findsOneWidget,
      );
    });
  });

  group('Perfil con pestañas Outfits y Preferencias', () {
    testWidgets('las dos pestañas alternan su contenido', (tester) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );

      expect(find.byKey(const ValueKey('perfil-segmento-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('perfil-segmento-1')), findsOneWidget);
      // Por defecto se abre Outfits; sin servicio lo informa con honestidad.
      expect(
        find.text('Los outfits guardados no están disponibles en esta sesión.'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('perfil-segmento-1')));
      await tester.pumpAndSettle();
      expect(find.text('Aviso de repetición'), findsOneWidget);
    });

    testWidgets('la pestaña Outfits vuelve al pulsar de nuevo', (tester) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
        onVerGuardados: () {},
      );

      await tester.tap(find.byKey(const ValueKey('perfil-segmento-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('perfil-segmento-0')));
      await tester.pumpAndSettle();
      expect(
        find.text('Los outfits guardados no están disponibles en esta sesión.'),
        findsOneWidget,
      );
    });

    testWidgets('el encabezado no se desplaza al cambiar a Preferencias', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );

      final double encabezadoEnOutfits = tester
          .getTopLeft(find.text('Mi perfil'))
          .dy;
      await tester.tap(find.byKey(const ValueKey('perfil-segmento-1')));
      await tester.pumpAndSettle();
      final double encabezadoEnPreferencias = tester
          .getTopLeft(find.text('Mi perfil'))
          .dy;

      // TASK-139: mismo padding superior en ambos segmentos; el contenido no
      // se recentra según la altura de la pestaña.
      expect(encabezadoEnPreferencias, encabezadoEnOutfits);
    });

    testWidgets('un ViewModel nuevo se vuelve a cargar, no queda en loading', (
      tester,
    ) async {
      // main.dart crea el ProfileViewModel dentro del constructor de ruta: al
      // reconstruirse la página llega una instancia nueva sin `load()`.
      final repo = _FakeSessionRepository(
        currentProfile: ProfileData.fromSession(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );
      final primero = ProfileViewModel(
        sessionRepository: repo,
        profileService: _FakeProfileService(repo.currentProfile),
      );
      final segundo = ProfileViewModel(
        sessionRepository: repo,
        profileService: _FakeProfileService(repo.currentProfile),
      );
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        repo.close();
        primero.dispose();
        segundo.dispose();
      });

      Widget pantalla(ProfileViewModel vm) => MaterialApp(
        theme: StyleMateTheme.light(),
        home: ProfileScreen(
          viewModel: vm,
          onSignOutRequested: () async {},
          onVerGuardados: () {},
        ),
      );

      await tester.pumpWidget(pantalla(primero));
      await tester.pumpAndSettle();
      expect(primero.status, ProfileLoadStatus.ready);

      await tester.pumpWidget(pantalla(segundo));
      await tester.pumpAndSettle();

      expect(segundo.status, ProfileLoadStatus.ready);
      expect(find.text('Ana'), findsOneWidget);
    });
  });

  testWidgets(
    'una consulta que nunca responde termina en error, no en círculo',
    (tester) async {
      final repo = _FakeSessionRepository(
        currentProfile: ProfileData.fromSession(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );
      final vm = ProfileViewModel(
        sessionRepository: repo,
        profileService: _ServicioColgado(),
      );
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        repo.close();
        vm.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: ProfileScreen(
            viewModel: vm,
            onSignOutRequested: () async {},
            onVerGuardados: () {},
          ),
        ),
      );
      // Primera pintura: se ve tu identidad aunque el servidor no responda.
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Ana'), findsOneWidget);

      // Dos intentos de 8 s + espera: al final hay error con reintento.
      await tester.pump(const Duration(seconds: 20));
      await tester.pump(const Duration(seconds: 10));
      expect(find.text('No pudimos actualizar tu perfil.'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    },
  );

  group('RF-105 — cierre de sesión confirmado', () {
    testWidgets('confirmar llama a signOut una sola vez', (tester) async {
      final counter = await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );

      // Cerrar sesión vive ahora en Ajustes (engranaje).
      await tester.tap(find.byKey(const ValueKey('perfil-ajustes-icono')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ajustes-cerrar-sesion')));
      await tester.pumpAndSettle();

      expect(find.text('¿Cerrar sesión?'), findsOneWidget);
      expect(find.text('Sí, cerrar sesión'), findsOneWidget);
      expect(counter.signOutCalls, 0);

      await tester.tap(find.text('Sí, cerrar sesión'));
      // El gate retira la ruta de inmediato; aquí no hay gate, así que el
      // indicador de carga sigue animando: se bombea un frame, no se espera
      // a que la animación termine.
      await tester.pump();
      await tester.pump();

      expect(counter.signOutCalls, 1);
    });

    testWidgets('cancelar no cierra la sesión', (tester) async {
      final counter = await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          email: 'ana@ejemplo.com',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );

      // Cerrar sesión vive ahora en Ajustes (engranaje).
      await tester.tap(find.byKey(const ValueKey('perfil-ajustes-icono')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ajustes-cerrar-sesion')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(counter.signOutCalls, 0);
    });
  });
}
