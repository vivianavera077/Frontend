import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/session/models/session_status.dart';

/// Regla de mapeo del destino de navegación (RF-104, TASK-004; RF-112, TASK-006).
///
/// Se prueba sin Supabase ni red: la ausencia de sesión y el cierre explícito
/// siempre llevan a login; los eventos normales con sesión mantienen el área
/// protegida. `passwordRecovery` con sesión temporal lleva solo a P10.
void main() {
  group('mapSessionStatus (RF-104)', () {
    test('sin sesión lleva a login aunque el evento indique ingreso', () {
      for (final event in SessionEvent.values) {
        expect(
          mapSessionStatus(event, hasSession: false),
          SessionStatus.unauthenticated,
          reason: 'evento $event sin sesión no debe abrir el área privada',
        );
      }
    });

    test('cierre explícito lleva a login aunque quede sesión en el SDK', () {
      expect(
        mapSessionStatus(SessionEvent.signedOut, hasSession: true),
        SessionStatus.unauthenticated,
      );
    });

    test('eventos normales con sesión válida mantienen el área protegida', () {
      for (final event in SessionEvent.values) {
        if (event == SessionEvent.signedOut ||
            event == SessionEvent.passwordRecovery) {
          continue;
        }
        expect(
          mapSessionStatus(event, hasSession: true),
          SessionStatus.authenticated,
          reason: 'evento $event con sesión válida debe ser autenticado',
        );
      }
    });

    test('passwordRecovery con sesión temporal abre solo la recuperación', () {
      expect(
        mapSessionStatus(SessionEvent.passwordRecovery, hasSession: true),
        SessionStatus.recovery,
      );
      expect(
        mapSessionStatus(SessionEvent.passwordRecovery, hasSession: true),
        isNot(SessionStatus.authenticated),
      );
    });

    test('tokenRefreshed no degrada una sesión real', () {
      expect(
        mapSessionStatus(SessionEvent.tokenRefreshed, hasSession: true),
        SessionStatus.authenticated,
      );
    });
  });
}
