import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/repeticion_umbral.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Adaptador directo de M6 contra Supabase (contrato v6 §1, RF-601…612).
///
/// Esquema verificado en `information_schema`: `garments(photo_path,
/// nombre_etiqueta, subcategoria)`, `saved_outfits(criterios, sugerencias,
/// created_at)`, `saved_outfit_items(rol, posicion, garment_id)`,
/// `outfit_usage_events(fecha_uso, firma_prendas, garment_ids, metadatos,
/// creado_en)` y `outfit_plans(fecha, ..., metadatos, creado_en)`.
///
/// Las miniaturas se entregan como **IDs de prenda**: el `HistorialViewModel`
/// las resuelve con el mismo mecanismo de URL firmada que P20/GarmentService.
///
/// Los INSERT incluyen `user_id` leído de la sesión del SDK porque las políticas
/// RLS exigen `auth.uid() = user_id`. Ese UID nunca viene de un parámetro de la
/// interfaz ni se envía en las consultas de lectura.
/// TASK-085: la columna real de `saved_outfits` es `created_at` (snake_case),
/// no `createdAt`. Se conserva la forma camel solo como compatibilidad de
/// lectura. Función pura y verificable sin cliente de Supabase.
String fechaCreacionDeFila(Map<String, dynamic> fila) {
  for (final clave in <String>['fechaCreacion', 'created_at', 'createdAt']) {
    final valor = fila[clave];
    if (valor is String && valor.trim().isNotEmpty) {
      return valor.trim();
    }
  }
  return '';
}

class SupabaseHistoryRemote implements HistoryRemote {
  SupabaseHistoryRemote({SupabaseClient? client, this.signedUrlResolver})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  /// TASK-085: se inyecta el MISMO puerto de Storage que usa el armario para
  /// resolver miniaturas reales. Nunca se devuelve `photo_path` a la interfaz.
  final Future<String> Function(String path, int expiresInSeconds)?
  signedUrlResolver;

  static const String bucket = 'garment-photos';
  static const int signedUrlTtlSeconds = 3600;

  static const String outfitsTable = 'saved_outfits';
  static const String itemsTable = 'saved_outfit_items';
  static const String usosTable = 'outfit_usage_events';
  static const String planesTable = 'outfit_plans';
  static const String garmentsTable = 'garments';
  static const String profilesTable = 'profiles';

  /// Columnas reales de `garments` necesarias para miniaturas y subtipos.
  static const String garmentColumns =
      'id, photo_path, nombre_etiqueta, subcategoria';

  /// TASK-131: tope documentado del listado de historial. Se ordena por
  /// `created_at` descendente y se limita para acotar el egress de PostgREST;
  /// el detalle de cualquier outfit sigue accesible por su ID.
  static const int limiteListadoHistorial = 100;

  // Columnas mínimas por consulta: solo las que se leen después en la UI.
  static const String _outfitDetalleColumns =
      'id, criterios, sugerencias, created_at';
  static const String _itemColumns = 'id, garment_id, rol, posicion';
  static const String _usoColumns =
      'id, outfit_id, fecha_uso, firma_prendas, garment_ids, creado_en';
  static const String _planColumns = 'id, outfit_id, fecha, creado_en';

  /// UID de la sesión vigente del SDK oficial. Nunca se acepta uno de la UI.
  String? _sessionUid() {
    try {
      return _client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  static Object? _campo(
    Map<String, dynamic> fila,
    String clave, [
    String? alias,
  ]) {
    if (fila.containsKey(clave)) {
      return fila[clave];
    }
    if (alias != null && fila.containsKey(alias)) {
      return fila[alias];
    }
    final snake = clave.replaceAllMapped(
      RegExp(r'[A-Z]'),
      (m) => '_${m.group(0)!.toLowerCase()}',
    );
    return fila[snake];
  }

  static String _texto(
    Map<String, dynamic> fila,
    String clave, [
    String? alias,
  ]) {
    final valor = _campo(fila, clave, alias);
    return valor is String ? valor.trim() : '';
  }

  static List<String> _lista(Map<String, dynamic> fila, String clave) {
    final valor = _campo(fila, clave);
    if (valor is List) {
      return valor.whereType<String>().toList(growable: false);
    }
    return const <String>[];
  }

  static Map<String, dynamic> _mapa(Object? valor) =>
      valor is Map ? Map<String, dynamic>.from(valor) : <String, dynamic>{};

  /// Rutas privadas leídas de `garments.photo_path`; jamás se entregan a la UI.
  static Map<String, String> _fotosPorId(List<Map<String, dynamic>> prendas) =>
      <String, String>{
        for (final fila in prendas)
          if (_texto(fila, 'id').isNotEmpty &&
              _texto(fila, 'photo_path').isNotEmpty)
            _texto(fila, 'id'): _texto(fila, 'photo_path'),
      };

  Future<String> _urlFirmada(String path) {
    final resolver = signedUrlResolver;
    if (resolver != null) {
      return resolver(path, signedUrlTtlSeconds);
    }
    return _client.storage
        .from(bucket)
        .createSignedUrl(path, signedUrlTtlSeconds);
  }

  /// Resuelve miniaturas reales con el puerto de Storage inyectado. Un objeto
  /// ausente no invalida el resto del historial: esa miniatura se omite.
  Future<Map<String, String>> _urlsPara(
    Iterable<String> ids,
    Map<String, String> fotosPorId,
  ) async {
    final resultado = <String, String>{};
    for (final id in ids.toSet()) {
      final path = fotosPorId[id];
      if (path == null || path.isEmpty) {
        continue;
      }
      try {
        resultado[id] = await _urlFirmada(path);
      } catch (_) {
        // Sin URL firmada no se inventa ninguna foto.
      }
    }
    return Map<String, String>.unmodifiable(resultado);
  }

  Future<List<Map<String, dynamic>>> _filas(
    String tabla, {
    String columnas = '*',
    String? orden,
    int? limite,
  }) async {
    if (orden != null && limite != null) {
      return await _client
          .from(tabla)
          .select(columnas)
          .order(orden, ascending: false)
          .limit(limite);
    }
    if (orden != null) {
      return await _client
          .from(tabla)
          .select(columnas)
          .order(orden, ascending: false);
    }
    if (limite != null) {
      return await _client.from(tabla).select(columnas).limit(limite);
    }
    return await _client.from(tabla).select(columnas);
  }

  Future<Map<String, String>> _subtipos() async {
    final filas = await _filas(garmentsTable, columnas: garmentColumns);
    return <String, String>{
      for (final fila in filas)
        _texto(fila, 'id'): _texto(fila, 'subcategoria'),
    };
  }

  Never _fallo(Object error, String porDefecto) {
    if (error is AuthException || error.toString().contains('401')) {
      throw const HistoryServiceException(
        HistoryMessages.sesionVencida,
        sesionVencida: true,
      );
    }
    throw HistoryServiceException(porDefecto);
  }

  @override
  Future<Object?> fetchOutfits() async {
    try {
      final outfits = await _filas(
        outfitsTable,
        orden: 'created_at',
        limite: limiteListadoHistorial,
      );
      if (outfits.isEmpty) {
        return <Map<String, dynamic>>[];
      }
      final items = await _filas(itemsTable);
      final usos = await _filas(usosTable, orden: 'fecha_uso');
      final planes = await _filas(planesTable, orden: 'fecha');
      // Fotos y nombres NO se leen de columnas inexistentes: solo IDs reales.
      final prendas = await _filas(garmentsTable, columnas: garmentColumns);
      final prendasValidas = <String>{
        for (final fila in prendas) _texto(fila, 'id'),
      }..remove('');
      final fotosPorId = _fotosPorId(prendas);

      final itemsPorOutfit = <String, List<Map<String, dynamic>>>{};
      for (final fila in items) {
        final id = _texto(fila, 'outfitId');
        (itemsPorOutfit[id] ??= <Map<String, dynamic>>[]).add(fila);
      }
      final usosPorOutfit = <String, List<Map<String, dynamic>>>{};
      for (final fila in usos) {
        final id = _texto(fila, 'outfitId');
        (usosPorOutfit[id] ??= <Map<String, dynamic>>[]).add(fila);
      }
      final planesPorOutfit = <String, List<String>>{};
      for (final fila in planes) {
        final id = _texto(fila, 'outfitId');
        final fecha = _texto(fila, 'fecha');
        if (fecha.isNotEmpty) {
          (planesPorOutfit[id] ??= <String>[]).add(fecha);
        }
      }
      // URLs firmadas reales, resueltas una sola vez con el puerto de Storage.
      final idsConMiniatura = <String>{
        for (final lista in itemsPorOutfit.values)
          for (final item in lista) _texto(item, 'garmentId'),
      }..remove('');
      final urlsMiniatura = await _urlsPara(idsConMiniatura, fotosPorId);

      return outfits
          .map((fila) {
            final id = _texto(fila, 'id');
            final criterios = _mapa(_campo(fila, 'criterios'));
            final eventos =
                (usosPorOutfit[id] ?? const <Map<String, dynamic>>[])
                    .map(
                      (uso) => <String, dynamic>{
                        'id': _texto(uso, 'id'),
                        'outfitId': id,
                        'fechaUso': _texto(uso, 'fechaUso'),
                        'firmaPrendas': _texto(uso, 'firmaPrendas'),
                        'garmentIds': _lista(uso, 'garmentIds'),
                        'creadoEn': _texto(uso, 'creadoEn', 'createdAt'),
                      },
                    )
                    .toList(growable: false);
            final miniaturas = <String>[];
            for (final item
                in itemsPorOutfit[id] ?? const <Map<String, dynamic>>[]) {
              final garmentId = _texto(item, 'garmentId');
              if (prendasValidas.contains(garmentId) &&
                  !miniaturas.contains(garmentId)) {
                // ID, no URL: el VM resuelve la URL firmada como en P20.
                miniaturas.add(garmentId);
              }
            }
            final fechasUsos =
                eventos
                    .map((evento) => evento['fechaUso'] as String)
                    .where((fecha) => fecha.isNotEmpty)
                    .toList()
                  ..sort();
            final estado = planesPorOutfit[id]?.isNotEmpty ?? false
                ? 'planificado'
                : fechasUsos.isNotEmpty
                ? 'usado'
                : 'guardado';
            return <String, dynamic>{
              'id': id,
              'fechaCreacion': fechaCreacionDeFila(fila),
              'ocasion': _texto(criterios, 'ocasion'),
              'clima': _texto(criterios, 'clima'),
              'estado': estado,
              'planes': planesPorOutfit[id] ?? const <String>[],
              'ultimoUso': fechasUsos.isEmpty ? null : fechasUsos.last,
              'eventos': eventos,
              'miniaturaIds': miniaturas,
              // Solo URLs firmadas: nunca la ruta privada de Storage.
              'miniaturaUrls': <String, String>{
                for (final garmentId in miniaturas)
                  if (urlsMiniatura.containsKey(garmentId))
                    garmentId: urlsMiniatura[garmentId]!,
              },
              'resumen': _texto(fila, 'resumen'),
            };
          })
          .toList(growable: false);
    } on HistoryServiceException {
      rethrow;
    } catch (error) {
      _fallo(error, HistoryMessages.loadError);
    }
  }

  @override
  Future<Object?> fetchDetail(String outfitId) async {
    try {
      final filas = await _client
          .from(outfitsTable)
          .select(_outfitDetalleColumns)
          .eq('id', outfitId)
          .limit(1);
      if (filas.isEmpty) {
        return null;
      }
      final fila = filas.first;
      final items = await _client
          .from(itemsTable)
          .select(_itemColumns)
          .eq('outfit_id', outfitId);
      final usos = await _client
          .from(usosTable)
          .select(_usoColumns)
          .eq('outfit_id', outfitId)
          .order('fecha_uso', ascending: false);
      final planes = await _client
          .from(planesTable)
          .select(_planColumns)
          .eq('outfit_id', outfitId)
          .order('fecha', ascending: false);
      final subtipos = await _subtipos();
      // Igual que en el listado: el detalle resuelve fotos reales con el mismo
      // puerto de Storage y no entrega rutas privadas a la interfaz.
      final fotosPorId = _fotosPorId(
        await _filas(garmentsTable, columnas: garmentColumns),
      );
      final urlsFotos = await _urlsPara(
        items.map((item) => _texto(item, 'garmentId')),
        fotosPorId,
      );

      return <String, dynamic>{
        'id': _texto(fila, 'id'),
        'fechaCreacion': fechaCreacionDeFila(fila),
        'fotoUrls': urlsFotos,
        'criterios': _mapa(_campo(fila, 'criterios')),
        // Instantánea intacta: no se relee el perfil ni se recalcula el
        // maquillaje (RF-507/RF-612).
        'sugerencias': _mapa(_campo(fila, 'sugerencias')),
        'items': items
            .map(
              (item) => <String, dynamic>{
                'id': _texto(item, 'id'),
                'garmentId': _texto(item, 'garmentId'),
                'rol': _texto(item, 'rol'),
                'posicion': _campo(item, 'posicion') is num
                    ? (_campo(item, 'posicion') as num).toInt()
                    : 0,
                // `saved_outfit_items` no tiene `subtipo`: se deriva de la
                // prenda real por ID, sin inventar valores.
                'subtipo': subtipos[_texto(item, 'garmentId')] ?? '',
              },
            )
            .toList(growable: false),
        'fechas': <String, dynamic>{
          'planes': planes
              .map((plan) => _texto(plan, 'fecha'))
              .where((fecha) => fecha.isNotEmpty)
              .toList(growable: false),
          'usos': usos
              .map(
                (uso) => <String, dynamic>{
                  'id': _texto(uso, 'id'),
                  'outfitId': outfitId,
                  'fechaUso': _texto(uso, 'fechaUso'),
                  'firmaPrendas': _texto(uso, 'firmaPrendas'),
                  'garmentIds': _lista(uso, 'garmentIds'),
                  'creadoEn': _texto(uso, 'creadoEn', 'createdAt'),
                },
              )
              .toList(growable: false),
        },
        'explicacion': _texto(
          _mapa(_campo(fila, 'sugerencias')),
          'explicacion',
        ),
      };
    } on HistoryServiceException {
      rethrow;
    } catch (error) {
      _fallo(error, HistoryMessages.detailError);
    }
  }

  @override
  Future<Object?> createUsage({
    required String outfitId,
    required String fechaUso,
    required String solicitudId,
    required String hoy,
    String? firmaPrendas,
    List<String> garmentIds = const <String>[],
  }) async {
    try {
      final uid = _sessionUid();
      if (uid == null || uid.isEmpty) {
        throw const HistoryServiceException(HistoryMessages.noSession);
      }
      // Idempotencia (RF-604): la clave vive en metadatos->>'solicitudId' y
      // hay UNIQUE (user_id, outfit_id, fecha_uso). Se comprueban las dos vías.
      Map<String, dynamic>? previo;
      final porSolicitud = await _client
          .from(usosTable)
          .select(_usoColumns)
          .eq('metadatos->>solicitudId', solicitudId)
          .limit(1);
      if (porSolicitud.isNotEmpty) {
        previo = porSolicitud.first;
      } else {
        final mismoDia = await _client
            .from(usosTable)
            .select(_usoColumns)
            .eq('outfit_id', outfitId)
            .eq('fecha_uso', fechaUso)
            .limit(1);
        if (mismoDia.isNotEmpty) {
          previo = mismoDia.first;
        }
      }
      if (previo != null) {
        return <String, dynamic>{
          'data': <String, dynamic>{
            'duplicado': true,
            'evento': _eventoJson(previo, outfitId),
          },
        };
      }
      final insertados = await _client
          .from(usosTable)
          .insert(<String, dynamic>{
            'user_id': uid,
            'outfit_id': outfitId,
            'fecha_uso': fechaUso,
            'metadatos': <String, dynamic>{'solicitudId': solicitudId},
            if (firmaPrendas != null && firmaPrendas.isNotEmpty)
              'firma_prendas': firmaPrendas,
            if (garmentIds.isNotEmpty) 'garment_ids': garmentIds,
          })
          .select(_usoColumns);
      if (insertados.isEmpty) {
        throw const HistoryServiceException(HistoryMessages.saveUsageError);
      }
      return <String, dynamic>{
        'data': <String, dynamic>{
          'duplicado': false,
          'evento': _eventoJson(insertados.first, outfitId),
        },
      };
    } on HistoryServiceException {
      rethrow;
    } catch (error) {
      _fallo(error, HistoryMessages.saveUsageError);
    }
  }

  static Map<String, dynamic> _eventoJson(
    Map<String, dynamic> fila,
    String outfitId,
  ) => <String, dynamic>{
    'id': _texto(fila, 'id'),
    'outfitId': _texto(fila, 'outfitId').isEmpty
        ? outfitId
        : _texto(fila, 'outfitId'),
    'fechaUso': _texto(fila, 'fechaUso'),
    'firmaPrendas': _texto(fila, 'firmaPrendas'),
    'garmentIds': _lista(fila, 'garmentIds'),
    'creadoEn': _texto(fila, 'creadoEn', 'createdAt'),
  };

  @override
  Future<Object?> updateUsage({
    required String eventoId,
    required String fechaUso,
    required String hoy,
  }) async {
    try {
      final actualizados = await _client
          .from(usosTable)
          .update(<String, dynamic>{'fecha_uso': fechaUso})
          .eq('id', eventoId)
          .select(_usoColumns);
      if (actualizados.isEmpty) {
        throw const HistoryServiceException(HistoryMessages.saveUsageError);
      }
      return <String, dynamic>{
        'evento': _eventoJson(
          actualizados.first,
          _texto(actualizados.first, 'outfitId'),
        ),
      };
    } on HistoryServiceException {
      rethrow;
    } catch (error) {
      _fallo(error, HistoryMessages.saveUsageError);
    }
  }

  @override
  Future<void> deleteUsage(String eventoId) async {
    try {
      await _client.from(usosTable).delete().eq('id', eventoId);
    } catch (error) {
      _fallo(error, HistoryMessages.saveUsageError);
    }
  }

  @override
  Future<Object?> fetchRepetition({
    required String outfitId,
    required String firma,
  }) async {
    try {
      final usos = await _client
          .from(usosTable)
          .select('fecha_uso')
          .eq('outfit_id', outfitId)
          .order('fecha_uso', ascending: false)
          .limit(1);
      final perfiles = await _client
          .from(profilesTable)
          .select('repeticion_umbral_dias')
          .limit(1);
      final umbralCrudo = perfiles.isEmpty
          ? null
          : _campo(perfiles.first, 'repeticionUmbralDias');
      final umbral = umbralCrudo is num
          ? umbralCrudo.toInt()
          : UmbralRepeticion.predeterminado;
      final ultimo = usos.isEmpty ? null : _texto(usos.first, 'fechaUso');
      return <String, dynamic>{
        'ultimoUso': ultimo,
        // Solo hay aviso si existe un uso confirmado; los planes no cuentan.
        'avisar': ultimo != null,
        'umbralDias': UmbralRepeticion.esValido(umbral)
            ? umbral
            : UmbralRepeticion.predeterminado,
      };
    } on HistoryServiceException {
      rethrow;
    } catch (error) {
      _fallo(error, HistoryMessages.generic);
    }
  }

  @override
  Future<Object?> fetchPlans() async {
    try {
      final planes = await _filas(planesTable, orden: 'fecha');
      return planes
          .map(
            (plan) => <String, dynamic>{
              'id': _texto(plan, 'id'),
              'outfitId': _texto(plan, 'outfitId'),
              'fecha': _texto(plan, 'fecha'),
              'creadoEn': _texto(plan, 'creadoEn', 'createdAt'),
            },
          )
          .toList(growable: false);
    } on HistoryServiceException {
      rethrow;
    } catch (error) {
      _fallo(error, HistoryMessages.loadError);
    }
  }

  @override
  Future<Object?> createPlan({
    required String outfitId,
    required String fecha,
    required String hoy,
  }) async {
    try {
      final uid = _sessionUid();
      if (uid == null || uid.isEmpty) {
        throw const HistoryServiceException(HistoryMessages.noSession);
      }
      final insertados = await _client
          .from(planesTable)
          .insert(<String, dynamic>{
            'user_id': uid,
            'outfit_id': outfitId,
            'fecha': fecha,
          })
          .select('id, creado_en');
      if (insertados.isEmpty) {
        throw const HistoryServiceException(HistoryMessages.savePlanError);
      }
      return <String, dynamic>{
        'plan': <String, dynamic>{
          'id': _texto(insertados.first, 'id'),
          'outfitId': outfitId,
          'fecha': fecha,
          'creadoEn': _texto(insertados.first, 'creadoEn', 'createdAt'),
        },
      };
    } on HistoryServiceException {
      rethrow;
    } catch (error) {
      _fallo(error, HistoryMessages.savePlanError);
    }
  }

  @override
  Future<Object?> updatePlan({
    required String planId,
    required String fecha,
    required String hoy,
  }) async {
    try {
      final actualizados = await _client
          .from(planesTable)
          .update(<String, dynamic>{'fecha': fecha})
          .eq('id', planId)
          .select('outfit_id, creado_en');
      if (actualizados.isEmpty) {
        throw const HistoryServiceException(HistoryMessages.savePlanError);
      }
      return <String, dynamic>{
        'plan': <String, dynamic>{
          'id': planId,
          'outfitId': _texto(actualizados.first, 'outfitId'),
          'fecha': fecha,
          'creadoEn': _texto(actualizados.first, 'creadoEn', 'createdAt'),
        },
      };
    } on HistoryServiceException {
      rethrow;
    } catch (error) {
      _fallo(error, HistoryMessages.savePlanError);
    }
  }

  @override
  Future<void> deletePlan(String planId) async {
    try {
      await _client.from(planesTable).delete().eq('id', planId);
    } catch (error) {
      _fallo(error, HistoryMessages.savePlanError);
    }
  }
}
