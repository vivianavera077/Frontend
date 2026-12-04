import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:stylemate/core/config/api_config_service.dart';
import 'package:stylemate/core/config/app_config.dart';
import 'package:stylemate/features/outfit/models/maquillaje.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Una alternativa devuelta por el asistente del backend (TASK-020).
///
/// Solo contiene IDs reales del inventario de la sesión, nunca fotos ni datos
/// de otra cuenta. [id] es un identificador efímero derivado de esos IDs para
/// el feedback explícito; no se muestra en la interfaz.
@immutable
class AgentProposal {
  const AgentProposal({
    required this.propuestaIds,
    this.razones = const <String>[],
    this.explicacion = '',
    this.confianza,
    this.usable = true,
    this.estado,
    this.faltantes = const <String>[],
    this.incompatibles = const <String>[],
    this.propuestaIdsValidos = true,
  });

  /// IDs reales exactamente como llegaron; no se recortan, filtran ni truncan.
  final List<String> propuestaIds;
  final List<String> razones;
  final String explicacion;
  final double? confianza;

  /// TASK-094: validez literal y conservada. `usable=false` o
  /// `sin-combinacion-valida`, faltantes/incompatibles nunca autorizan outfit.
  final bool usable;
  final String? estado;
  final List<String> faltantes;
  final List<String> incompatibles;
  final bool propuestaIdsValidos;

  /// Identificador acotado para `/agent/feedback`. No es una primary key ni
  /// viaja a otra cuenta: el backend lo asocia al `sub` del JWT verificado.
  String get id {
    const int limite = 200;
    final unido = propuestaIds.join('|');
    return unido.length <= limite ? unido : unido.substring(0, limite);
  }
}

/// TASK-032: fallo de red o tiempo de espera agotado al consultar al asistente.
///
/// Viaja como excepción controlada hasta el ViewModel para que la interfaz
/// DISTINGA «no hay servidor/IP alcanzable» de «el asistente no propuso nada».
/// No contiene URL, IP, token ni detalle de la excepción original: esos datos
/// son configuración o información sensible y nunca se muestran al usuario.
class AgentConnectionException implements Exception {
  const AgentConnectionException();

  @override
  String toString() => 'AgentConnectionException';
}

/// Limitación temporal comunicada por el backend (TASK-020, corrección 429).
///
/// Viaja como excepción controlada hasta el ViewModel para que respete el
/// tiempo pedido por el servidor. No contiene tokens, cabeceras ni cuerpo de
/// la respuesta; solo el número de segundos esperado.
class AgentRateLimited implements Exception {
  const AgentRateLimited(this.retryAfterSeconds);

  /// Segundos que el servicio pide esperar antes de una nueva petición.
  final int retryAfterSeconds;

  @override
  String toString() =>
      'AgentRateLimited(retryAfterSeconds: $retryAfterSeconds)';
}

/// TASK-036: el servicio respondió, pero con un estado HTTP de error (401,
/// 403, 404, 5xx, ...) distinto de 429. Viaja como excepción controlada hasta
/// el ViewModel para que la interfaz distinga esta causa de la pérdida
/// de conexión. Nunca contiene código de estado, cuerpo, URL ni cabeceras:
/// esos datos son técnicos o sensibles y no se muestran a la usuaria.
class AgentServerException implements Exception {
  const AgentServerException();

  @override
  String toString() => 'AgentServerException';
}

/// Respuesta legible del asistente. El motor determinista sigue siendo la vía
/// principal: esto es una MEJORA OPCIONAL, no un reemplazo.
@immutable
class AgentRecommendation {
  const AgentRecommendation({
    required this.propuestas,
    this.explicacion = '',
    this.modeloVersion,
    this.maquillaje,
    this.usable = true,
    this.estado,
    this.faltantes = const <String>[],
    this.incompatibles = const <String>[],
  });

  final List<AgentProposal> propuestas;
  final String explicacion;
  final String? modeloVersion;

  /// Campos TASK-094 conservados sin inventar valores ni ocultar `propuestaIds`.
  final bool usable;
  final String? estado;
  final List<String> faltantes;
  final List<String> incompatibles;

  /// TASK-051/RF-501–506: recomendación opcional de `data.maquillaje`.
  /// `null` cuando el agente no la envía o no cumple el contrato v3; nunca
  /// sustituye a las propuestas reales ni bloquea el outfit.
  final Maquillaje? maquillaje;

  factory AgentRecommendation.fromJson(Object? decoded) {
    final root = _asMap(decoded);
    final data = root == null ? null : _asMap(root['data']);
    if (data == null) {
      throw const FormatException('Respuesta del asistente sin data');
    }
    final crudas = data['propuestas'];
    if (crudas is! List) {
      throw const FormatException('Respuesta del asistente sin propuestas');
    }
    final propuestas = <AgentProposal>[];
    final estadoRespuesta = _texto(data['estado']);
    final faltantesRespuesta = _listaTexto(data['faltantes']);
    final incompatiblesRespuesta = _listaTexto(data['incompatibles']);
    final noUsable =
        data['usable'] == false ||
        estadoRespuesta == 'sin-combinacion-valida' ||
        faltantesRespuesta.isNotEmpty ||
        incompatiblesRespuesta.isNotEmpty;
    for (final entrada in crudas) {
      final mapa = _asMap(entrada);
      if (mapa == null) {
        // Una entrada no verificable no se omite silenciosamente ni se inventa.
        propuestas.add(
          AgentProposal(
            propuestaIds: const <String>[],
            usable: false,
            estado: 'sin-combinacion-valida',
            faltantes: const <String>['propuesta-no-verificable'],
            propuestaIdsValidos: false,
          ),
        );
        continue;
      }
      final idsCrudos = mapa['propuestaIds'];
      final idsValidos =
          idsCrudos is List && idsCrudos.every((id) => id is String);
      final ids = idsCrudos is List
          ? idsCrudos.whereType<String>().toList(growable: false)
          : const <String>[];
      final estadoPropuesta = _texto(mapa['estado']);
      final faltantesPropuesta = _listaTexto(mapa['faltantes']);
      final incompatiblesPropuesta = _listaTexto(mapa['incompatibles']);
      final propuestaNoUsable =
          noUsable ||
          mapa['usable'] == false ||
          estadoPropuesta == 'sin-combinacion-valida' ||
          faltantesPropuesta.isNotEmpty ||
          incompatiblesPropuesta.isNotEmpty ||
          !idsValidos ||
          idsCrudos.isEmpty;
      propuestas.add(
        AgentProposal(
          // Conservar exactamente los strings recibidos, incluso lista vacía.
          propuestaIds: List<String>.unmodifiable(ids),
          razones: _strings(mapa['razones'], limite: 6),
          explicacion: _texto(mapa['explicacion']) ?? '',
          confianza: mapa['confianza'] is num
              ? (mapa['confianza'] as num).toDouble()
              : null,
          usable: !propuestaNoUsable,
          estado: estadoPropuesta ?? estadoRespuesta,
          faltantes: List<String>.unmodifiable(<String>[
            ...faltantesRespuesta,
            ...faltantesPropuesta,
          ]),
          incompatibles: List<String>.unmodifiable(<String>[
            ...incompatiblesRespuesta,
            ...incompatiblesPropuesta,
          ]),
          propuestaIdsValidos: idsValidos,
        ),
      );
    }
    return AgentRecommendation(
      propuestas: List<AgentProposal>.unmodifiable(propuestas),
      explicacion: _texto(data['explicacion']) ?? '',
      modeloVersion: _texto(data['modeloVersion']),
      maquillaje: Maquillaje.fromJson(data['maquillaje']),
      usable: !noUsable && propuestas.every((propuesta) => propuesta.usable),
      estado: estadoRespuesta,
      faltantes: faltantesRespuesta,
      incompatibles: incompatiblesRespuesta,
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

  static String? _texto(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  /// No trim/filtra/trunca contenido de `faltantes`/`incompatibles`.
  /// Una lista vacía permanece vacía y `null`/tipo inválido no se convierte en [].
  static List<String> _listaTexto(Object? value) {
    if (value is! List) {
      // Si el campo no es lista, no hay lista verificable que conservar.
      return value == null
          ? const <String>[]
          : const <String>['valor-no-verificable'];
    }
    return value
        .map((item) => item is String ? item : item.toString())
        .toList(growable: false);
  }

  static List<String> _strings(Object? value, {required int limite}) {
    if (value is! List) {
      return const <String>[];
    }
    return value
        .whereType<String>()
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .take(limite)
        .toList(growable: false);
  }
}

/// Puerto inyectable: permite probar la integración sin red ni sesión real.
abstract class AgentRecommendationPort {
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  });

  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  });

  Future<bool> resetPreferences();

  /// TASK-022/RF-326: deshace SOLO la última valoración de la usuaria.
  ///
  /// El backend recalcula los pesos desde el historial sin borrarlo. La
  /// implementación por defecto mantiene compatibilidad con puertos de prueba
  /// que no modelan esta acción; el cliente real la sobrescribe.
  Future<bool> undoFeedback() async => false;
}

/// Cliente HTTP de los tres endpoints opcionales del agente (TASK-020).
///
/// Envía únicamente el JWT de la sesión vigente del SDK oficial. No guarda
/// tokens, no usa `service_role`, no envía `user_id` y **nunca bloquea** la
/// generación local: cualquier fallo devuelve `null` (o `false`) sin lanzar.
class AgentRecommendationService implements AgentRecommendationPort {
  AgentRecommendationService({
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

  static const String recommendPath = '/api/v1/agent/recommend';
  static const String feedbackPath = '/api/v1/agent/feedback';
  static const String undoFeedbackPath = '/api/v1/agent/feedback/undo';
  static const String resetPath = '/api/v1/agent/preferences/reset';
  static const Duration requestTimeout = Duration(seconds: 20);

  /// Solo si el servidor no envía un tiempo legible. Nunca se reintenta solo.
  static const int esperaPorDefectoSegundos = 30;
  static const int esperaMaximaSegundos = 3600;

  /// Campos de contexto admitidos por el validador de feedback del backend.
  /// TASK-021: `motivo` viaja dentro de `contexto` (jsonb, sin migración).
  /// TASK-022/FE: `comentario` es opcional y el backend lo acepta hasta 280.
  static const Set<String> _contextoPermitido = <String>{
    'estilo',
    'color',
    'ocasion',
    'clima',
    'motivo',
    'comentario',
  };
  static const int _limiteComentario = 280;
  static const int _limiteOtrosCampos = 80;

  final http.Client _client;
  final String? _baseUrlFijo;
  final ApiBaseUrlProvider _apiBaseUrlProvider;
  final String? Function() _accessTokenProvider;

  /// URL efectiva: la explícita de las pruebas o la configurada en Perfil.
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
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    // Solo esta consulta tipifica la pérdida de conexión: el fallback local
    // sigue intacto, pero la vista puede nombrar la causa sin culpar al
    // asistente ni a las prendas de la usuaria.
    final response = await _post(recommendPath, <String, dynamic>{
      'contexto': contexto,
    }, senalarConexion: true);
    if (response == null) {
      return null;
    }
    if (response.statusCode == 429) {
      // Una limitación NO es una indisponibilidad genérica: se propaga para
      // que la interfaz espere lo que pidió el servidor en vez de reintentar.
      throw AgentRateLimited(segundosDeEspera(response));
    }
    if (!_esExito(response.statusCode)) {
      // TASK-036: una respuesta HTTP de error (401/403/404/5xx, ...) es una
      // causa distinta de la pérdida de red y del límite de peticiones. Solo
      // se tipifica: ni el estado, ni el cuerpo ni la URL llegan a la vista.
      throw const AgentServerException();
    }
    try {
      final recomendacion = AgentRecommendation.fromJson(
        jsonDecode(response.body),
      );
      return recomendacion.propuestas.isEmpty ? null : recomendacion;
    } catch (_) {
      // Cuerpo inválido, esquema cambiado o propuestas vacías: degradar.
      return null;
    }
  }

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async {
    if (propuestaId.trim().isEmpty || (valoracion != -1 && valoracion != 1)) {
      return false;
    }
    final seguro = <String, String>{};
    for (final entrada in contexto.entries) {
      if (_contextoPermitido.contains(entrada.key) &&
          entrada.value is String &&
          (entrada.value as String).trim().isNotEmpty) {
        final texto = (entrada.value as String).trim();
        final limite = entrada.key == 'comentario'
            ? _limiteComentario
            : _limiteOtrosCampos;
        seguro[entrada.key] = texto.length > limite
            ? texto.substring(0, limite)
            : texto;
      }
    }
    final response = await _post(feedbackPath, <String, dynamic>{
      'propuestaId': propuestaId,
      'valoracion': valoracion,
      'contexto': seguro,
    });
    return response != null && _esExito(response.statusCode);
  }

  @override
  Future<bool> resetPreferences() async {
    final response = await _post(resetPath, <String, dynamic>{});
    return response != null && _esExito(response.statusCode);
  }

  /// TASK-022/RF-326: pide al backend que deshaga la última valoración.
  ///
  /// Mismo patrón que [resetPreferences]: JWT de sesión, sin `user_id` y sin
  /// lanzar. 401/503, red o cuerpo inesperado degradan a `false` (aviso en la
  /// interfaz). Solo un `data.deshecho == false` explícito se considera fallo;
  /// el estado 2xx sigue siendo la señal de éxito. Nunca devuelve tokens ni
  /// detalles del error al llamador.
  @override
  Future<bool> undoFeedback() async {
    final response = await _post(undoFeedbackPath, <String, dynamic>{});
    if (response == null || !_esExito(response.statusCode)) {
      return false;
    }
    try {
      final decoded = jsonDecode(response.body);
      final data = decoded is Map ? decoded['data'] : null;
      if (data is Map && data['deshecho'] == false) {
        return false;
      }
    } catch (_) {
      // Cuerpo no-JSON: el código 2xx ya acreditó la operación.
    }
    return true;
  }

  Future<http.Response?> _post(
    String path,
    Object body, {
    bool senalarConexion = false,
  }) async {
    // Corrección QA / contrato v6 §1: sin base configurada no existe el
    // servicio del agente. Nunca se llama a Supabase como si fuera Express;
    // se degrada al motor local con el aviso honesto del ViewModel.
    if (baseUrl.trim().isEmpty) {
      if (senalarConexion) {
        throw const AgentConnectionException();
      }
      return null;
    }
    final token = _accessTokenProvider();
    if (token == null || token.isEmpty) {
      return null;
    }
    try {
      return await _client
          .post(
            Uri.parse('$baseUrl$path'),
            headers: <String, String>{
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(requestTimeout);
    } catch (error) {
      // Timeout o fallo de transporte http: se distingue SOLO en recommend.
      // Los endpoints de feedback/reset/undo conservan su contrato de
      // degradar a false/null sin lanzar hacia la interfaz.
      if (senalarConexion &&
          (error is TimeoutException ||
              error is http.ClientException ||
              error is SocketException)) {
        throw const AgentConnectionException();
      }
      return null;
    }
  }

  /// Lee exclusivamente el tiempo de espera de las cabeceras públicas de
  /// limitación. No registra ni devuelve ninguna otra cabecera ni el cuerpo.
  static int segundosDeEspera(http.Response response) {
    final valor =
        _cabecera(response, 'retry-after') ??
        _cabecera(response, 'ratelimit-reset');
    final segundos = _aSegundos(valor);
    if (segundos == null) {
      return esperaPorDefectoSegundos;
    }
    if (segundos < 1) {
      return 1;
    }
    if (segundos > esperaMaximaSegundos) {
      return esperaMaximaSegundos;
    }
    return segundos;
  }

  static String? _cabecera(http.Response response, String nombre) {
    for (final entrada in response.headers.entries) {
      if (entrada.key.toLowerCase() == nombre) {
        return entrada.value;
      }
    }
    return null;
  }

  /// Acepta el formato de delta-segundos que envía el backend. Cualquier otro
  /// valor (por ejemplo una fecha HTTP) se trata como ausente.
  static int? _aSegundos(String? valor) {
    if (valor == null) {
      return null;
    }
    final texto = valor.trim();
    if (texto.isEmpty || RegExp(r'^\d+$').hasMatch(texto) == false) {
      return null;
    }
    return int.tryParse(texto);
  }

  static bool _esExito(int status) => status >= 200 && status < 300;
}
