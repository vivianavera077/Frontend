/// Validadores del formulario de autenticación (RF-102).
///
/// Reglas fijadas por DERCAS y decisiones TASK-003:
/// - Correo obligatorio, formato razonable, máximo 254, `trim` y normalización
///   del dominio.
/// - Contraseña obligatoria, mín. 8 caracteres, sin trim ni normalización.
/// - Confirmación exacta.
/// - Aceptación de términos obligatoria.
class AuthValidators {
  AuthValidators._();

  static const int passwordMinLength = 8;
  static const int emailMaxLength = 254;

  /// Normaliza el correo: `trim` y dominio en minúsculas. No recorta el local.
  static String normalizeEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return '';
    }
    final atIndex = trimmed.lastIndexOf('@');
    if (atIndex <= 0) {
      return trimmed;
    }
    final local = trimmed.substring(0, atIndex);
    final domain = trimmed.substring(atIndex + 1).toLowerCase();
    return '$local@$domain';
  }

  /// Valida el nombre opcional (no obligatorio; se acepta vacío).
  static String? validateName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return null;
    }
    return null;
  }

  /// Valida el correo: obligatorio, formato, longitud máxima y normalización.
  static String? validateEmail(String? value) {
    final email = normalizeEmail(value);
    if (email.isEmpty) {
      return 'El correo electrónico es obligatorio.';
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(email)) {
      return 'Ingresa un correo electrónico válido.';
    }
    if (email.length > emailMaxLength) {
      return 'El correo electrónico no puede superar los 254 caracteres.';
    }
    return null;
  }

  /// Valida la contraseña: obligatoria y mín. 8 caracteres, sin trim ni normalizar.
  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'La contraseña es obligatoria.';
    }
    if (value.length < passwordMinLength) {
      return 'La contraseña debe tener al menos 8 caracteres.';
    }
    return null;
  }

  /// Valida que la confirmación coincida exactamente con la contraseña.
  static String? validateConfirmPassword(
    String? password,
    String? confirmation,
  ) {
    if (confirmation == null || confirmation.isEmpty) {
      return 'Confirma tu contraseña.';
    }
    if (password != confirmation) {
      return 'Las contraseñas no coinciden.';
    }
    return null;
  }

  /// Valida la aceptación de los términos (obligatoria, no premarcada).
  static String? validateTermsAccepted(bool accepted) {
    if (!accepted) {
      return 'Debes aceptar para continuar.';
    }
    return null;
  }
}
