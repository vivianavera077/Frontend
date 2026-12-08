import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:stylemate/core/config/api_config_service.dart';
import 'package:stylemate/core/config/app_config.dart';
import 'package:stylemate/core/config/supabase_bootstrap.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Puerto de bajo nivel sobre PostgREST. Permite probar el servicio con un
/// fake sin red, igual que `GarmentRemote` en M2.
abstract class SavedOutfitRemote {
  /// INSERT en `saved_outfits` con el UID de sesión; devuelve la fila creada.
  Future<Map<String, dynamic>> insertOutfit({
    required String uid,
    required String? fechaSeleccionada,
    required Map<String, Object?> criterios,
    required Map<String, Object?> sugerencias,
  });

  /// INSERT en lote de `saved_outfit_items` referenciando el outfit creado.
  Future<void> insertItems({
    required String outfitId,
    required List<Map<String, Object?>> items,
  });

  /// SELECT con los ítems embebidos, filtrado por el UID de sesión.
  Future<List<Map<String, dynamic>>> selectMine(String uid);

  /// DELETE del outfit propio (RLS impide borrar el de otra cuenta).
  Future<void> deleteOutfit({required String id, required String uid});
}

/// Adaptador real: usa la sesión vigente del SDK, sin tokens ni claves.
class SupabaseSavedOutfitRemote implements SavedOutfitRemote {
  SupabaseSavedOutfitRemote({SupabaseClient? client})
    : _injectedClient = client;

  static const String outfitsTable = 'saved_outfits';
  static const String itemsTable = 'saved_outfit_items';

  /// Tope de outfits por listado: evita traer todo el historial de golpe.
  static const int limiteListadoOutfits = 100;

  final SupabaseClient? _injectedClient;

  SupabaseClient get _client {
    final injected = _injectedClient;
    if (injected != null) {
      return injected;
    }
    if (!SupabaseBootstrap.canUseAuth) {
      throw const SavedOutfitServiceException(SavedOutfitMessages.unavailable);
    }
    return Supabase.instance.client;
  }

  @override
  Future<Map<String, dynamic>> insertOutfit({
    required String uid,
    required String? fechaSeleccionada,
    required Map<String, Object?> criterios,
    required Map<String, Object?> sugerencias,
  }) async {
    final fila = await _client
        .from(outfitsTable)
        .insert(<String, Object?>{
          'user_id': uid,
          'fecha_seleccionada': fechaSeleccionada,
          'criterios': criterios,
          'sugerencias': sugerencias,
        })
        // TASK-131: solo se consume el ID generado para las FKs de los ítems.
        .select('id')
        .single();
    return Map<String, dynamic>.from(fila as Map);
  }

  @override
  Future<void> insertItems({
    required String outfitId,
    required List<Map<String, Object?>> items,
  }) async {
    await _client.from(itemsTable).insert(items);
  }

  @override
  Future<List<Map<String, dynamic>>> selectMine(String uid) async {
    // Sintaxis PostgREST de recurso embebido: la relación se llama igual que
    // la tabla hija y el filtro/orden se aplica a la tabla padre.
    final filas = await _client
        .from(outfitsTable)
        // Solo las columnas que usa la interfaz, no `*`.
        .select(
          'id, fecha_seleccionada, criterios, sugerencias, created_at, '
          '$itemsTable(id, garment_id, rol, posicion)',
        )
        .eq('user_id', uid)
        .order('created_at', ascending: false)
        .limit(limiteListadoOutfits);
    return filas
        .map<Map<String, dynamic>>(
          (fila) => Map<String, dynamic>.from(fila as Map),
        )
        .toList(growable: false);
  }

  @override
  Future<void> deleteOutfit({required String id, required String uid}) async {
    await _client.from(outfitsTable).delete().eq('id', id).eq('user_id', uid);
  }
}

/// Respuesta atómica de `POST /api/v1/agent/apply`; no es una escritura.
class SavedOutfitApplication {
  const SavedOutfitApplication({
    required this.propuestaIds,
    required this.datos,
  });

  final List<String> propuestaIds;
  final Map<String, Object?> datos;
}

/// Servicio inyectable de guardados (RF-314). Nunca recibe fotos ni URLs.
abstract class SavedOutfitService {
  /// Guarda una propuesta con IDs reales de prendas y su rol.
  Future<void> save(
    String uid, {
    required String? fechaCivil,
    required Map<String, Object?> criterios,
    required Map<String, Object?> sugerencias,
    required List<ItemGuardado> items,
  });

  /// Lista solo los outfits de [uid], con sus ítems embebidos.
  Future<List<SavedOutfit>> listMine(String uid);

  /// Elimina un outfit propio. RLS y el filtro por UID protegen el resto.
  Future<void> remove(String id, String uid);
}

/// Capacidad opcional aditiva para `POST /agent/apply`, sin alterar SavedOutfitService.
abstract class SavedOutfitApplyService {
  Future<SavedOutfitApplication?> revalidarPropuesta({
    required List<String> propuestaIds,
    required Map<String, Object?> contexto,
  });
}

/// Capacidad opcional aditiva M6 sin romper implementaciones previas.
abstract class SavedOutfitUsageService {
  Future<ResultadoUso> marcarComoUsado({
    required String outfitId,
    required String fechaUso,
    required String solicitudId,
    required String hoy,
    List<String> garmentIds = const <String>[],
  });

  Future<EventoUso> corregirFechaUso({
    required String eventoId,
    required String fechaUso,
    required String hoy,
  });

  Future<void> deshacerUso(String eventoId);

  Future<Map<String, List<EventoUso>>?> cargarEventosUso();
}

/// Implementación por defecto sobre [SavedOutfitRemote].
class DefaultSavedOutfitService
    implements
        SavedOutfitService,
        SavedOutfitApplyService,
        SavedOutfitUsageService {
  DefaultSavedOutfitService({
    SavedOutfitRemote? remote,
    HistoryService? historyService,
    SavedOutfitApplyRemote? applyRemote,
  }) : _remote = remote ?? SupabaseSavedOutfitRemote(),
       _historyService = historyService ?? DefaultHistoryService(),
       _applyRemote = applyRemote ?? HttpSavedOutfitApplyRemote();

  final SavedOutfitRemote _remote;
  final HistoryService _historyService;
  final SavedOutfitApplyRemote _applyRemote;

  @override
  Future<void> save(
    String uid, {
    required String? fechaCivil,
    required Map<String, Object?> criterios,
    required Map<String, Object?> sugerencias,
    required List<ItemGuardado> items,
  }) async {
    if (uid.isEmpty) {
      throw const SavedOutfitServiceException(SavedOutfitMessages.noSession);
    }
    if (items.isEmpty) {
      throw const SavedOutfitServiceException(SavedOutfitMessages.sinPrendas);
    }
    final fecha = fechaCivil?.trim();
    try {
      // Primero el padre: necesitamos su ID para las FKs de los ítems.
      final fila = await _remote.insertOutfit(
        uid: uid,
        fechaSeleccionada: (fecha == null || fecha.isEmpty) ? null : fecha,
        criterios: criterios,
        sugerencias: sugerencias,
      );
      final outfitId = fila['id'] as String? ?? '';
      if (outfitId.isEmpty) {
        throw const SavedOutfitServiceException(SavedOutfitMessages.saveError);
      }
      await _remote.insertItems(
        outfitId: outfitId,
        items: [for (final prenda in items) prenda.toInsertMap(outfitId)],
      );
    } on SavedOutfitServiceException {
      rethrow;
    } catch (error) {
      throw SavedOutfitServiceException(
        mapSavedOutfitError(error, fallback: SavedOutfitMessages.saveError),
      );
    }
  }

  @override
  Future<List<SavedOutfit>> listMine(String uid) async {
    if (uid.isEmpty) {
      throw const SavedOutfitServiceException(SavedOutfitMessages.noSession);
    }
    try {
      final filas = await _remote.selectMine(uid);
      return filas.map(SavedOutfit.fromMap).toList(growable: false);
    } on SavedOutfitServiceException {
      rethrow;
    } catch (error) {
      throw SavedOutfitServiceException(
        mapSavedOutfitError(
          error,
          fallback: SavedOutfitMessages.loadError,
          accion: 'cargar tus guardados',
        ),
      );
    }
  }

  @override
  Future<SavedOutfitApplication?> revalidarPropuesta({
    required List<String> propuestaIds,
    required Map<String, Object?> contexto,
  }) => _applyRemote.apply(propuestaIds: propuestaIds, contexto: contexto);

  @override
  Future<ResultadoUso> marcarComoUsado({
    required String outfitId,
    required String fechaUso,
    required String solicitudId,
    required String hoy,
    List<String> garmentIds = const <String>[],
  }) => _historyService.marcarComoUsado(
    outfitId: outfitId,
    fechaUso: fechaUso,
    solicitudId: solicitudId,
    hoy: hoy,
    garmentIds: garmentIds,
  );

  @override
  Future<EventoUso> corregirFechaUso({
    required String eventoId,
    required String fechaUso,
    required String hoy,
  }) => _historyService.corregirFechaUso(
    eventoId: eventoId,
    fechaUso: fechaUso,
    hoy: hoy,
  );

  @override
  Future<void> deshacerUso(String eventoId) =>
      _historyService.deshacerUso(eventoId);

  @override
  Future<Map<String, List<EventoUso>>?> cargarEventosUso() async {
    try {
      final historial = await _historyService.cargarHistorial();
      return <String, List<EventoUso>>{
        for (final outfit in historial)
          outfit.id: List<EventoUso>.unmodifiable(outfit.eventos),
      };
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> remove(String id, String uid) async {
    if (uid.isEmpty) {
      throw const SavedOutfitServiceException(SavedOutfitMessages.noSession);
    }
    if (id.isEmpty) {
      throw const SavedOutfitServiceException(SavedOutfitMessages.missingId);
    }
    try {
      await _remote.deleteOutfit(id: id, uid: uid);
    } on SavedOutfitServiceException {
      rethrow;
    } catch (error) {
      throw SavedOutfitServiceException(
        mapSavedOutfitError(
          error,
          fallback: SavedOutfitMessages.removeError,
          accion: 'quitar el outfit',
        ),
      );
    }
  }
}

/// Puerto inyectable para `POST /api/v1/agent/apply`, sin escritura remota.
abstract class SavedOutfitApplyRemote {
  Future<SavedOutfitApplication?> apply({
    required List<String> propuestaIds,
    required Map<String, Object?> contexto,
  });
}

class HttpSavedOutfitApplyRemote implements SavedOutfitApplyRemote {
  HttpSavedOutfitApplyRemote({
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

  static const String applyPath = '/api/v1/agent/apply';
  static const Duration requestTimeout = Duration(seconds: 20);

  final http.Client _client;
  final String? _baseUrlFijo;
  final ApiBaseUrlProvider _apiBaseUrlProvider;
  final String? Function() _accessTokenProvider;

  String get baseUrl => _baseUrlFijo ?? _apiBaseUrlProvider.baseUrl;

  @override
  Future<SavedOutfitApplication?> apply({
    required List<String> propuestaIds,
    required Map<String, Object?> contexto,
  }) async {
    if (baseUrl.trim().isEmpty || propuestaIds.isEmpty) return null;
    final token = _accessTokenProvider();
    if (token == null || token.isEmpty) return null;
    try {
      final response = await _client
          .post(
            Uri.parse('$baseUrl$applyPath'),
            headers: <String, String>{
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(<String, Object?>{
              'propuestaIds': propuestaIds,
              'contexto': contexto,
            }),
          )
          .timeout(requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return null;
      final data = decoded['data'];
      if (data is! Map) return null;
      final datos = Map<String, Object?>.from(data);
      if (datos['usable'] != true || datos['revalidada'] != true) return null;
      final idsCrudos = datos['propuestaIds'];
      if (idsCrudos is! List) return null;
      final ids = idsCrudos
          .whereType<String>()
          .map((id) => id.trim())
          .where((id) => id.isNotEmpty)
          .toList(growable: false);
      if (ids.isEmpty || ids.length != idsCrudos.length) return null;
      if (ids.toSet().length != ids.length) return null;
      final faltantes = datos['faltantes'];
      final incompatibles = datos['incompatibles'];
      if (faltantes is List && faltantes.isNotEmpty) return null;
      if (incompatibles is List && incompatibles.isNotEmpty) return null;
      final efectos = datos['efectos'];
      if (efectos is Map) {
        if (efectos['outfitGuardado'] == true ||
            efectos['planCreado'] == true ||
            efectos['usoRegistrado'] == true) {
          return null;
        }
      }
      return SavedOutfitApplication(
        propuestaIds: List<String>.unmodifiable(ids),
        datos: Map<String, Object?>.unmodifiable(datos),
      );
    } catch (_) {
      // Backend no disponible, timeout, JWT o respuesta inválida: no se aplica.
      return null;
    }
  }
}

/// Error normalizado del servicio de guardados, con mensaje para la interfaz.
class SavedOutfitServiceException implements Exception {
  const SavedOutfitServiceException(this.message);

  final String message;

  @override
  String toString() => 'SavedOutfitServiceException: $message';
}

/// Textos en español, sin códigos HTTP ni detalles técnicos (TASK-018).
abstract final class SavedOutfitMessages {
  static const String noSession =
      'No hay una sesión activa. Vuelve a iniciar sesión.';
  static const String unavailable =
      'La conexión con Supabase todavía no está lista.';
  static const String sinPrendas =
      'Esta propuesta no tiene prendas para guardar. Genera otra.';
  static const String missingId =
      'No pudimos identificar el outfit. Vuelve a cargar tus guardados.';
  static const String saveError =
      'No pudimos guardar el outfit. Revisa tu conexión e inténtalo de nuevo.';
  static const String saveForbidden =
      'No tienes permiso para guardar en tu cuenta. Vuelve a iniciar sesión e '
      'inténtalo de nuevo.';
  static const String saveServer =
      'El servicio no está disponible ahora. Inténtalo de nuevo en unos '
      'minutos.';
  static const String saveNetwork =
      'Sin conexión: no pudimos guardar el outfit. Revisa tu conexión e '
      'inténtalo de nuevo.';
  static const String loadError =
      'No pudimos cargar tus outfits guardados. Revisa tu conexión e inténtalo '
      'de nuevo.';
  static const String removeError =
      'No pudimos quitar el outfit. Tus guardados siguen donde estaban.';
}

/// Convierte un fallo real en un mensaje comprensible y accionable, sin
/// exponer códigos HTTP. [accion] evita decir «guardar» en un fallo de carga.
String mapSavedOutfitError(
  Object error, {
  required String fallback,
  String accion = 'guardar el outfit',
}) {
  final status = int.tryParse(
    error is StorageException ? error.statusCode ?? '' : '',
  );
  if (status == 401 || status == 403) {
    return 'No tienes permiso para $accion en tu cuenta. Vuelve a iniciar '
        'sesión e inténtalo de nuevo.';
  }
  if (status != null && status >= 500) {
    return 'El servicio no está disponible ahora. Inténtalo de nuevo en unos '
        'minutos.';
  }
  final texto = error.toString().toLowerCase();
  if (texto.contains('socket') ||
      texto.contains('network') ||
      texto.contains('failed to fetch') ||
      texto.contains('connection') ||
      texto.contains('timeout') ||
      texto.contains('timed out')) {
    return 'Sin conexión: no pudimos $accion. Revisa tu conexión e inténtalo '
        'de nuevo.';
  }
  return fallback;
}
