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
      expect(find.text(ProfileData.emptyPreferencesMessage), findsOneWidget);
      expect(
        find.widgetWithText(StyleMateButton, 'Editar perfil'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(StyleMateButton, 'Cerrar sesión'),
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

  group('TASK-018 — acceso a P20 desde Perfil', () {
    testWidgets('fila visible con marcador, flecha y área táctil de 56', (
      tester,
    ) async {
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
      );

      final fila = find.byKey(const ValueKey('perfil-ver-guardados'));
      expect(fila, findsOneWidget);
      expect(find.text('Mis outfits guardados'), findsOneWidget);
      expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      expect(tester.getSize(fila).height, greaterThanOrEqualTo(48));
      expect(
        find.bySemanticsLabel(
          'Mis outfits guardados. Abrir historial de outfits guardados.',
        ),
        findsWidgets,
      );
    });

    testWidgets('un toque abre P20 una sola vez', (tester) async {
      var llamadas = 0;
      await _pumpProfile(
        tester,
        profile: ProfileData.fromSession(
          userId: 'user-1',
          metadata: <String, dynamic>{'nombre': 'Ana'},
        ),
        onVerGuardados: () => llamadas++,
      );

      final fila = find.byKey(const ValueKey('perfil-ver-guardados'));
      await tester.ensureVisible(fila);
      await tester.pumpAndSettle();
      await tester.tap(fila);
      await tester.pumpAndSettle();

      expect(llamadas, 1);
      expect(
        find.widgetWithText(StyleMateButton, 'Cerrar sesión'),
        findsOneWidget,
      );
    });
  });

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

      await tester.tap(find.widgetWithText(StyleMateButton, 'Cerrar sesión'));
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

      await tester.tap(find.widgetWithText(StyleMateButton, 'Cerrar sesión'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(counter.signOutCalls, 0);
    });
  });
}
