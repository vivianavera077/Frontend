import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:stylemate/core/config/api_config_service.dart';
import 'package:stylemate/core/config/app_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Prenda devuelta por el generador remoto: solo ID real y rol.
@immutable
class GenerateOutfitPrenda {
  const GenerateOutfitPrenda({required this.garmentId, required this.rol});

  final String garmentId;
  final String rol;
}

/// Propuesta del contrato TASK-156: ID, prendas reales y explicación breve.
@immutable
class GenerateOutfitPropuesta {
  const GenerateOutfitPropuesta({
    required this.id,
    required this.prendas,
    this.explicacion = '',
  });

  final String id;
  final List<GenerateOutfitPrenda> prendas;
  final String explicacion;
}

/// Respuesta 200 del endpoint: exactamente cinco propuestas.
@immutable
class GenerateOutfitRespuesta {
  const GenerateOutfitRespuesta({required this.propuestas});

  final List<GenerateOutfitPropuesta> propuestas;
}

/// Fallo controlado del generador remoto.
///
/// Nunca contiene URL, token, cuerpo ni detalle técnico: la interfaz solo
/// distingue las causas y activa el respaldo local.
sealed class GenerateOutfitException implements Exception {
  const GenerateOutfitException();
}

/// El backend no está configurado (503 `GROQ_NOT_CONFIGURED`) o no hay base.
class GenerateOutfitNoConfigurado extends GenerateOutfitException {
  const GenerateOutfitNoConfigurado();
}

/// El servidor respondió con error (502 `GROQ_ERROR`, 5xx o cuerpo inválido).
class GenerateOutfitErrorServidor extends GenerateOutfitException {
  const GenerateOutfitErrorServidor();
}

/// Fallo de red o tiempo de espera agotado.
class GenerateOutfitSinConexion extends GenerateOutfitException {
  const GenerateOutfitSinConexion();
}

/// No hay sesión vigente para autenticar la petición.
class GenerateOutfitSinSesion extends GenerateOutfitException {
  const GenerateOutfitSinSesion();
}

/// Puerto inyectable: permite probar el ciclo de propuestas sin red ni sesión.
abstract class GenerateOutfitPort {
  Future<GenerateOutfitRespuesta> generar({
    String? clima,
    List<String> estilo = const <String>[],
    Set<String> excluirFirmas = const <String>{},
  });
}

/// Cliente de `POST /api/v1/generate-outfit` (contrato TASK-156).
///
/// Envía únicamente el JWT de la sesión vigente. La clave de Groq vive solo en
/// el backend: aquí no se lee, no se guarda y no se registra.
class GenerateOutfitService implements GenerateOutfitPort {
  GenerateOutfitService({
    http.Client? client,
    String? baseUrl,
    String? Function()? accessTokenProvider,
    ApiBaseUrlProvider? apiBaseUrlProvider,
  }) : _client = client ?? http.Client(),
       _baseUrlFijo = baseUrl == null
           ? null
           : AppConfig.normalizeBaseUrl(baseUrl),
       _apiBaseUrlProvider = apiBaseUrlProvider ?? ApiConfigService.instance,
       _accessTokenProvider = accessTokenProvider ?? _defaultAccessToken;

  static const String path = '/api/v1/generate-outfit';
  static const Duration requestTimeout = Duration(seconds: 20);

  final http.Client _client;
  final String? _baseUrlFijo;
  final ApiBaseUrlProvider _apiBaseUrlProvider;
  final String? Function() _accessTokenProvider;

  String get baseUrl => _baseUrlFijo ?? _apiBaseUrlProvider.baseUrl;

  static String? _defaultAccessToken() {
    try {
      return Supabase.instance.client.auth.currentSession?.accessToken;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<GenerateOutfitRespuesta> generar({
    String? clima,
    List<String> estilo = const <String>[],
    Set<String> excluirFirmas = const <String>{},
  }) async {
    if (baseUrl.trim().isEmpty) {
      throw const GenerateOutfitNoConfigurado();
    }
    final token = _accessTokenProvider();
    if (token == null || token.isEmpty) {
      throw const GenerateOutfitSinSesion();
    }
    final cuerpo = <String, Object?>{
      if (clima != null && clima.trim().isNotEmpty) 'clima': clima.trim(),
      if (estilo.isNotEmpty) 'estilo': estilo,
      if (excluirFirmas.isNotEmpty)
        'excluirFirmas': excluirFirmas.toList(growable: false),
    };

    http.Response respuesta;
    try {
      respuesta = await _client
          .post(
            Uri.parse('$baseUrl$path'),
            headers: <String, String>{
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(cuerpo),
          )
          .timeout(requestTimeout);
    } on TimeoutException {
      throw const GenerateOutfitSinConexion();
    } on http.ClientException {
      throw const GenerateOutfitSinConexion();
    }

    final estado = respuesta.statusCode;
    if (estado == 503) {
      throw const GenerateOutfitNoConfigurado();
    }
    if (estado == 502) {
      throw const GenerateOutfitErrorServidor();
    }
    if (estado == 401 || estado == 403) {
      throw const GenerateOutfitSinSesion();
    }
    if (estado < 200 || estado >= 300) {
      throw const GenerateOutfitErrorServidor();
    }

    try {
      final decodificado = jsonDecode(respuesta.body);
      final raiz = decodificado is Map ? decodificado : null;
      final crudas = raiz?['propuestas'];
      // El contrato exige exactamente cinco: otra cantidad activa el respaldo.
      if (crudas is! List || crudas.length != 5) {
        throw const FormatException('Sin cinco propuestas');
      }
      final propuestas = <GenerateOutfitPropuesta>[];
      for (final cruda in crudas) {
        final mapa = cruda is Map ? cruda : null;
        final id = mapa?['id'];
        final prendasCrudas = mapa?['prendas'];
        if (mapa == null ||
            id is! String ||
            id.trim().isEmpty ||
            prendasCrudas is! List ||
            prendasCrudas.isEmpty) {
          throw const FormatException('Propuesta inválida');
        }
        final prendas = <GenerateOutfitPrenda>[];
        final ids = <String>{};
        for (final prendaCruda in prendasCrudas) {
          final prenda = prendaCruda is Map ? prendaCruda : null;
          final garmentId = prenda?['garmentId'];
          final rol = prenda?['rol'];
          if (prenda == null ||
              garmentId is! String ||
              garmentId.trim().isEmpty ||
              rol is! String ||
              rol.trim().isEmpty ||
              !ids.add(garmentId)) {
            throw const FormatException('Prenda inválida');
          }
          prendas.add(GenerateOutfitPrenda(garmentId: garmentId, rol: rol));
        }
        final explicacion = mapa['explicacion'];
        propuestas.add(
          GenerateOutfitPropuesta(
            id: id,
            prendas: List<GenerateOutfitPrenda>.unmodifiable(prendas),
            explicacion: explicacion is String ? explicacion.trim() : '',
          ),
        );
      }
      return GenerateOutfitRespuesta(
        propuestas: List<GenerateOutfitPropuesta>.unmodifiable(propuestas),
      );
    } on FormatException {
      throw const GenerateOutfitErrorServidor();
    }
  }
}
