import 'package:stylemate/data/models/auth_models.dart';
import 'package:stylemate/data/services/auth_error_messages.dart';
import 'package:stylemate/data/services/supabase_auth_gateway.dart';

/// Contrato de repositorio de autenticación consumido por los ViewModels.
abstract class AuthRepository {
  Future<AuthResult> register({required RegistrationPayload payload});

  Future<AuthResult> login({required String email, required String password});
}

/// Autenticación directa con Supabase Auth desde Flutter (TASK-003 Fase 5,
/// Opción A autorizada por Viviana). Ya no depende de Express ni de
/// `localhost:3000`: el SDK oficial gestiona la sesión local y el JWT.
///
/// Reglas de honestidad (RF-101/RF-103):
/// - sin configuración válida no se intenta autenticar ni se simula sesión;
/// - `email_confirmed_at == null` nunca se presenta como sesión iniciada;
/// - los códigos del proveedor se traducen a mensajes fijos en español;
/// - el login solo es exitoso si el SDK devolvió una sesión real.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository({SupabaseAuthGateway? gateway})
    : _gateway = gateway ?? SupabaseSdkAuthGateway();

  final SupabaseAuthGateway _gateway;

  @override
  Future<AuthResult> register({required RegistrationPayload payload}) async {
    if (!_gateway.isAvailable) {
      return const AuthResult.unavailable(
        errorMessage: AuthErrorMessages.notConfigured,
      );
    }

    try {
      final result = await _gateway.signUp(
        email: payload.email,
        password: payload.password,
        nombre: payload.name,
      );
      if (!result.emailConfirmed) {
        // D-01: confirmación de correo activa; todavía no hay sesión.
        return AuthResult.pendingVerification(
          email: result.email ?? payload.email,
        );
      }
      return AuthResult.success(
        userId: result.userId,
        email: result.email ?? payload.email,
      );
    } on AuthGatewayException catch (error) {
      return _mapGatewayError(error, email: payload.email);
    }
  }

  @override
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    if (!_gateway.isAvailable) {
      return const AuthResult.unavailable(
        errorMessage: AuthErrorMessages.notConfigured,
      );
    }

    try {
      final result = await _gateway.signInWithPassword(
        email: email,
        password: password,
      );
      if (!result.sessionEstablished) {
        // El SDK no persistió la sesión: no se inventa un ingreso.
        return const AuthResult.unavailable(
          errorMessage: AuthErrorMessages.sessionFailed,
        );
      }
      return AuthResult.success(
        userId: result.userId,
        email: result.email ?? email,
      );
    } on AuthGatewayException catch (error) {
      return _mapGatewayError(error, email: email);
    }
  }

  AuthResult _mapGatewayError(
    AuthGatewayException error, {
    required String email,
  }) {
    final code = error.normalizedCode;

    if (code == 'user_already_exists' ||
        code == 'email_taken' ||
        code == 'email_address_exists') {
      return AuthResult.duplicate(email: email);
    }

    final message = AuthErrorMessages.forGatewayError(error);

    if (code == 'email_not_confirmed' ||
        code == 'email_address_invalid' ||
        code == 'email_address_not_authorized' ||
        code == 'invalid_email' ||
        code == 'unauthorized_domain' ||
        code == 'weak_password') {
      // El ViewModel muestra `errorMessage` para `invalidData`: permite dar un
      // mensaje explícito sin cambiar el contrato de la interfaz ni las pruebas
      // aprobadas de la capa de presentación.
      return AuthResult.invalidData(errorMessage: message);
    }

    if (code == 'invalid_credentials') {
      // El ViewModel mantiene el mensaje neutro ante credenciales inválidas.
      return AuthResult.failure(errorMessage: message);
    }

    return AuthResult.unavailable(errorMessage: message);
  }
}

/// Alias de compatibilidad: antes envolvía la API Express v0.1.0 y una
/// restauración manual de tokens. Conserva el nombre para no romper
/// inyecciones existentes, pero delega al repositorio de Supabase Auth directo.
/// El cliente `AuthApiService` permanece en su archivo para uso de negocio
/// futuro; ya no interviene en registro ni inicio de sesión.
class ApiAuthRepository extends SupabaseAuthRepository {
  ApiAuthRepository({super.gateway});
}
