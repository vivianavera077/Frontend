import 'dart:async';

import 'package:stylemate/data/services/supabase_auth_gateway.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/session/models/session_status.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Única fuente de verdad del estado de sesión para la navegación protegida.
///
/// No renueva tokens por su cuenta: el SDK de Supabase Auth conserva y renueva
/// la sesión. Este repositorio solo lee `currentSession`, traduce
/// `onAuthStateChange` a estados de navegación y delega el cierre al gateway.
abstract class SessionRepository {
  /// Sesión ya persistida por el SDK al arrancar.
  SessionStatus get initialStatus;

  /// Cambios de sesión emitidos por el SDK, mapeados a destinos seguros.
  Stream<SessionStatus> get statusChanges;

  /// Perfil de la usuaria autenticada, o `null` si no hay sesión.
  ProfileData? get currentProfile;

  Future<void> signOut();
}

/// Implementación sobre el puerto [SupabaseAuthGateway], inyectable en pruebas.
class GatewaySessionRepository implements SessionRepository {
  GatewaySessionRepository({SupabaseAuthGateway? gateway})
    : _gateway = gateway ?? SupabaseSdkAuthGateway();

  final SupabaseAuthGateway _gateway;

  Session? get _session => _gateway.currentSession;

  @override
  SessionStatus get initialStatus => _session != null
      ? SessionStatus.authenticated
      : SessionStatus.unauthenticated;

  @override
  Stream<SessionStatus> get statusChanges =>
      _gateway.onAuthStateChange.map(mapAuthState);

  @override
  ProfileData? get currentProfile {
    final session = _session;
    if (session == null) {
      return null;
    }
    final user = session.user;
    return ProfileData.fromSession(
      userId: user.id,
      email: user.email,
      metadata: user.userMetadata,
    );
  }

  @override
  Future<void> signOut() => _gateway.signOut();

  /// Traducción de un evento real del SDK a un evento normalizado.
  SessionStatus mapAuthState(AuthState state) {
    return mapSessionStatus(
      _mapEvent(state.event),
      hasSession: state.session != null,
    );
  }

  SessionEvent _mapEvent(AuthChangeEvent event) {
    switch (event) {
      case AuthChangeEvent.initialSession:
        return SessionEvent.initialSession;
      case AuthChangeEvent.signedIn:
        return SessionEvent.signedIn;
      case AuthChangeEvent.signedOut:
        return SessionEvent.signedOut;
      case AuthChangeEvent.tokenRefreshed:
        return SessionEvent.tokenRefreshed;
      case AuthChangeEvent.userUpdated:
        return SessionEvent.userUpdated;
      case AuthChangeEvent.passwordRecovery:
        return SessionEvent.passwordRecovery;
      default:
        // Incluye eventos deprecados o desconocidos: dominan los datos de la
        // sesión, nunca un nombre de evento sin respaldo real.
        return SessionEvent.unknown;
    }
  }
}
