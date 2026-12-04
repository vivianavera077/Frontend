import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/session/data/session_repository.dart';
import 'package:stylemate/features/session/models/session_status.dart';
import 'package:stylemate/features/session/view_models/auth_gate_view_model.dart';
import 'package:stylemate/features/session/views/auth_gate.dart';
import 'package:stylemate/features/session/views/private_root.dart';

class _FakeSessionRepository implements SessionRepository {
  _FakeSessionRepository({this.initialStatus = SessionStatus.unauthenticated});

  @override
  SessionStatus initialStatus;

  @override
  ProfileData? currentProfile;

  final StreamController<SessionStatus> _controller =
      StreamController<SessionStatus>.broadcast(sync: true);

  @override
  Stream<SessionStatus> get statusChanges => _controller.stream;

  int signOutCalls = 0;

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _controller.add(SessionStatus.unauthenticated);
  }

  void close() => _controller.close();
}

class _StubScreen extends StatelessWidget {
  const _StubScreen(this.label);

  final String label;

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: Center(child: Text(label)));
}

Widget buildGate(AuthGateViewModel viewModel, GlobalKey<NavigatorState> key) {
  return AuthGate(
    viewModel: viewModel,
    navigatorKey: key,
    child: MaterialApp(
      navigatorKey: key,
      home: const _StubScreen('SPLASH'),
      routes: <String, WidgetBuilder>{
        SessionRoutes.splash: (_) => const _StubScreen('SPLASH'),
        SessionRoutes.login: (_) => const _StubScreen('LOGIN'),
        SessionRoutes.recovery: (_) => const _StubScreen('RECOVERY'),
        SessionRoutes.privateRoot: (_) =>
            const PrivateRoot(child: _StubScreen('PRIVATE')),
      },
    ),
  );
}

void main() {
  group('AuthGate — navegación protegida (RF-104/105)', () {
    testWidgets('la sesión persistida abre directo el área privada', (
      tester,
    ) async {
      final repo = _FakeSessionRepository(
        initialStatus: SessionStatus.authenticated,
      );
      final viewModel = AuthGateViewModel(repository: repo);
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(buildGate(viewModel, key));
      await tester.pumpAndSettle();

      expect(find.text('PRIVATE'), findsOneWidget);
      expect(find.byType(PrivateRoot), findsOneWidget);
      expect(find.text('LOGIN'), findsNothing);
      expect(find.text('SPLASH'), findsNothing);

      viewModel.dispose();
      repo.close();
    });

    testWidgets('sin sesión abre el inicio de sesión', (tester) async {
      final repo = _FakeSessionRepository();
      final viewModel = AuthGateViewModel(repository: repo);
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(buildGate(viewModel, key));
      await tester.pumpAndSettle();

      expect(find.text('LOGIN'), findsOneWidget);
      expect(find.text('PRIVATE'), findsNothing);
      expect(find.byType(PrivateRoot), findsNothing);

      viewModel.dispose();
      repo.close();
    });

    testWidgets('el login confirmado abre el shell privado', (tester) async {
      final repo = _FakeSessionRepository();
      final viewModel = AuthGateViewModel(repository: repo);
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(buildGate(viewModel, key));
      await tester.pumpAndSettle();
      expect(find.text('LOGIN'), findsOneWidget);

      viewModel.notifyAuthenticated();
      await tester.pumpAndSettle();

      expect(find.text('PRIVATE'), findsOneWidget);
      expect(find.text('LOGIN'), findsNothing);

      viewModel.dispose();
      repo.close();
    });

    testWidgets('la recuperación abre solo P10, nunca el área privada', (
      tester,
    ) async {
      final repo = _FakeSessionRepository(
        initialStatus: SessionStatus.recovery,
      );
      final viewModel = AuthGateViewModel(repository: repo);
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(buildGate(viewModel, key));
      await tester.pumpAndSettle();

      expect(find.text('RECOVERY'), findsOneWidget);
      expect(find.byType(PrivateRoot), findsNothing);
      expect(find.text('PRIVATE'), findsNothing);
      expect(find.text('LOGIN'), findsNothing);

      viewModel.notifyRecoveryCompleted();
      await tester.pumpAndSettle();

      expect(find.text('LOGIN'), findsOneWidget);
      expect(find.text('RECOVERY'), findsNothing);
      expect(repo.signOutCalls, 0);

      viewModel.dispose();
      repo.close();
    });

    testWidgets('cerrar sesión limpia la pila y Atrás no reabre privado', (
      tester,
    ) async {
      final repo = _FakeSessionRepository(
        initialStatus: SessionStatus.authenticated,
      );
      final viewModel = AuthGateViewModel(repository: repo);
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(buildGate(viewModel, key));
      await tester.pumpAndSettle();
      expect(find.text('PRIVATE'), findsOneWidget);

      await viewModel.signOut();
      await tester.pumpAndSettle();

      expect(find.text('LOGIN'), findsOneWidget);
      expect(find.text('PRIVATE'), findsNothing);

      // La ruta privada ya no está en la pila: intentar volver la mantiene fuera.
      key.currentState!.maybePop();
      await tester.pumpAndSettle();
      expect(find.text('LOGIN'), findsOneWidget);
      expect(find.text('PRIVATE'), findsNothing);
      expect(repo.signOutCalls, 1);

      viewModel.dispose();
      repo.close();
    });
  });
}
