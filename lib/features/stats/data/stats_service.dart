import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:stylemate/core/config/api_config_service.dart';
import 'package:stylemate/core/config/app_config.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/stats/models/stats_models.dart';

/// Puerto inyectable del M7 (contrato v4 §2/§4).
///
/// Solo viaja la ventana civil (`desde`, `hasta`, `hoy`). La identidad nunca se
/// envía: el backend la obtiene del JWT verificado y aplica RLS.
abstract class StatsRemote {
  Future<Object?> fetchStats({
    required String desde,
    required String hasta,
    required String hoy,
  });
}

/// Adaptador HTTP real de `GET /api/v1/stats` con el JWT de la sesión vigente
/// del SDK oficial. Sigue el patrón de `HttpHistoryRemote`: sin `user_id`, sin
/// credenciales privilegiadas y sin detalles técnicos en los errores visibles.
class HttpStatsRemote implements StatsRemote {
  HttpStatsRemote({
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

  static const String statsPath = '/api/v1/stats';
  static const Duration requestTimeout = Duration(seconds: 20);

  final http.Client _client;
  final String? _baseUrlFijo;
  final ApiBaseUrlProvider _apiBaseUrlProvider;
  final String? Function() _accessTokenProvider;

  /// URL efectiva: la de pruebas o la guardada en Perfil.
  String get baseUrl => _baseUrlFijo ?? _apiBaseUrlProvider.baseUrl;

  Future<http.Response> _send(
    String path, {
    required Map<String, String> query,
  }) async {
    final token = _accessTokenProvider();
    if (token == null || token.isEmpty) {
      throw const StatsServiceException(StatsMessages.noSession);
    }
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    final headers = <String, String>{
      'Authorization': 'Bearer $token',
      'Accept': 'application/json',
    };
    try {
      final request = http.Request('GET', uri)..headers.addAll(headers);
      final respuesta = await _client.send(request).timeout(requestTimeout);
      return await http.Response.fromStream(respuesta);
    } on TimeoutException {
      throw const StatsServiceException(StatsMessages.servidorNoAlcanzado);
    } on SocketException {
      throw const StatsServiceException(StatsMessages.servidorNoAlcanzado);
    } on http.ClientException {
      throw const StatsServiceException(StatsMessages.servidorNoAlcanzado);
    } on StatsServiceException {
      rethrow;
    } catch (_) {
      throw const StatsServiceException(StatsMessages.generic);
    }
  }

  Object? _decode(http.Response response) {
    // Una sesión vencida se tipifica para que la vista retire las cifras
    // cacheadas de la identidad anterior (RF-711); nunca se detalla el estado.
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const StatsServiceException(
        StatsMessages.sesionVencida,
        sesionVencida: true,
      );
    }
    if (response.statusCode >= 500) {
      throw const StatsServiceException(StatsMessages.servidorNoDisponible);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const StatsServiceException(StatsMessages.generic);
    }
    // Un 200/204 sin cuerpo no es un error de transporte: se informa de forma
    // concreta, sin códigos ni rutas.
    if (response.body.trim().isEmpty) {
      throw const StatsServiceException(StatsMessages.respuestaInvalida);
    }
    try {
      return jsonDecode(response.body);
    } catch (_) {
      throw const StatsServiceException(StatsMessages.respuestaInvalida);
    }
  }

  @override
  Future<Object?> fetchStats({
    required String desde,
    required String hasta,
    required String hoy,
  }) => _send(
    statsPath,
    query: <String, String>{'desde': desde, 'hasta': hasta, 'hoy': hoy},
  ).then(_decode);
}

/// Servicio inyectable del M7. Devuelve modelos inmutables; no calcula ni
/// corrige agregados en el cliente (contrato v4 §4).
abstract class StatsService {
  Future<StatsSnapshot> cargar({
    required String desde,
    required String hasta,
    required String hoy,
  });
}

/// Snapshot veraz con los campos M6/M7 aditivos del contrato TASK-094.
/// No se recalculan cifras; `null` indica que el backend no los proporcionó.
class StyleMateStatsSnapshot extends StatsSnapshot {
  const StyleMateStatsSnapshot({
    required super.totales,
    required super.usosPorPrenda,
    required super.menosUsadas,
    required super.categorias,
    required super.coloresRegistrados,
    required super.coloresUsados,
    required super.estilos,
    required super.ocasiones,
    required super.periodo,
    required super.inventarioIndependienteDelPeriodo,
    required super.estado,
    required super.actualizadoEn,
    this.outfitsGuardadosRelevantes,
    this.planificados,
    this.outfitsPlanificadosDistintos,
    this.sinUsar,
    this.eventos,
  });

  factory StyleMateStatsSnapshot.fromJson(Object? decoded) {
    final base = StatsSnapshot.fromJson(decoded);
    final raiz = _raizDatos(decoded);
    final totales = _mapa(raiz['totales']) ?? const <String, dynamic>{};
    return StyleMateStatsSnapshot(
      totales: base.totales,
      usosPorPrenda: base.usosPorPrenda,
      menosUsadas: base.menosUsadas,
      categorias: base.categorias,
      coloresRegistrados: base.coloresRegistrados,
      coloresUsados: base.coloresUsados,
      estilos: base.estilos,
      ocasiones: base.ocasiones,
      periodo: base.periodo,
      inventarioIndependienteDelPeriodo: base.inventarioIndependienteDelPeriodo,
      estado: base.estado,
      actualizadoEn: base.actualizadoEn,
      outfitsGuardadosRelevantes: _enteroNullable(
        totales['outfitsGuardadosRelevantes'],
      ),
      planificados: _enteroNullable(totales['planificados']),
      outfitsPlanificadosDistintos: _enteroNullable(
        totales['outfitsPlanificadosDistintos'],
      ),
      sinUsar: _enteroNullable(totales['sinUsar']),
      eventos: _enteroNullable(totales['eventosUso'] ?? totales['eventos']),
    );
  }

  final int? outfitsGuardadosRelevantes;
  final int? planificados;
  final int? outfitsPlanificadosDistintos;
  final int? sinUsar;
  final int? eventos;
}

Map<String, dynamic> _raizDatos(Object? decoded) {
  if (decoded is! Map) return const <String, dynamic>{};
  final data = decoded['data'];
  if (data is Map) return Map<String, dynamic>.from(data);
  return Map<String, dynamic>.from(decoded);
}

Map<String, dynamic>? _mapa(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : null;

int? _enteroNullable(Object? value) {
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse(value?.toString() ?? '');
}

class DefaultStatsService implements StatsService {
  DefaultStatsService({
    StatsRemote? remote,
    ApiBaseUrlProvider? apiBaseUrlProvider,
  }) : _remote =
           remote ?? HttpStatsRemote(apiBaseUrlProvider: apiBaseUrlProvider);

  final StatsRemote _remote;

  @override
  Future<StyleMateStatsSnapshot> cargar({
    required String desde,
    required String hasta,
    required String hoy,
  }) async {
    if (FechaCivil.desdeTexto(desde) == null ||
        FechaCivil.desdeTexto(hasta) == null ||
        FechaCivil.desdeTexto(hoy) == null) {
      throw const StatsServiceException(StatsMessages.fechaInvalida);
    }
    try {
      return StyleMateStatsSnapshot.fromJson(
        await _remote.fetchStats(desde: desde, hasta: hasta, hoy: hoy),
      );
    } on StatsServiceException {
      rethrow;
    } catch (_) {
      throw const StatsServiceException(StatsMessages.generic);
    }
  }
}

/// Error normalizado del M7: `message` ya es texto visible y seguro.
class StatsServiceException implements Exception {
  const StatsServiceException(this.message, {this.sesionVencida = false});

  final String message;
  final bool sesionVencida;

  @override
  String toString() => 'StatsServiceException: $message';
}

/// Textos acordados en TASK-059 §6, sin códigos HTTP, UUID, IP ni rutas.
abstract final class StatsMessages {
  static const String noSession =
      'No hay una sesión activa. Vuelve a iniciar sesión.';
  static const String servidorNoAlcanzado =
      'No se pudo alcanzar el servidor configurado. Verifica la dirección y '
      'que el backend esté encendido.';

  /// Alias conservado para pruebas y contratos anteriores.
  static const String connection = servidorNoAlcanzado;
  static const String servidorNoDisponible =
      'El servicio no está disponible en este momento. Inténtalo de nuevo.';
  static const String respuestaInvalida =
      'No pudimos interpretar la respuesta del servidor.';
  static const String generic =
      'No pudimos cargar tus estadísticas. Inténtalo de nuevo.';
  static const String sesionVencida =
      'Tu sesión terminó. Vuelve a iniciar sesión para ver tus estadísticas.';
  static const String fechaInvalida = 'Elige un periodo válido.';
}
