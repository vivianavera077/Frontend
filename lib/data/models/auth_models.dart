/// Modelos de autenticación del lote TASK-003 (RF-101/102/103).
library;

/// Tipo de resultado de un flujo de autenticación.
///
/// Se distinguen los fallos de credenciales (`failure`) de los fallos de
/// servicio (`unavailable`) y de los datos rechazados por el servidor
/// (`invalidData`) para poder mostrar un mensaje honesto y distinto.
enum AuthResultType {
  success,
  pendingVerification,
  duplicate,
  invalidData,
  unavailable,
  failure,
}

/// Datos mínimos necesarios para crear una cuenta (RF-101).
class RegistrationPayload {
  final String? name;
  final String email;
  final String password;
  final bool termsAccepted;

  const RegistrationPayload({
    this.name,
    required this.email,
    required this.password,
    required this.termsAccepted,
  });
}

/// Resultado del registro o del inicio de sesión.
class AuthResult {
  final AuthResultType type;
  final String? userId;
  final String? email;
  final String? errorMessage;

  const AuthResult.success({this.userId, this.email})
    : type = AuthResultType.success,
      errorMessage = null;

  const AuthResult.pendingVerification({required this.email})
    : type = AuthResultType.pendingVerification,
      userId = null,
      errorMessage = null;

  const AuthResult.duplicate({required this.email})
    : type = AuthResultType.duplicate,
      userId = null,
      errorMessage = null;

  /// El servidor rechazó los datos enviados (400 del contrato de la API).
  const AuthResult.invalidData({required this.errorMessage})
    : type = AuthResultType.invalidData,
      userId = null,
      email = null;

  /// El servicio no está disponible o falta configuración; no se inventan
  /// sesiones ni resultados.
  const AuthResult.unavailable({this.errorMessage})
    : type = AuthResultType.unavailable,
      userId = null,
      email = null;

  const AuthResult.failure({this.errorMessage})
    : type = AuthResultType.failure,
      userId = null,
      email = null;

  bool get isSuccess =>
      type == AuthResultType.success ||
      type == AuthResultType.pendingVerification;
}
