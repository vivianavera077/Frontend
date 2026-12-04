/// Estados de la navegación protegida (RF-104, TASK-004; RF-112, TASK-006).
///
/// `unknown` solo se usa antes de consultar la sesión persistida; nunca se
/// presenta una pantalla privada mientras el estado no sea conocido.
/// `recovery` es la sesión temporal creada por el enlace de restablecimiento:
/// autoriza únicamente la pantalla P10 y jamás el área privada.
enum SessionStatus { unknown, authenticated, unauthenticated, recovery }

/// Eventos normalizados del proveedor de identidad.
///
/// Se definen aquí, sin tipos del SDK, para poder probar la regla de mapeo sin
/// inicializar Supabase ni abrir la red.
enum SessionEvent {
  initialSession,
  signedIn,
  signedOut,
  tokenRefreshed,
  userUpdated,
  passwordRecovery,
  unknown,
}

/// Traduce un evento de sesión a un destino de navegación.
///
/// La ausencia de sesión y el cierre explícito (incluido el producido por un
/// token inválido o expirado) siempre llevan al inicio de sesión, sin datos
/// privados. Los eventos normales con sesión mantienen el área protegida.
/// `passwordRecovery` con sesión temporal lleva a `recovery`: es la corrección
/// de seguridad de RF-112, nunca debe abrir el perfil (TASK-006/Fase 3).
SessionStatus mapSessionStatus(SessionEvent event, {required bool hasSession}) {
  if (event == SessionEvent.signedOut || !hasSession) {
    return SessionStatus.unauthenticated;
  }
  if (event == SessionEvent.passwordRecovery) {
    return SessionStatus.recovery;
  }
  return SessionStatus.authenticated;
}
