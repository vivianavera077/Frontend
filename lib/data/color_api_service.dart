import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:stylemate/core/config/api_config_service.dart';
import 'package:stylemate/core/config/app_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Color detectado por el endpoint propio de Express (RF-208).
///
/// Es un dato de solo lectura: la usuaria siempre puede confirmarlo o
/// corregirlo. [colorId] es un ID de la paleta de 11; los demás campos son
/// informativos y no se persisten como regla de combinación.
class DetectedColor {
  const DetectedColor({
    required this.colorId,
    this.colorNombre,
    this.hexOrigen,
    this.confianza,
  });

  final String colorId;
  final String? colorNombre;
  final String? hexOrigen;
  final double? confianza;

  /// Decodifica `{data:{color_id,color_nombre,hex_origen,confianza}}`.
  /// Lanza [FormatException] si no hay `color_id` utilizable.
  factory DetectedColor.fromJson(Object? decoded) {
    final root = _asMap(decoded);
    final data = root == null ? null : _asMap(root['data']);
    if (data == null) {
      throw const FormatException('Respuesta de color sin data');
    }
    final id = _readString(data['color_id']);
    if (id == null || id.isEmpty) {
      throw const FormatException('Respuesta de color sin color_id');
    }
    return DetectedColor(
      colorId: id,
      colorNombre: _readString(data['color_nombre']),
      hexOrigen: _readString(data['hex_origen']),
      confianza: data['confianza'] is num
          ? (data['confianza'] as num).toDouble()
          : null,
    );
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

  static String? _readString(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;
}

/// Puerto inyectable para detectar el color dominante de una foto propia.
/// Permite al ViewModel probar el flujo sin red ni sesión real.
abstract class ColorDetectionPort {
  Future<DetectedColor?> detect(Uint8List bytes);
}

/// Cliente HTTP del endpoint `POST /api/v1/garments/dominant-color`.
///
/// Envía únicamente los bytes de la foto ya comprimida de la usuaria y el JWT
/// de la sesión vigente del SDK de Supabase. No guarda tokens, no usa
/// `service_role` y **nunca bloquea el registro**: cualquier fallo devuelve
/// `null` para que la interfaz ofrezca corrección manual.
class ColorApiService implements ColorDetectionPort {
  ColorApiService({
    http.Client? client,
    String? baseUrl,
    String? Function()? accessTokenProvider,
    ApiBaseUrlProvider? apiBaseUrlProvider,
  }) : _client = client ?? http.Client(),
       _baseUrlFijo = baseUrl == null
           ? null
           : AppConfig.normalizeBaseUrl(baseUrl),
       _apiBaseUrlProvider = apiBaseUrlProvider ?? ApiConfigService.instance,
       _accessTokenProvider = accessTokenProvider ?? defaultAccessToken;

  static const String dominantColorPath = '/api/v1/garments/dominant-color';
  static const Duration requestTimeout = Duration(seconds: 20);

  final http.Client _client;
  final String? _baseUrlFijo;
  final ApiBaseUrlProvider _apiBaseUrlProvider;
  final String? Function() _accessTokenProvider;

  /// URL efectiva: la de pruebas o la guardada en Perfil.
  String get baseUrl => _baseUrlFijo ?? _apiBaseUrlProvider.baseUrl;

  /// Lee el access token de la sesión activa del SDK oficial. Si el SDK no
  /// está inicializado (previsualización), devuelve `null` sin lanzar.
  static String? defaultAccessToken() {
    try {
      return Supabase.instance.client.auth.currentSession?.accessToken;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<DetectedColor?> detect(Uint8List bytes) async {
    final token = _accessTokenProvider();
    if (token == null || token.isEmpty) {
      return null;
    }
    if (bytes.isEmpty) {
      return null;
    }
    try {
      final response = await _client
          .post(
            Uri.parse('$baseUrl$dominantColorPath'),
            headers: <String, String>{
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/octet-stream',
              'Accept': 'application/json',
            },
            body: bytes,
          )
          .timeout(requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }
      return DetectedColor.fromJson(jsonDecode(response.body));
    } catch (_) {
      // Red, timeout, 401/404, cuerpo inválido o color_id nulo: degradar.
      return null;
    }
  }
}
