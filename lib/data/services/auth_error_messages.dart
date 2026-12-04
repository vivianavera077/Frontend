import 'package:stylemate/data/services/auth_api_service.dart';
import 'package:stylemate/data/services/supabase_auth_gateway.dart';

/// Traducción de errores a mensajes en español.
///
/// Se conserva [forApiError] para el contrato Express v0.1.0 (cliente de
/// negocio futuro) y se añade [forGatewayError] para los códigos devueltos por
/// Supabase Auth directo. Los textos son fijos: nunca se reenvía el `message`
/// crudo del proveedor, que puede contener datos técnicos o del correo.
class AuthErrorMessages {
  AuthErrorMessages._();

  static const String notConfigured =
      'La aplicación no tiene configurada la conexión con Supabase '
      '(SUPABASE_URL y SUPABASE_ANON_KEY), así que todavía no puede crear '
      'cuentas ni iniciar sesión.';

  static const String unavailable =
      'No pudimos conectar con el servicio de cuentas en este momento. '
      'Inténtalo de nuevo en unos minutos.';

  static const String emailTaken =
      'Ese correo ya está registrado. Inicia sesión o restablece tu contraseña.';

  static const String invalidCredentials = 'Correo o contraseña incorrectos.';

  static const String network =
      'No pudimos conectar con el servicio. Revisa tu conexión e inténtalo de '
      'nuevo.';

  static const String rateLimited =
      'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.';

  static const String sessionFailed =
      'No se pudo guardar la sesión en este dispositivo. Inténtalo de nuevo.';

  static const String invalidData =
      'Revisa los datos del formulario e inténtalo de nuevo.';

  static const String generic =
      'No se pudo completar la operación. Inténtalo de nuevo.';

  // Códigos propios de Supabase Auth (registro/sesión directos, Opción A).
  static const String emailInvalid =
      'Revisa el correo electrónico: no parece una dirección válida.';

  static const String emailNotAuthorized =
      'Ese dominio de correo no está permitido para crear cuentas. '
      'Prueba con otro correo.';

  static const String emailNotConfirmed =
      'Tu correo todavía no está confirmado. Abre el enlace que te enviamos '
      'y vuelve a iniciar sesión.';

  static const String weakPassword =
      'La contraseña no cumple la política de seguridad. Debe tener al menos '
      '8 caracteres.';

  /// Traducción de los códigos devueltos por Supabase Auth.
  static String forGatewayError(AuthGatewayException error) {
    switch (error.normalizedCode) {
      case 'user_already_exists':
      case 'email_taken':
      case 'email_address_exists':
        return emailTaken;
      case 'invalid_credentials':
        return invalidCredentials;
      case 'email_not_confirmed':
        return emailNotConfirmed;
      case 'email_address_invalid':
      case 'invalid_email':
        return emailInvalid;
      case 'email_address_not_authorized':
      case 'unauthorized_domain':
        return emailNotAuthorized;
      case 'weak_password':
        return weakPassword;
      case 'over_email_send_rate_limit':
        return rateLimited;
      case 'unexpected_response':
        return generic;
    }

    if (error.isRateLimited) {
      return rateLimited;
    }
    final status = int.tryParse(error.statusCode ?? '');
    if (status != null && status >= 500) {
      return unavailable;
    }
    return generic;
  }

  static String forApiError(AuthApiException error) {
    switch (error.code) {
      case AuthApiErrorCode.authUnavailable:
      case AuthApiErrorCode.routeNotFound:
        return unavailable;
      case AuthApiErrorCode.emailTaken:
        return emailTaken;
      case AuthApiErrorCode.invalidCredentials:
        return invalidCredentials;
      case AuthApiErrorCode.rateLimited:
        return rateLimited;
      case AuthApiErrorCode.networkUnavailable:
      case AuthApiErrorCode.networkTimeout:
        return network;
      case AuthApiErrorCode.sessionFailed:
        return sessionFailed;
      case AuthApiErrorCode.validationError:
        for (final detail in error.details) {
          if (detail.message.isNotEmpty) {
            return detail.message;
          }
        }
        return invalidData;
      default:
        return generic;
    }
  }
}
