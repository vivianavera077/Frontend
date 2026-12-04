import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/session/data/session_repository.dart';
import 'package:stylemate/features/session/models/session_status.dart';
import 'package:stylemate/features/session/view_models/auth_gate_view_model.dart';

/// Repositorio falso: no inicializa Supabase ni abre la red.
class FakeSessionRepository implements SessionRepository {
  FakeSessionRepository({
    this.initialStatus = SessionStatus.unauthenticated,
    this.currentProfile,
  });

  @override
  SessionStatus initialStatus;

  @override
  ProfileData? currentProfile;

  final StreamController<SessionStatus> _controller =
      StreamController<SessionStatus>.broadcast(sync: true);

  @override
  Stream<SessionStatus> get statusChanges => _controller.stream;

  int signOutCalls = 0;

  void emit(SessionStatus status) => _controller.add(status);

  @override
  Future<void> signOut() async {
    signOutCalls++;
    emit(SessionStatus.unauthenticated);
  }

  void close() => _controller.close();
}

void main() {
  group('mapSessionStatus (RF-104)', () {
    test('sin sesión o cierre explícito lleva al inicio de sesión', () {
      expect(
        mapSessionStatus(SessionEvent.signedIn, hasSession: false),
        SessionStatus.unauthenticated,
      );
      expect(
        mapSessionStatus(SessionEvent.signedOut, hasSession: true),
        SessionStatus.unauthenticated,
      );
    });

    test('con sesión válida se mantiene el área protegida', () {
      expect(
        mapSessionStatus(SessionEvent.initialSession, hasSession: true),
        SessionStatus.authenticated,
      );
      expect(
        mapSessionStatus(SessionEvent.tokenRefreshed, hasSession: true),
        SessionStatus.authenticated,
      );
    });

    test('passwordRecovery nunca se mapea como autenticado', () {
      expect(
        mapSessionStatus(SessionEvent.passwordRecovery, hasSession: true),
        SessionStatus.recovery,
      );
    });
  });

  group('AuthGateViewModel (RF-104/105)', () {
    test('parte en unknown y consulta la sesión persistida al iniciar', () {
      final repo = FakeSessionRepository(
        initialStatus: SessionStatus.authenticated,
      );
      final viewModel = AuthGateViewModel(repository: repo);

      expect(viewModel.status, SessionStatus.unknown);
      viewModel.start();
      expect(viewModel.status, SessionStatus.authenticated);

      viewModel.dispose();
      repo.close();
    });

    test('sigue los cambios de sesión sin renovar tokens', () {
      final repo = FakeSessionRepository();
      final viewModel = AuthGateViewModel(repository: repo);
      viewModel.start();
      expect(viewModel.status, SessionStatus.unauthenticated);

      repo.emit(SessionStatus.authenticated);
      expect(viewModel.status, SessionStatus.authenticated);

      repo.emit(SessionStatus.unauthenticated);
      expect(viewModel.status, SessionStatus.unauthenticated);

      viewModel.dispose();
      repo.close();
    });

    test('notifyAuthenticated confirma el destino privado tras el login', () {
      final repo = FakeSessionRepository();
      final viewModel = AuthGateViewModel(repository: repo);
      viewModel.start();

      viewModel.notifyAuthenticated();
      expect(viewModel.status, SessionStatus.authenticated);

      viewModel.dispose();
      repo.close();
    });

    test('el evento recovery se propaga sin abrir el área privada', () {
      final repo = FakeSessionRepository();
      final viewModel = AuthGateViewModel(repository: repo);
      viewModel.start();

      repo.emit(SessionStatus.recovery);
      expect(viewModel.status, SessionStatus.recovery);

      // Al terminar la recuperación se vuelve a login sin otra llamada de cierre.
      viewModel.notifyRecoveryCompleted();
      expect(viewModel.status, SessionStatus.unauthenticated);
      expect(repo.signOutCalls, 0);

      viewModel.dispose();
      repo.close();
    });

    test(
      'signOut delega al repositorio y fuerza el destino de login',
      () async {
        final repo = FakeSessionRepository(
          initialStatus: SessionStatus.authenticated,
        );
        final viewModel = AuthGateViewModel(repository: repo);
        viewModel.start();

        await viewModel.signOut();

        expect(repo.signOutCalls, 1);
        expect(viewModel.status, SessionStatus.unauthenticated);

        viewModel.dispose();
        repo.close();
      },
    );
  });
}
