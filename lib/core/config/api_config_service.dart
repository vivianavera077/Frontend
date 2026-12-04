import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show immutable;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stylemate/core/config/app_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Almacenamiento inyectable de la dirección del servidor StyleMate.
///
/// La URL es una dirección de servicio, no un secreto: nunca se piden ni se
/// guardan contraseñas, tokens ni claves. La implementación real usa
/// `shared_preferences`; las pruebas pueden entregar un doble en memoria.
abstract class ApiConfigStorage {
  Future<String?> read();
  Future<void> write(String value);
}

/// Implementación real sobre `shared_preferences` (TASK-067, contrato v5 §4).
class SharedPreferencesApiConfigStorage implements ApiConfigStorage {
  SharedPreferencesApiConfigStorage({this.key = 'stylemate.api_base_url'});

  final String key;
  SharedPreferences? _preferences;

  Future<SharedPreferences> _instance() async =>
      _preferences ??= await SharedPreferences.getInstance();

  @override
  Future<String?> read() async {
    try {
      return (await _instance()).getString(key);
    } catch (_) {
      // Sin plugin (por ejemplo, previsualización): se conserva el default.
      return null;
    }
  }

  @override
  Future<void> write(String value) async {
    await (await _instance()).setString(key, value);
  }
}

/// Proveedor síncrono de la URL efectiva de la API, inyectable en los clientes
/// HTTP. Devuelve siempre una base normalizada, sin barra final.
abstract class ApiBaseUrlProvider {
  String get baseUrl;
}

/// Configuración de la API en tiempo de ejecución.
///
/// Valor inicial: [AppConfig.resolvedApiBaseUrl] (`dart-define` o plataforma).
/// Si Perfil guarda otra dirección, se persiste y todos los clientes que
/// reciben este proveedor la usan en la siguiente petición, sin reconstruirlos.
class ApiConfigService implements ApiBaseUrlProvider {
  ApiConfigService({ApiConfigStorage? storage, String? defaultBaseUrl})
    : _storage = storage ?? SharedPreferencesApiConfigStorage(),
      _baseUrl = AppConfig.normalizeBaseUrl(
        defaultBaseUrl ?? AppConfig.resolvedApiBaseUrl,
      );

  /// Única instancia compartida por la aplicación. Las pruebas crean la suya
  /// con un almacenamiento falso; nunca usan las preferencias reales.
  static final ApiConfigService instance = ApiConfigService();

  final ApiConfigStorage _storage;
  String _baseUrl;

  @override
  String get baseUrl => _baseUrl;

  /// Carga la dirección persistida SOLO con bandera de desarrollo. En release
  /// se ignora cualquier valor guardado: la usuaria nunca configura un
  /// servidor y la base es la HTTPS documentada en `AppConfig`.
  Future<void> load() async {
    if (!AppConfig.desarrolloHabilitado) {
      _baseUrl = AppConfig.normalizeBaseUrl(AppConfig.resolvedApiBaseUrl);
      return;
    }
    final guardada = await _storage.read();
    if (guardada == null || guardada.trim().isEmpty) {
      return;
    }
    final normalizada = AppConfig.normalizeBaseUrl(guardada);
    if (esUrlValida(normalizada)) {
      _baseUrl = normalizada;
    }
  }

  /// Persiste y activa una nueva dirección. Rechaza texto vacío o una URL sin
  /// esquema http/https; el mensaje de error no incluye la URL ni credenciales.
  Future<void> guardarBaseUrl(String valor) async {
    if (!AppConfig.desarrolloHabilitado) {
      throw const ApiConfigException(
        'La conexión se configura en la compilación; no se cambia desde la app.',
      );
    }
    final normalizada = AppConfig.normalizeBaseUrl(valor);
    if (!esUrlValida(normalizada)) {
      throw const ApiConfigException(
        'Escribe una dirección válida que empiece por http:// o https://.',
      );
    }
    await _storage.write(normalizada);
    _baseUrl = normalizada;
  }

  /// Vuelve al valor de la plataforma (útil al cerrar sesión en pruebas).
  void restaurarValorPorDefecto() {
    _baseUrl = AppConfig.normalizeBaseUrl(AppConfig.resolvedApiBaseUrl);
  }

  static bool esUrlValida(String valor) {
    final uri = Uri.tryParse(AppConfig.normalizeBaseUrl(valor));
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }
}

class ApiConfigException implements Exception {
  const ApiConfigException(this.message);

  final String message;

  @override
  String toString() => 'ApiConfigException: $message';
}

/// Resultado honesto de `GET /api/v1/health`, sin IP, ruta ni token.
enum ApiHealthEstado {
  ok,
  transporte,
  sesionVencida,
  servicioNoDisponible,
  respuestaInvalida,
}

@immutable
class ApiHealthResultado {
  const ApiHealthResultado(this.estado, this.mensaje);

  final ApiHealthEstado estado;
  final String mensaje;

  bool get esCorrecto => estado == ApiHealthEstado.ok;
}

/// Textos exactos acordados en `docs/diseno/TASK-065-CORRECCIONES-FINALES.md`.
abstract final class ApiHealthMensajes {
  static const String ok = 'Conexión correcta. El servidor respondió.';
  static const String transporte =
      'No se pudo alcanzar el servidor configurado. Verifica la dirección y '
      'que el backend esté encendido.';
  static const String sesionVencida =
      'Tu sesión venció. Vuelve a iniciar sesión.';
  static const String servicioNoDisponible =
      'El servicio no está disponible en este momento. Inténtalo de nuevo.';
  static const String respuestaInvalida =
      'No pudimos interpretar la respuesta del servidor.';
}

/// Prueba de conexión del Perfil. Endpoint público del backend; el JWT se
/// envía solo si hay sesión, para poder distinguir 401/403 de un fallo de red.
class ApiHealthService {
  ApiHealthService({
    http.Client? client,
    ApiBaseUrlProvider? apiConfig,
    String? Function()? accessTokenProvider,
  }) : _client = client ?? http.Client(),
       _apiConfig = apiConfig ?? ApiConfigService.instance,
       _accessTokenProvider = accessTokenProvider ?? _tokenDeSesion;

  /// JWT de la sesión vigente, solo si el SDK oficial está inicializado.
  static String? _tokenDeSesion() {
    try {
      return Supabase.instance.client.auth.currentSession?.accessToken;
    } catch (_) {
      return null;
    }
  }

  static const String healthPath = '/api/v1/health';
  static const Duration requestTimeout = Duration(seconds: 12);

  final http.Client _client;
  final ApiBaseUrlProvider _apiConfig;
  final String? Function() _accessTokenProvider;

  Future<ApiHealthResultado> probarConexion() async {
    final token = _accessTokenProvider();
    final cabeceras = <String, String>{'Accept': 'application/json'};
    if (token != null && token.isNotEmpty) {
      cabeceras['Authorization'] = 'Bearer $token';
    }
    final uri = Uri.parse('${_apiConfig.baseUrl}$healthPath');
    http.Response respuesta;
    try {
      final peticion = http.Request('GET', uri)..headers.addAll(cabeceras);
      final enviada = await _client.send(peticion).timeout(requestTimeout);
      respuesta = await http.Response.fromStream(enviada);
    } on TimeoutException {
      return const ApiHealthResultado(
        ApiHealthEstado.transporte,
        ApiHealthMensajes.transporte,
      );
    } on SocketException {
      return const ApiHealthResultado(
        ApiHealthEstado.transporte,
        ApiHealthMensajes.transporte,
      );
    } on http.ClientException {
      return const ApiHealthResultado(
        ApiHealthEstado.transporte,
        ApiHealthMensajes.transporte,
      );
    } catch (_) {
      return const ApiHealthResultado(
        ApiHealthEstado.respuestaInvalida,
        ApiHealthMensajes.respuestaInvalida,
      );
    }

    if (respuesta.statusCode == 401 || respuesta.statusCode == 403) {
      return const ApiHealthResultado(
        ApiHealthEstado.sesionVencida,
        ApiHealthMensajes.sesionVencida,
      );
    }
    if (respuesta.statusCode >= 500) {
      return const ApiHealthResultado(
        ApiHealthEstado.servicioNoDisponible,
        ApiHealthMensajes.servicioNoDisponible,
      );
    }
    if (respuesta.statusCode < 200 || respuesta.statusCode >= 300) {
      return const ApiHealthResultado(
        ApiHealthEstado.respuestaInvalida,
        ApiHealthMensajes.respuestaInvalida,
      );
    }
    try {
      final dato = jsonDecode(respuesta.body);
      final mapa = dato is Map ? Map<String, dynamic>.from(dato) : null;
      if (mapa == null || mapa['status'] != 'ok') {
        return const ApiHealthResultado(
          ApiHealthEstado.respuestaInvalida,
          ApiHealthMensajes.respuestaInvalida,
        );
      }
    } catch (_) {
      return const ApiHealthResultado(
        ApiHealthEstado.respuestaInvalida,
        ApiHealthMensajes.respuestaInvalida,
      );
    }
    return const ApiHealthResultado(ApiHealthEstado.ok, ApiHealthMensajes.ok);
  }
}
