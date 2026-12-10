import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/stats/data/stats_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Adaptador directo de M7 contra Supabase (contrato v6 §1, RF-701…711).
///
/// Esquema verificado: `garments` no tiene `nombre` ni `color_hex`; el nombre
/// legible es `nombre_etiqueta` y el color es `color`/`color_dominante`. El hex
/// se toma del catálogo cerrado [ProfilePreferenceCatalog], nunca de una columna
/// inexistente. Solo los eventos confirmados alimentan las cifras; los planes
/// nunca cuentan y el inventario total es independiente del periodo.
///
/// TASK-186: `periodo.serieDiaria` desglosa por día civil los usos confirmados
/// (un evento repetido cuenta una vez por id) y los planes de `outfit_plans`.
/// Si la consulta de planes falla, la serie se entrega con planificados en cero.
class SupabaseStatsRemote implements StatsRemote {
  SupabaseStatsRemote({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const String _eventos = 'outfit_usage_events';
  static const String _planes = 'outfit_plans';
  static const String _outfits = 'saved_outfits';
  static const String _items = 'saved_outfit_items';
  static const String _garments = 'garments';
  static const String _garmentColumns =
      'id, categoria, color, color_dominante, nombre_etiqueta, subcategoria, activa';

  static Object? _campo(Map<String, dynamic> fila, String clave) {
    if (fila.containsKey(clave)) {
      return fila[clave];
    }
    final snake = clave.replaceAllMapped(
      RegExp(r'[A-Z]'),
      (m) => '_${m.group(0)!.toLowerCase()}',
    );
    return fila[snake];
  }

  static String _texto(Map<String, dynamic> fila, String clave) {
    final valor = _campo(fila, clave);
    return valor is String ? valor.trim() : '';
  }

  static List<String> _lista(Map<String, dynamic> fila, String clave) {
    final valor = _campo(fila, clave);
    if (valor is List) {
      return valor
          .whereType<String>()
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList(growable: false);
    }
    return const <String>[];
  }

  static Map<String, dynamic> _mapa(Object? valor) =>
      valor is Map ? Map<String, dynamic>.from(valor) : <String, dynamic>{};

  static String _nombre(Map<String, dynamic> prenda) =>
      _texto(prenda, 'nombreEtiqueta');

  /// Mismo criterio que Mi armario (RF-211): la lista consulta
  /// `garments.eq('activa', true)`, así que una prenda dada de baja no cuenta
  /// como actual aunque su fila y sus usos históricos sigan existiendo.
  static bool _vigente(Map<String, dynamic> prenda) =>
      _campo(prenda, 'activa') == true;

  static String _colorId(Map<String, dynamic> prenda) {
    final directo = _texto(prenda, 'color');
    return directo.isNotEmpty ? directo : _texto(prenda, 'colorDominante');
  }

  static String _hexDe(String id) {
    final swatch = ProfilePreferenceCatalog.colorSwatches[id];
    if (swatch == null) {
      return '';
    }
    return '#${(swatch.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  static String _nombreColor(String id) =>
      ProfilePreferenceCatalog.label(id, ProfilePreferenceCatalog.colorLabels);

  static List<Map<String, dynamic>> _series(
    Map<String, int> conteos,
    String clave,
  ) {
    final filas =
        conteos.entries
            .where((entrada) => entrada.key.isNotEmpty && entrada.value > 0)
            .map(
              (entrada) => <String, dynamic>{
                clave: entrada.key,
                'usos': entrada.value,
              },
            )
            .toList()
          ..sort((a, b) {
            final porValor = (b['usos'] as int).compareTo(a['usos'] as int);
            return porValor != 0
                ? porValor
                : (a[clave] as String).compareTo(b[clave] as String);
          });
    return List<Map<String, dynamic>>.unmodifiable(filas);
  }

  static List<Map<String, dynamic>> _seriesColores(Map<String, int> conteos) {
    final filas =
        conteos.entries
            .where((entrada) => entrada.key.isNotEmpty && entrada.value > 0)
            .map(
              (entrada) => <String, dynamic>{
                'color': _nombreColor(entrada.key),
                'hex': _hexDe(entrada.key),
                'prendas': entrada.value,
                'esEstampado': false,
              },
            )
            .toList()
          ..sort((a, b) {
            final porValor = (b['prendas'] as int).compareTo(
              a['prendas'] as int,
            );
            return porValor != 0
                ? porValor
                : (a['color'] as String).compareTo(b['color'] as String);
          });
    return List<Map<String, dynamic>>.unmodifiable(filas);
  }

  @override
  Future<Object?> fetchStats({
    required String desde,
    required String hasta,
    required String hoy,
  }) async {
    try {
      final eventos = await _client
          .from(_eventos)
          .select('id, outfit_id, garment_ids, fecha_uso')
          .gte('fecha_uso', desde)
          .lte('fecha_uso', hasta);
      // TASK-186: los planes del periodo solo alimentan la serie diaria. Si la
      // tabla no existe o la consulta falla (RLS, red, migración pendiente), la
      // pantalla sigue funcionando con planificados en cero: no se inventan
      // planes ni se rompe el resto de agregados.
      var planes = <Map<String, dynamic>>[];
      try {
        planes = await _client
            .from(_planes)
            .select('fecha')
            .gte('fecha', desde)
            .lte('fecha', hasta);
      } catch (_) {
        planes = <Map<String, dynamic>>[];
      }
      final prendas = await _client.from(_garments).select(_garmentColumns);
      final outfits = await _client.from(_outfits).select('id, criterios');
      final items = await _client.from(_items).select('outfit_id, garment_id');

      final criteriosPorOutfit = <String, Map<String, dynamic>>{
        for (final fila in outfits)
          _texto(fila, 'id'): _mapa(_campo(fila, 'criterios')),
      };
      final itemsPorOutfit = <String, List<Map<String, dynamic>>>{};
      for (final fila in items) {
        final id = _texto(fila, 'outfitId');
        (itemsPorOutfit[id] ??= <Map<String, dynamic>>[]).add(fila);
      }
      final prendasPorId = <String, Map<String, dynamic>>{
        for (final fila in prendas) _texto(fila, 'id'): fila,
      };

      final usosPorPrenda = <String, int>{};
      final prendasUsadas = <String>{};
      final categorias = <String, int>{};
      final coloresRegistrados = <String, int>{};
      final coloresUsados = <String, int>{};
      final estilos = <String, int>{};
      final ocasiones = <String, int>{};
      final outfitsUsados = <String>{};
      final inicio = FechaCivil.desdeTexto(desde);
      final fin = FechaCivil.desdeTexto(hasta);
      final numeroDias = inicio == null || fin == null
          ? null
          : fin.difference(inicio).inDays + 1;

      // TASK-186: un punto por día civil del periodo consultado, sin recortar
      // rangos largos. Los días sin actividad quedan con ceros explícitos y la
      // fecha se itera por componentes civiles (nunca por UTC).
      final puntosPorFecha = <String, Map<String, dynamic>>{};
      if (inicio != null && fin != null) {
        for (
          var dia = inicio;
          !dia.isAfter(fin);
          dia = DateTime(dia.year, dia.month, dia.day + 1)
        ) {
          final fecha = FechaCivil.aTexto(dia);
          puntosPorFecha[fecha] = <String, dynamic>{
            'fecha': fecha,
            'usos': 0,
            'planificados': 0,
          };
        }
      }
      // Un mismo evento repetido en la respuesta cuenta una sola vez por id.
      // Las filas sin id (contratos antiguos) se cuentan individualmente.
      final eventosVistos = <String>{};
      for (final evento in eventos) {
        final id = _texto(evento, 'id');
        if (id.isNotEmpty && !eventosVistos.add(id)) {
          continue;
        }
        final punto = puntosPorFecha[_texto(evento, 'fechaUso')];
        if (punto != null) {
          punto['usos'] = (punto['usos'] as int) + 1;
        }
      }
      for (final plan in planes) {
        final punto = puntosPorFecha[_texto(plan, 'fecha')];
        if (punto != null) {
          // RN-11: un plan nunca suma a los usos confirmados.
          punto['planificados'] = (punto['planificados'] as int) + 1;
        }
      }
      final serieDiaria = List<Map<String, dynamic>>.unmodifiable(
        puntosPorFecha.values,
      );

      for (final evento in eventos) {
        final outfitId = _texto(evento, 'outfitId');
        outfitsUsados.add(outfitId);

        // Una prenda cuenta una sola vez por outfit/periodo, aunque el evento
        // repita IDs o el outfit tenga varias filas con la misma prenda.
        final idsDelEvento = <String>{
          ..._lista(evento, 'garmentIds'),
          ...(itemsPorOutfit[outfitId] ?? const <Map<String, dynamic>>[]).map(
            (item) => _texto(item, 'garmentId'),
          ),
        }..remove('');
        prendasUsadas.addAll(idsDelEvento);
        for (final id in idsDelEvento) {
          usosPorPrenda[id] = (usosPorPrenda[id] ?? 0) + 1;
          final prenda = prendasPorId[id];
          if (prenda == null) {
            continue;
          }
          final categoria = _texto(prenda, 'categoria');
          if (categoria.isNotEmpty) {
            categorias[categoria] = (categorias[categoria] ?? 0) + 1;
          }
        }

        final criterios = criteriosPorOutfit[outfitId] ?? const {};
        // v2 (listas) y v1 (campo único) sin duplicar un valor en el outfit.
        final estilosDelOutfit = <String>{
          ..._lista(criterios, 'estilos'),
          if (_texto(criterios, 'estilo').isNotEmpty)
            _texto(criterios, 'estilo'),
        };
        final ocasionesDelOutfit = <String>{
          ..._lista(criterios, 'ocasiones'),
          if (_texto(criterios, 'ocasion').isNotEmpty)
            _texto(criterios, 'ocasion'),
        };
        for (final valor in estilosDelOutfit) {
          estilos[valor] = (estilos[valor] ?? 0) + 1;
        }
        for (final valor in ocasionesDelOutfit) {
          ocasiones[valor] = (ocasiones[valor] ?? 0) + 1;
        }
      }

      final usosFilas = <Map<String, dynamic>>[];
      for (final entrada in usosPorPrenda.entries) {
        final prenda = prendasPorId[entrada.key] ?? const {};
        usosFilas.add(<String, dynamic>{
          'garmentId': entrada.key,
          'nombre': _nombre(prenda),
          'categoria': _texto(prenda, 'categoria'),
          'usos': entrada.value,
        });
      }
      usosFilas.sort((a, b) {
        final porUsos = (b['usos'] as int).compareTo(a['usos'] as int);
        return porUsos != 0
            ? porUsos
            : (a['nombre'] as String).compareTo(b['nombre'] as String);
      });

      // RF-211 (baja lógica): las prendas inactivas se excluyen de
      // recomendaciones y de «menos usadas». Se incluyen las activas con cero
      // usos para que la métrica no oculte inventario sin estrenar.
      final menosFilas = <Map<String, dynamic>>[];
      for (final prenda in prendas) {
        if (_campo(prenda, 'activa') == false) {
          continue;
        }
        final id = _texto(prenda, 'id');
        final usos = usosPorPrenda[id] ?? 0;
        if (usos <= 1) {
          menosFilas.add(<String, dynamic>{
            'garmentId': id,
            'nombre': _nombre(prenda),
            'categoria': _texto(prenda, 'categoria'),
            'usos': usos,
          });
        }
      }
      menosFilas.sort((a, b) => (a['usos'] as int).compareTo(b['usos'] as int));

      for (final prenda in prendas) {
        final color = _colorId(prenda);
        if (color.isEmpty) {
          continue;
        }
        coloresRegistrados[color] = (coloresRegistrados[color] ?? 0) + 1;
      }
      for (final id in prendasUsadas) {
        final prenda = prendasPorId[id];
        if (prenda == null) {
          continue;
        }
        final color = _colorId(prenda);
        if (color.isEmpty) {
          continue;
        }
        coloresUsados[color] = (coloresUsados[color] ?? 0) + 1;
      }

      final guardados = outfits.length;
      final distintos = outfitsUsados.length;
      final rotacion = guardados == 0 ? 0.0 : (distintos * 100) / guardados;
      // TASK-154: el inventario actual coincide con Mi armario; las prendas de
      // baja lógica no se cuentan aquí, pero sus usos pasados siguen en las
      // series históricas de arriba.
      final prendasActuales = prendas.where(_vigente).length;

      return <String, dynamic>{
        'totales': <String, dynamic>{
          'prendasActuales': prendasActuales,
          'outfitsGuardados': guardados,
          'outfitsUsadosDistintos': distintos,
          'eventosUso': eventos.length,
          'rotacionPorcentaje': rotacion,
        },
        'usosPorPrenda': List<Map<String, dynamic>>.unmodifiable(usosFilas),
        'menosUsadas': List<Map<String, dynamic>>.unmodifiable(menosFilas),
        'categorias': _series(categorias, 'categoria'),
        'coloresRegistrados': _seriesColores(coloresRegistrados),
        'coloresUsados': _seriesColores(coloresUsados),
        'estilos': _series(estilos, 'estilo'),
        'ocasiones': _series(ocasiones, 'ocasion'),
        'periodo': <String, dynamic>{
          'desde': desde,
          'hasta': hasta,
          'dias': numeroDias,
          // TASK-186: la serie viaja dentro del periodo consultado.
          'serieDiaria': serieDiaria,
        },
        // Compatibilidad de lectura: `StatsSnapshot.fromJson` toma la serie de
        // la raíz (stats_models.dart no se modifica en esta tarea). Es la misma
        // lista inmutable, sin duplicar datos ni alterar otros agregados.
        'serieDiaria': serieDiaria,
        'inventarioIndependienteDelPeriodo': true,
        'estado': eventos.isEmpty ? 'vacio' : 'listo',
        // Solo se marca tras completar todas las consultas y agregados.
        'actualizadoEn': DateTime.now().toIso8601String(),
      };
    } catch (error) {
      if (error is AuthException || error.toString().contains('401')) {
        throw const StatsServiceException(
          StatsMessages.sesionVencida,
          sesionVencida: true,
        );
      }
      throw const StatsServiceException(StatsMessages.generic);
    }
  }
}
