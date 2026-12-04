import 'package:stylemate/core/config/app_config.dart';
import 'package:stylemate/core/config/supabase_bootstrap.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Resultado mínimo y verificable de una operación de autenticación.
///
/// No expone tokens ni tipos del SDK: el repositorio solo necesita saber si
/// hay usuario, si el correo fue confirmado y si el SDK conservó la sesión.
/// Nunca se simula una sesión: [sessionEstablished] se toma de la respuesta
/// real del proveedor de identidad.
class AuthGatewayResult {
  const AuthGatewayResult({
    required this.userId,
    required this.email,
    required this.emailConfirmed,
    required this.sessionEstablished,
  });

  final String userId;
  final String? email;
  final bool emailConfirmed;
  final bool sessionEstablished;
}

/// Error normalizado del proveedor de identidad, sin depender del contrato de
/// la API Express ni de tipos internos del SDK.
///
/// [statusCode] se conserva como texto porque el SDK lo expone como `String?`.
class AuthGatewayException implements Exception {
  const AuthGatewayException({this.code, this.statusCode, this.message = ''});

  final String? code;
  final String? statusCode;
  final String message;

  String get normalizedCode => (code ?? '').toLowerCase();

  bool get isRateLimited =>
      normalizedCode == 'over_email_send_rate_limit' ||
      int.tryParse(statusCode ?? '') == 429;

  @override
  String toString() =>
      'AuthGatewayException(code: $code, statusCode: $statusCode)';
}

/// Puerto de autenticación inyectable (Opción A, TASK-003 Fase 5).
///
/// Permite probar el repositorio con un cliente falso sin inicializar Supabase
/// ni abrir la red. Los eventos de sesión tienen valores por defecto seguros
/// para que un cliente falso no tenga que construir tipos del SDK.
abstract class SupabaseAuthGateway {
  bool get isAvailable;

  Future<AuthGatewayResult> signUp({
    required String email,
    required String password,
    String? nombre,
  });

  Future<AuthGatewayResult> signInWithPassword({
    required String email,
    required String password,
  });

  /// Eventos `signedIn`/`signedOut`/`tokenRefreshed` para la navegación
  /// protegida de Fase 6. El adaptador real los delega al SDK.
  Stream<AuthState> get onAuthStateChange => const Stream<AuthState>.empty();

  /// Sesión ya persistida por el SDK (`getSession`). Solo lectura.
  Session? get currentSession => null;

  Future<void> signOut() async {}

  /// RF-112: envía el enlace de restablecimiento al correo indicado.
  /// La implementación por defecto mantiene compatibles los clientes falsos
  /// existentes que no participan en la recuperación.
  Future<void> sendPasswordReset(String email) async {}

  /// RF-112: guarda la contraseña nueva usando la sesión temporal del enlace.
  Future<void> updatePassword(String newPassword) async {}
}

/// Adaptador real sobre el SDK oficial de Supabase Auth.
///
/// La sesión se conserva en el dispositivo automáticamente: `signUp` y
/// `signInWithPassword` del SDK guardan la sesión y notifican
/// `onAuthStateChange`; este repositorio no manipula tokens ni contraseñas.
class SupabaseSdkAuthGateway implements SupabaseAuthGateway {
  SupabaseSdkAuthGateway({GoTrueClient? client}) : _injectedClient = client;

  final GoTrueClient? _injectedClient;

  GoTrueClient get _auth => _injectedClient ?? Supabase.instance.client.auth;

  @override
  bool get isAvailable => SupabaseBootstrap.canUseAuth;

  @override
  Stream<AuthState> get onAuthStateChange =>
      isAvailable ? _auth.onAuthStateChange : const Stream<AuthState>.empty();

  @override
  Session? get currentSession => isAvailable ? _auth.currentSession : null;

  @override
  Future<void> signOut() async {
    if (isAvailable) {
      await _auth.signOut();
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    if (!isAvailable) {
      throw const AuthGatewayException(code: 'not_configured');
    }
    try {
      await _auth.resetPasswordForEmail(
        email,
        redirectTo: AppConfig.authRedirectUrl,
      );
    } on AuthException catch (error) {
      throw AuthGatewayException(
        code: error.code,
        statusCode: error.statusCode,
        message: error.message,
      );
    }
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    if (!isAvailable) {
      throw const AuthGatewayException(code: 'not_configured');
    }
    try {
      await _auth.updateUser(UserAttributes(password: newPassword));
    } on AuthException catch (error) {
      throw AuthGatewayException(
        code: error.code,
        statusCode: error.statusCode,
        message: error.message,
      );
    }
  }

  @override
  Future<AuthGatewayResult> signUp({
    required String email,
    required String password,
    String? nombre,
  }) async {
    try {
      final trimmedName = nombre?.trim() ?? '';
      final response = await _auth.signUp(
        email: email,
        password: password,
        emailRedirectTo: AppConfig.authRedirectUrl,
        data: trimmedName.isEmpty
            ? null
            : <String, dynamic>{'nombre': trimmedName},
      );
      return _read(response, fallbackEmail: email);
    } on AuthException catch (error) {
      throw AuthGatewayException(
        code: error.code,
        statusCode: error.statusCode,
        message: error.message,
      );
    }
  }

  @override
  Future<AuthGatewayResult> signInWithPassword({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _auth.signInWithPassword(
        email: email,
        password: password,
      );
      // El SDK ya guardó la sesión y emitió `signedIn` antes de devolver.
      return _read(response, fallbackEmail: email);
    } on AuthException catch (error) {
      throw AuthGatewayException(
        code: error.code,
        statusCode: error.statusCode,
        message: error.message,
      );
    }
  }

  AuthGatewayResult _read(
    AuthResponse response, {
    required String fallbackEmail,
  }) {
    final user = response.user;
    if (user == null) {
      throw const AuthGatewayException(code: 'unexpected_response');
    }
    return AuthGatewayResult(
      userId: user.id,
      email: user.email ?? fallbackEmail,
      emailConfirmed: user.emailConfirmedAt != null,
      sessionEstablished: response.session != null,
    );
  }
}
