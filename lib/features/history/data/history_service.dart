import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:stylemate/core/config/api_config_service.dart';
import 'package:stylemate/core/config/app_config.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';

/// Invalidación efímera M6→M7; no contiene datos ni identidad de cuenta.
/// Sólo provoca una relectura autenticada de `/api/v1/stats`, una vez.
final ValueNotifier<int> historialUsoActualizacion = ValueNotifier<int>(0);

void notificarActualizacionUso() {
  historialUsoActualizacion.value++;
}

/// Fecha civil de Ecuador, zona America/Guayaquil, sin DST.
/// No reinterpreta fechas `YYYY-MM-DD` ni usa UTC para fechas civiles.
DateTime hoyEcuador() {
  const desplazamientoEcuador = Duration(hours: -5);
  final ahora = DateTime.now();
  final ecuador = ahora.add(desplazamientoEcuador - ahora.timeZoneOffset);
  return DateTime(ecuador.year, ecuador.month, ecuador.day);
}

/// Puerto de bajo nivel del historial (TASK-054 contrato v4 §2).
///
/// La identidad **nunca** viaja en el cuerpo: el backend obtiene el `sub` del
/// JWT verificado. Solo se envía `hoy` (fecha civil local del dispositivo) para
/// que el servidor valide la regla `fecha <= hoy`.
abstract class HistoryRemote {
  Future<Object?> fetchOutfits();
  Future<Object?> fetchDetail(String outfitId);

  Future<Object?> createUsage({
    required String outfitId,
    required String fechaUso,
    required String solicitudId,
    required String hoy,
    String? firmaPrendas,
    List<String> garmentIds = const <String>[],
  });

  Future<Object?> updateUsage({
    required String eventoId,
    required String fechaUso,
    required String hoy,
  });

  Future<void> deleteUsage(String eventoId);

  Future<Object?> fetchRepetition({
    required String outfitId,
    required String firma,
  });

  Future<Object?> fetchPlans();
  Future<Object?> createPlan({
    required String outfitId,
    required String fecha,
    required String hoy,
  });

  Future<Object?> updatePlan({
    required String planId,
    required String fecha,
    required String hoy,
  });
  Future<void> deletePlan(String planId);
}

/// Adaptador HTTP real sobre Express `/api/v1/history`, con el JWT de la sesión
/// vigente del SDK oficial. Sigue el patrón de `AgentRecommendationService`.
///
/// No guarda tokens, no usa `service_role`, no envía `user_id` y no incluye
/// mensajes técnicos (URL, IP, estado HTTP, cabeceras ni cuerpo) en las
/// excepciones que llegan a la interfaz.
class HttpHistoryRemote implements HistoryRemote {
  HttpHistoryRemote({
    http.Client? client,
    String? baseUrl,
    String? Function()? accessTokenProvider,
    ApiBaseUrlProvider? apiBaseUrlProvider,
  }) : _client = client ?? http.Client(),
       _baseUrlFijo = baseUrl == null
           ? null
           : AppConfig.normalizeBaseUrl(baseUrl),
       _apiBaseUrlProvider = apiBaseUrlProvider ?? ApiConfigService.instance,
       _accessTokenProvider =
           accessTokenProvider ?? AgentRecommendationService.defaultAccessToken;

  static const String outfitsPath = '/api/v1/history/outfits';
  static const String usagePath = '/api/v1/history/usage';
  static const String repetitionPath = '/api/v1/history/repetition';
  static const String plansPath = '/api/v1/history/plans';
  static const Duration requestTimeout = Duration(seconds: 20);

  final http.Client _client;
  final String? _baseUrlFijo;
  final ApiBaseUrlProvider _apiBaseUrlProvider;
  final String? Function() _accessTokenProvider;

  /// URL efectiva de esta petición: la de pruebas o la configurada en Perfil.
  String get baseUrl => _baseUrlFijo ?? _apiBaseUrlProvider.baseUrl;

  Future<http.Response> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String> query = const <String, String>{},
  }) async {
    final token = _accessTokenProvider();
    if (token == null || token.isEmpty) {
      throw const HistoryServiceException(HistoryMessages.noSession);
    }
    Uri uri = Uri.parse('$baseUrl$path');
    if (query.isNotEmpty) {
      uri = uri.replace(queryParameters: query);
    }
    final headers = <String, String>{
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
    };
    if (body != null) {
      headers['Content-Type'] = 'application/json';
    }
    try {
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) {
        request.body = jsonEncode(body);
      }
      final response = await _client.send(request).timeout(requestTimeout);
      return await http.Response.fromStream(response);
    } on TimeoutException {
      throw const HistoryServiceException(HistoryMessages.servidorNoAlcanzado);
    } on SocketException {
      throw const HistoryServiceException(HistoryMessages.servidorNoAlcanzado);
    } on http.ClientException {
      throw const HistoryServiceException(HistoryMessages.servidorNoAlcanzado);
    } on HistoryServiceException {
      rethrow;
    } catch (_) {
      throw const HistoryServiceException(HistoryMessages.generic);
    }
  }

  Object? _decode(http.Response response) {
    // TASK-067: se distingue la sesión vencida, el servicio caído y un cuerpo
    // ilegible. Nunca se filtra código HTTP, IP, ruta ni JWT en el mensaje.
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const HistoryServiceException(
        HistoryMessages.sesionVencida,
        sesionVencida: true,
      );
    }
    if (response.statusCode >= 500) {
      throw const HistoryServiceException(HistoryMessages.servidorNoDisponible);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String? codigo;
      String? mensaje;
      try {
        final error = jsonDecode(response.body);
        if (error is Map && error['error'] is Map) {
          final detalle = error['error'] as Map;
          codigo = detalle['code']?.toString();
          final texto = detalle['message'];
          if (texto is String) {
            mensaje = texto.trim();
          }
        }
      } catch (_) {
        // No exponer respuesta técnica; se conserva el error sanitizado.
      }
      if (codigo == 'CONJUNTO_INCOMPLETO') {
        throw const HistoryServiceException(
          HistoryMessages.conjuntoIncompleto,
          code: 'CONJUNTO_INCOMPLETO',
        );
      }
      // TASK-209: el rechazo por repetición conserva solo el mensaje seguro del
      // backend (fecha mínima y umbral); el resto del cuerpo se descarta.
      if (codigo == 'PLAN_ANTES_DEL_LIMITE' &&
          mensaje != null &&
          mensaje.isNotEmpty) {
        throw HistoryServiceException(mensaje, code: 'PLAN_ANTES_DEL_LIMITE');
      }
      throw const HistoryServiceException(HistoryMessages.generic);
    }
    // 204/200 sin cuerpo son respuestas válidas (por ejemplo, al deshacer).
    if (response.body.trim().isEmpty) {
      return null;
    }
    try {
      return jsonDecode(response.body);
    } catch (_) {
      throw const HistoryServiceException(HistoryMessages.respuestaInvalida);
    }
  }

  @override
  Future<Object?> fetchOutfits() => _send('GET', outfitsPath).then(_decode);

  @override
  Future<Object?> fetchDetail(String outfitId) {
    final id = Uri.encodeComponent(outfitId);
    return _send('GET', '$outfitsPath/$id').then(_decode);
  }

  @override
  Future<Object?> createUsage({
    required String outfitId,
    required String fechaUso,
    required String solicitudId,
    required String hoy,
    String? firmaPrendas,
    List<String> garmentIds = const <String>[],
  }) {
    return _send(
      'POST',
      usagePath,
      body: <String, Object?>{
        'outfitId': outfitId,
        'fechaUso': fechaUso,
        'solicitudId': solicitudId,
        'hoy': hoy,
        if (firmaPrendas != null && firmaPrendas.isNotEmpty)
          'firmaPrendas': firmaPrendas,
        if (garmentIds.isNotEmpty) 'garmentIds': garmentIds,
      },
    ).then(_decode);
  }

  @override
  Future<Object?> updateUsage({
    required String eventoId,
    required String fechaUso,
    required String hoy,
  }) {
    final id = Uri.encodeComponent(eventoId);
    return _send(
      'PATCH',
      '$usagePath/$id',
      body: <String, Object?>{'fechaUso': fechaUso, 'hoy': hoy},
    ).then(_decode);
  }

  @override
  Future<void> deleteUsage(String eventoId) {
    final id = Uri.encodeComponent(eventoId);
    return _send('DELETE', '$usagePath/$id').then((_) => null);
  }

  @override
  Future<Object?> fetchRepetition({
    required String outfitId,
    required String firma,
  }) {
    return _send(
      'GET',
      repetitionPath,
      query: <String, String>{
        'outfitId': outfitId,
        if (firma.isNotEmpty) 'firma': firma,
      },
    ).then(_decode);
  }

  @override
  Future<Object?> fetchPlans() => _send('GET', plansPath).then(_decode);

  @override
  Future<Object?> createPlan({
    required String outfitId,
    required String fecha,
    required String hoy,
  }) {
    return _send(
      'POST',
      plansPath,
      body: <String, Object?>{'outfitId': outfitId, 'fecha': fecha, 'hoy': hoy},
    ).then(_decode);
  }

  Future<Object?> createPlanWithRequest({
    required String outfitId,
    required String fecha,
    required String hoy,
    required String solicitudId,
  }) => _send(
    'POST',
    plansPath,
    body: <String, Object?>{
      'outfitId': outfitId,
      'fecha': fecha,
      'hoy': hoy,
      'solicitudId': solicitudId,
    },
  ).then(_decode);

  @override
  Future<Object?> updatePlan({
    required String planId,
    required String fecha,
    required String hoy,
  }) {
    final id = Uri.encodeComponent(planId);
    return _send(
      'PATCH',
      '$plansPath/$id',
      body: <String, Object?>{'fecha': fecha, 'hoy': hoy},
    ).then(_decode);
  }

  @override
  Future<void> deletePlan(String planId) {
    final id = Uri.encodeComponent(planId);
    return _send('DELETE', '$plansPath/$id').then((_) => null);
  }
}

/// Servicio inyectable del M6. Devuelve modelos inmutables, nunca JSON crudo.
abstract class HistoryService {
  Future<List<ResumenOutfitHistorial>> cargarHistorial();
  Future<DetalleHistorial> cargarDetalle(String outfitId);
  Future<ResultadoUso> marcarComoUsado({
    required String outfitId,
    required String fechaUso,
    required String solicitudId,
    required String hoy,
    String? firmaPrendas,
    List<String> garmentIds = const <String>[],
  });
  Future<EventoUso> corregirFechaUso({
    required String eventoId,
    required String fechaUso,
    required String hoy,
  });
  Future<void> deshacerUso(String eventoId);
  Future<RepeticionInfo> consultarRepeticion({
    required String outfitId,
    String firma = '',
  });
  Future<List<PlanOutfit>> cargarPlanes();
  Future<PlanOutfit> crearPlan({
    required String outfitId,
    required String fecha,
    required String hoy,
  });

  Future<PlanOutfit> moverPlan({
    required String planId,
    required String fecha,
    required String hoy,
  });
  Future<void> cancelarPlan(String planId);
}

/// Implementación por defecto: valida las reglas duras en el cliente y traduce
/// cualquier fallo a un mensaje de interfaz en español, sin detalles técnicos.
class DefaultHistoryService implements HistoryService {
  DefaultHistoryService({
    HistoryRemote? remote,
    ApiBaseUrlProvider? apiBaseUrlProvider,
  }) : _remote =
           remote ?? HttpHistoryRemote(apiBaseUrlProvider: apiBaseUrlProvider);

  final HistoryRemote _remote;
  List<PlanOutfit> _planesDetalle = const <PlanOutfit>[];

  @override
  Future<List<ResumenOutfitHistorial>> cargarHistorial() async {
    try {
      final respuesta = await _remote.fetchOutfits();
      final outfits = listaRespuesta(respuesta)
          .map(ResumenOutfitHistorial.fromJson)
          .toList(growable: false);
      final planes = <PlanOutfit>[];
      for (final mapa in listaRespuesta(respuesta)) {
        final detalle = mapa['planesDetalle'];
        if (detalle is List) {
          planes.addAll(
            detalle.whereType<Map>().map(
              (plan) => PlanOutfit.fromJson(Map<String, dynamic>.from(plan)),
            ),
          );
        }
      }
      _planesDetalle = List<PlanOutfit>.unmodifiable(planes);
      return outfits;
    } on HistoryServiceException {
      rethrow;
    } catch (_) {
      throw const HistoryServiceException(HistoryMessages.loadError);
    }
  }

  @override
  Future<DetalleHistorial> cargarDetalle(String outfitId) async {
    if (outfitId.trim().isEmpty) {
      throw const HistoryServiceException(HistoryMessages.missingId);
    }
    try {
      final raiz = raizRespuesta(await _remote.fetchDetail(outfitId));
      if (raiz == null) {
        throw const HistoryServiceException(HistoryMessages.detailError);
      }
      return DetalleHistorial.fromJson(raiz);
    } on HistoryServiceException {
      rethrow;
    } catch (_) {
      throw const HistoryServiceException(HistoryMessages.detailError);
    }
  }

  @override
  Future<ResultadoUso> marcarComoUsado({
    required String outfitId,
    required String fechaUso,
    required String solicitudId,
    required String hoy,
    String? firmaPrendas,
    List<String> garmentIds = const <String>[],
  }) async {
    if (outfitId.trim().isEmpty || solicitudId.trim().isEmpty) {
      throw const HistoryServiceException(HistoryMessages.missingId);
    }
    if (FechaCivil.desdeTexto(fechaUso) == null ||
        FechaCivil.desdeTexto(hoy) == null) {
      throw const HistoryServiceException(HistoryMessages.fechaInvalida);
    }
    if (FechaCivil.esFutura(fechaUso, hoy: FechaCivil.desdeTexto(hoy)!)) {
      throw const HistoryServiceException(HistoryMessages.fechaFutura);
    }
    try {
      final dato = raizRespuesta(
        await _remote.createUsage(
          outfitId: outfitId,
          fechaUso: fechaUso,
          solicitudId: solicitudId,
          hoy: hoy,
          firmaPrendas: firmaPrendas,
          garmentIds: garmentIds,
        ),
      );
      if (dato == null) {
        throw const HistoryServiceException(HistoryMessages.saveUsageError);
      }
      return ResultadoUso.fromJson(dato);
    } on HistoryServiceException {
      rethrow;
    } catch (_) {
      throw const HistoryServiceException(HistoryMessages.saveUsageError);
    }
  }

  @override
  Future<EventoUso> corregirFechaUso({
    required String eventoId,
    required String fechaUso,
    required String hoy,
  }) async {
    if (eventoId.trim().isEmpty) {
      throw const HistoryServiceException(HistoryMessages.missingId);
    }
    if (FechaCivil.desdeTexto(fechaUso) == null ||
        FechaCivil.desdeTexto(hoy) == null) {
      throw const HistoryServiceException(HistoryMessages.fechaInvalida);
    }
    if (FechaCivil.esFutura(fechaUso, hoy: FechaCivil.desdeTexto(hoy)!)) {
      throw const HistoryServiceException(HistoryMessages.fechaFutura);
    }
    try {
      final dato = raizRespuesta(
        await _remote.updateUsage(
          eventoId: eventoId,
          fechaUso: fechaUso,
          hoy: hoy,
        ),
      );
      if (dato == null) {
        throw const HistoryServiceException(HistoryMessages.saveUsageError);
      }
      final evento = _mapaEvento(dato['evento'] ?? dato);
      if (evento == null) {
        throw const HistoryServiceException(HistoryMessages.saveUsageError);
      }
      return EventoUso.fromJson(evento);
    } on HistoryServiceException {
      rethrow;
    } catch (_) {
      throw const HistoryServiceException(HistoryMessages.saveUsageError);
    }
  }

  @override
  Future<void> deshacerUso(String eventoId) async {
    if (eventoId.trim().isEmpty) {
      throw const HistoryServiceException(HistoryMessages.missingId);
    }
    try {
      await _remote.deleteUsage(eventoId);
    } on HistoryServiceException {
      rethrow;
    } catch (_) {
      throw const HistoryServiceException(HistoryMessages.saveUsageError);
    }
  }

  @override
  Future<RepeticionInfo> consultarRepeticion({
    required String outfitId,
    String firma = '',
  }) async {
    if (outfitId.trim().isEmpty) {
      throw const HistoryServiceException(HistoryMessages.missingId);
    }
    try {
      final dato = raizRespuesta(
        await _remote.fetchRepetition(outfitId: outfitId, firma: firma),
      );
      if (dato == null) {
        throw const HistoryServiceException(HistoryMessages.generic);
      }
      return RepeticionInfo.fromJson(dato);
    } on HistoryServiceException {
      rethrow;
    } catch (_) {
      throw const HistoryServiceException(HistoryMessages.generic);
    }
  }

  @override
  Future<List<PlanOutfit>> cargarPlanes() async {
    try {
      final remotos = listaRespuesta(await _remote.fetchPlans())
          .map(PlanOutfit.fromJson)
          .toList(growable: false);
      final combinados = <PlanOutfit>[...remotos, ..._planesDetalle];
      final porId = <String, PlanOutfit>{};
      final porClave = <String, PlanOutfit>{};
      for (final plan in combinados) {
        if (plan.id.isNotEmpty) {
          porId.putIfAbsent(plan.id, () => plan);
        } else {
          porClave.putIfAbsent('${plan.outfitId}|${plan.fecha}', () => plan);
        }
      }
      // Si el mismo plan viene en ambas fuentes, prevalece `/history/plans`.
      final planes = <PlanOutfit>[
        ...porId.values,
        ...porClave.values.where(
          (plan) => !porId.values.any(
            (conId) =>
                conId.outfitId == plan.outfitId && conId.fecha == plan.fecha,
          ),
        ),
      ];
      return List<PlanOutfit>.unmodifiable(planes);
    } on HistoryServiceException {
      rethrow;
    } catch (_) {
      throw const HistoryServiceException(HistoryMessages.loadError);
    }
  }

  @override
  Future<PlanOutfit> crearPlan({
    required String outfitId,
    required String fecha,
    required String hoy,
  }) async {
    if (outfitId.trim().isEmpty) {
      throw const HistoryServiceException(HistoryMessages.missingId);
    }
    _validarPlan(fecha, hoy);
    try {
      final dato = raizRespuesta(
        await _remote.createPlan(outfitId: outfitId, fecha: fecha, hoy: hoy),
      );
      return _planDesde(dato);
    } on HistoryServiceException {
      rethrow;
    } catch (_) {
      throw const HistoryServiceException(HistoryMessages.savePlanError);
    }
  }

  Future<PlanOutfit> crearPlanConSolicitud({
    required String outfitId,
    required String fecha,
    required String hoy,
    required String solicitudId,
  }) async {
    if (outfitId.trim().isEmpty || solicitudId.trim().isEmpty) {
      throw const HistoryServiceException(HistoryMessages.missingId);
    }
    _validarPlan(fecha, hoy);
    try {
      final remote = _remote;
      final respuesta = remote is HttpHistoryRemote
          ? await remote.createPlanWithRequest(
              outfitId: outfitId,
              fecha: fecha,
              hoy: hoy,
              solicitudId: solicitudId,
            )
          : await remote.createPlan(outfitId: outfitId, fecha: fecha, hoy: hoy);
      final dato = raizRespuesta(respuesta);
      return _planDesde(dato);
    } on HistoryServiceException {
      rethrow;
    } catch (_) {
      throw const HistoryServiceException(HistoryMessages.savePlanError);
    }
  }

  @override
  Future<PlanOutfit> moverPlan({
    required String planId,
    required String fecha,
    required String hoy,
  }) async {
    if (planId.trim().isEmpty) {
      throw const HistoryServiceException(HistoryMessages.missingId);
    }
    _validarPlan(fecha, hoy);
    try {
      final dato = raizRespuesta(
        await _remote.updatePlan(planId: planId, fecha: fecha, hoy: hoy),
      );
      return _planDesde(dato);
    } on HistoryServiceException {
      rethrow;
    } catch (_) {
      throw const HistoryServiceException(HistoryMessages.savePlanError);
    }
  }

  @override
  Future<void> cancelarPlan(String planId) async {
    if (planId.trim().isEmpty) {
      throw const HistoryServiceException(HistoryMessages.missingId);
    }
    try {
      await _remote.deletePlan(planId);
    } on HistoryServiceException {
      rethrow;
    } catch (_) {
      throw const HistoryServiceException(HistoryMessages.savePlanError);
    }
  }

  void _validarPlan(String fecha, String hoy) {
    final fechaCivil = FechaCivil.desdeTexto(fecha);
    final hoyCivil = FechaCivil.desdeTexto(hoy);
    if (fechaCivil == null || hoyCivil == null) {
      throw const HistoryServiceException(HistoryMessages.fechaInvalida);
    }
    if (!fechaCivil.isAfter(hoyCivil)) {
      throw const HistoryServiceException(HistoryMessages.planNoFuturo);
    }
  }

  PlanOutfit _planDesde(Object? dato) {
    if (dato == null) {
      throw const HistoryServiceException(HistoryMessages.savePlanError);
    }
    final plano = dato is Map ? Map<String, dynamic>.from(dato) : null;
    final plan = plano?['plan'] ?? dato;
    final mapa = plan is Map ? Map<String, dynamic>.from(plan) : null;
    if (mapa == null) {
      throw const HistoryServiceException(HistoryMessages.savePlanError);
    }
    return PlanOutfit.fromJson(mapa);
  }

  static Map<String, dynamic>? _mapaEvento(Object? valor) {
    if (valor is! Map) {
      return null;
    }
    return Map<String, dynamic>.from(valor);
  }
}

/// Error normalizado del M6. `message` ya es texto visible y seguro.
class HistoryServiceException implements Exception {
  const HistoryServiceException(
    this.message, {
    this.sesionVencida = false,
    this.code,
  });

  final String message;
  final String? code;

  /// `true` solo en 401/403: la capa de sesión decide cómo avisar.
  final bool sesionVencida;

  @override
  String toString() => 'HistoryServiceException: $message';
}

/// Textos acordados en TASK-055 §7, sin códigos HTTP, UUID, IP ni rutas.
abstract final class HistoryMessages {
  static const String noSession =
      'No hay una sesión activa. Vuelve a iniciar sesión.';
  static const String servidorNoAlcanzado =
      'No se pudo alcanzar el servidor configurado. Verifica la dirección y '
      'que el backend esté encendido.';
  static const String sesionVencida =
      'Tu sesión venció. Vuelve a iniciar sesión.';
  static const String servidorNoDisponible =
      'El servicio no está disponible en este momento. Inténtalo de nuevo.';
  static const String respuestaInvalida =
      'No pudimos interpretar la respuesta del servidor.';
  static const String generic =
      'No pudimos completar la acción. Inténtalo de nuevo.';
  static const String loadError =
      'No pudimos cargar tu historial. Revisa tu conexión e inténtalo de nuevo.';
  static const String detailError =
      'No pudimos cargar el detalle. Inténtalo de nuevo.';
  static const String missingId =
      'No pudimos identificar el outfit. Vuelve a cargar tu historial.';
  static const String saveUsageError =
      'No pudimos registrar el uso. Tu historial sigue igual.';
  static const String savePlanError =
      'No pudimos guardar la planificación. Tu historial sigue igual.';
  static const String fechaInvalida = 'Elige una fecha válida.';
  static const String fechaFutura = 'No puedes registrar un uso en el futuro.';
  static const String planNoFuturo =
      'La planificación debe ser una fecha futura.';
  static const String duplicado =
      'Este outfit ya tiene un uso registrado para esa fecha.';
  static const String usoExito =
      'Uso registrado. Tus estadísticas se actualizaron.';
  static const String usoCorregido =
      'Fecha corregida. Tus estadísticas se recalcularon.';
  static const String usoDeshecho =
      'Uso deshecho. Tus estadísticas se recalcularon.';
  static const String planExito = 'Planificado. No cuenta como uso.';
  static const String planMovido = 'Planificación movida.';
  static const String planCancelado =
      'Planificación cancelada. Tu outfit sigue guardado.';
  static const String conjuntoIncompleto =
      'No se puede marcar usado un conjunto incompleto.';
}
