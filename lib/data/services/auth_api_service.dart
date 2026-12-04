import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:stylemate/core/config/api_config_service.dart';
import 'package:stylemate/core/config/app_config.dart';

/// Códigos manejados por el cliente. Los cuatro primeros provienen del
/// contrato de la API Express v0.1.0 (`{error:{code,message,details?}}`); los
/// demás los genera este cliente.
class AuthApiErrorCode {
  AuthApiErrorCode._();

  static const String validationError = 'VALIDATION_ERROR';
  static const String emailTaken = 'EMAIL_TAKEN';
  static const String invalidCredentials = 'INVALID_CREDENTIALS';
  static const String authUnavailable = 'AUTH_UNAVAILABLE';
  static const String rateLimited = 'RATE_LIMITED';
  static const String routeNotFound = 'ROUTE_NOT_FOUND';
  static const String sessionFailed = 'SESSION_FAILED';

  static const String networkUnavailable = 'NETWORK_UNAVAILABLE';
  static const String networkTimeout = 'NETWORK_TIMEOUT';
  static const String unexpectedResponse = 'UNEXPECTED_RESPONSE';
  static const String notConfigured = 'AUTH_NOT_CONFIGURED';
}

/// Error de campo devuelto por el backend en `error.details[]`.
class AuthApiFieldError {
  const AuthApiFieldError({required this.path, required this.message});

  final String path;
  final String message;
}

/// Fallo de comunicación con la API de StyleMate.
class AuthApiException implements Exception {
  const AuthApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.details = const <AuthApiFieldError>[],
  });

  final String code;
  final String message;
  final int? statusCode;
  final List<AuthApiFieldError> details;

  @override
  String toString() => 'AuthApiException(code: $code, statusCode: $statusCode)';
}

/// Usuario devuelto por la API.
class AuthApiUser {
  const AuthApiUser({required this.id, this.email, this.emailConfirmedAt});

  final String id;
  final String? email;
  final String? emailConfirmedAt;
}

/// Sesión emitida por Supabase Auth y entregada por la API en el inicio de sesión.
class AuthApiSession {
  const AuthApiSession({required this.accessToken, required this.refreshToken});

  final String accessToken;
  final String refreshToken;
}

class AuthApiLoginResult {
  const AuthApiLoginResult({required this.user, required this.session});

  final AuthApiUser user;
  final AuthApiSession session;
}

/// Cliente HTTP de los endpoints de autenticación de Express.
///
/// Contrato consumido (TASK-003, `Backend/src` v0.1.0):
/// - `POST /api/v1/auth/register` → 201 `{data:{user:{id,email,...}}}`
/// - `POST /api/v1/auth/login` → 200 `{data:{session:{access_token,refresh_token},user:{...}}}`
/// - errores `{error:{code,message,details?}}` con 400/401/409/413/429/503.
class AuthApiService {
  AuthApiService({
    http.Client? client,
    String? baseUrl,
    ApiBaseUrlProvider? apiBaseUrlProvider,
  }) : _client = client ?? http.Client(),
       _baseUrlFijo = baseUrl == null
           ? null
           : AppConfig.normalizeBaseUrl(baseUrl),
       _apiBaseUrlProvider = apiBaseUrlProvider ?? ApiConfigService.instance;

  static const Duration requestTimeout = Duration(seconds: 20);

  static const String registerPath = '/api/v1/auth/register';
  static const String loginPath = '/api/v1/auth/login';

  final http.Client _client;
  final String? _baseUrlFijo;
  final ApiBaseUrlProvider _apiBaseUrlProvider;

  /// URL base usada por este cliente: explícita o configurada en Perfil.
  String get baseUrl => _baseUrlFijo ?? _apiBaseUrlProvider.baseUrl;

  Future<AuthApiUser> register({
    required String email,
    required String password,
    String? name,
  }) async {
    final payload = <String, dynamic>{
      'email': email,
      'password': password,
      'confirmPassword': password,
      'consent': true,
    };
    final trimmedName = name?.trim() ?? '';
    if (trimmedName.isNotEmpty) {
      payload['nombre'] = trimmedName;
    }

    final json = await _post(registerPath, payload);
    final data = _asMap(json['data']);
    final user = data == null ? null : _asMap(data['user']);
    final id = user == null ? null : _readString(user['id']);
    if (id == null || id.isEmpty) {
      throw _unexpectedResponse(registerPath);
    }

    return AuthApiUser(
      id: id,
      email: _readString(user?['email']),
      emailConfirmedAt: _readString(user?['email_confirmed_at']),
    );
  }

  Future<AuthApiLoginResult> login({
    required String email,
    required String password,
  }) async {
    final json = await _post(loginPath, {'email': email, 'password': password});

    final data = _asMap(json['data']);
    final session = data == null ? null : _asMap(data['session']);
    final user = data == null ? null : _asMap(data['user']);
    final accessToken = session == null
        ? null
        : _readString(session['access_token']);
    final refreshToken = session == null
        ? null
        : _readString(session['refresh_token']);
    if (accessToken == null ||
        accessToken.isEmpty ||
        refreshToken == null ||
        refreshToken.isEmpty) {
      throw _unexpectedResponse(loginPath);
    }

    return AuthApiLoginResult(
      user: AuthApiUser(
        id: _readString(user?['id']) ?? '',
        email: _readString(user?['email']),
      ),
      session: AuthApiSession(
        accessToken: accessToken,
        refreshToken: refreshToken,
      ),
    );
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    late final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$baseUrl$path'),
            headers: const <String, String>{
              'Content-Type': 'application/json; charset=utf-8',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(requestTimeout);
    } on AuthApiException {
      rethrow;
    } on TimeoutException {
      throw const AuthApiException(
        code: AuthApiErrorCode.networkTimeout,
        message: 'La solicitud tardó demasiado.',
      );
    } catch (_) {
      throw const AuthApiException(
        code: AuthApiErrorCode.networkUnavailable,
        message: 'No se pudo conectar con el servicio.',
      );
    }

    final decoded = _decodeBody(response.body);
    final isSuccess = response.statusCode >= 200 && response.statusCode < 300;
    if (isSuccess) {
      final json = _asMap(decoded);
      if (json == null) {
        throw _unexpectedResponse(path);
      }
      return json;
    }
    throw _errorFromResponse(response.statusCode, decoded);
  }

  AuthApiException _errorFromResponse(int statusCode, Object? decoded) {
    final json = _asMap(decoded);
    final error = json == null ? null : _asMap(json['error']);
    final code = error == null ? null : _readString(error['code']);
    if (code != null && code.isNotEmpty) {
      return AuthApiException(
        code: code,
        message: _readString(error?['message']) ?? '',
        statusCode: statusCode,
        details: _parseDetails(error?['details']),
      );
    }
    return AuthApiException(
      code: 'HTTP_$statusCode',
      message: 'Respuesta inesperada del servicio.',
      statusCode: statusCode,
    );
  }

  AuthApiException _unexpectedResponse(String path) => AuthApiException(
    code: AuthApiErrorCode.unexpectedResponse,
    message: 'Respuesta inesperada del servicio en $path.',
  );

  static Object? _decodeBody(String body) {
    if (body.trim().isEmpty) {
      return null;
    }
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }

  static Map<String, dynamic>? _asMap(Object? value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map) {
      return value.map<String, dynamic>(
        (key, item) => MapEntry(key.toString(), item),
      );
    }
    return null;
  }

  static String? _readString(Object? value) {
    if (value is String) {
      return value;
    }
    return null;
  }

  static List<AuthApiFieldError> _parseDetails(Object? value) {
    if (value is! List) {
      return const <AuthApiFieldError>[];
    }
    final details = <AuthApiFieldError>[];
    for (final item in value) {
      final map = _asMap(item);
      if (map == null) {
        continue;
      }
      final message = _readString(map['message']);
      if (message == null || message.isEmpty) {
        continue;
      }
      details.add(
        AuthApiFieldError(
          path: _readString(map['path']) ?? '',
          message: message,
        ),
      );
    }
    return details;
  }
}
