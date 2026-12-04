import 'package:stylemate/core/config/supabase_bootstrap.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Conserva la sesión local con el SDK oficial de Supabase Auth.
///
/// El inicio de sesión lo resuelve la API Express, que devuelve los tokens de
/// Supabase; aquí se restauran en el SDK para que `onAuthStateChange` y las
/// llamadas de negocio posteriores usen el JWT del usuario. Nunca se guardan
/// contraseñas en el cliente.
///
/// Si no hay configuración (previsualización web sin credenciales) todos los
/// métodos son seguros y no hacen nada: no se inventa una sesión.
class SupabaseSessionService {
  const SupabaseSessionService();

  bool get isAvailable => SupabaseBootstrap.canUseAuth;

  /// Restaura la sesión con los tokens emitidos por Supabase Auth.
  Future<void> restore({
    required String accessToken,
    required String refreshToken,
  }) async {
    if (!isAvailable || refreshToken.isEmpty) {
      return;
    }
    await Supabase.instance.client.auth.setSession(
      refreshToken,
      accessToken: accessToken.isEmpty ? null : accessToken,
    );
  }

  Session? get currentSession {
    if (!isAvailable) {
      return null;
    }
    return Supabase.instance.client.auth.currentSession;
  }

  /// Eventos de sesión (`initialSession`, `signedIn`, `signedOut`,
  /// `tokenRefreshed`, `userUpdated`) para la navegación protegida de Fase 6.
  Stream<AuthState> get onAuthStateChange {
    if (!isAvailable) {
      return const Stream<AuthState>.empty();
    }
    return Supabase.instance.client.auth.onAuthStateChange;
  }

  Future<void> signOut() async {
    if (!isAvailable) {
      return;
    }
    await Supabase.instance.client.auth.signOut();
  }
}
