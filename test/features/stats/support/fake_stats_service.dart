import 'package:stylemate/features/stats/data/stats_service.dart';
import 'package:stylemate/features/stats/models/stats_models.dart';

/// Falso SOLO de pruebas: nunca se instancia en producción.
class FakeStatsService implements StatsService {
  FakeStatsService({
    this.snapshot,
    this.error,
    this.llamadas,
    this.alConsultar,
  });

  StatsSnapshot? snapshot;
  StatsServiceException? error;
  final List<Map<String, String>>? llamadas;

  Future<void> Function()? alConsultar;

  @override
  Future<StatsSnapshot> cargar({
    required String desde,
    required String hasta,
    required String hoy,
  }) async {
    llamadas?.add(<String, String>{'desde': desde, 'hasta': hasta, 'hoy': hoy});
    if (alConsultar != null) {
      await alConsultar!();
    }
    final fallo = error;
    if (fallo != null) {
      throw fallo;
    }
    final dato = snapshot;
    if (dato == null) {
      throw const StatsServiceException(StatsMessages.generic);
    }
    return dato;
  }
}

/// Dataset sintético con la forma exacta del contrato v4 §4 / TASK-060.
/// No procede de ninguna cuenta real ni se usa fuera de pruebas.
Map<String, dynamic> estadisticasDePrueba({
  int prendas = 12,
  int guardados = 4,
  int usados = 3,
  int eventos = 5,
  double rotacion = 75,
  String estado = 'con-datos',
  List<Map<String, dynamic>>? categorias,
  List<Map<String, dynamic>>? coloresRegistrados,
  List<Map<String, dynamic>>? coloresUsados,
}) {
  return <String, dynamic>{
    'totales': <String, dynamic>{
      'prendasActuales': prendas,
      'outfitsGuardados': guardados,
      'outfitsUsadosDistintos': usados,
      'eventosUso': eventos,
      'rotacionPorcentaje': rotacion,
    },
    'usosPorPrenda': <Map<String, dynamic>>[
      <String, dynamic>{
        'garmentId': 'g-1',
        'nombre': 'Blusa azul',
        'categoria': 'blusas-tops',
        'usos': 3,
      },
      <String, dynamic>{
        'garmentId': 'g-2',
        'nombre': 'Pantalón negro',
        'categoria': 'pantalon',
        'usos': 2,
      },
    ],
    'menosUsadas': <Map<String, dynamic>>[
      <String, dynamic>{
        'garmentId': 'g-3',
        'nombre': 'Vestido verde',
        'categoria': 'vestido',
        'usos': 0,
      },
      <String, dynamic>{
        'garmentId': 'g-1',
        'nombre': 'Blusa azul',
        'categoria': 'blusas-tops',
        'usos': 3,
      },
    ],
    'categorias':
        categorias ??
        <Map<String, dynamic>>[
          <String, dynamic>{'categoria': 'Pantalón', 'usos': 4},
          <String, dynamic>{'categoria': 'Blusa/top', 'usos': 3},
        ],
    'coloresRegistrados':
        coloresRegistrados ??
        <Map<String, dynamic>>[
          <String, dynamic>{
            'color': 'Azul',
            'hex': '#1A237E',
            'prendas': 5,
            'esEstampado': false,
          },
          <String, dynamic>{
            'color': 'Negro',
            'hex': '#000000',
            'prendas': 4,
            'esEstampado': false,
          },
        ],
    'coloresUsados':
        coloresUsados ??
        <Map<String, dynamic>>[
          <String, dynamic>{
            'color': 'Azul',
            'hex': '#1A237E',
            'prendas': 2,
            'esEstampado': false,
          },
        ],
    'estilos': <Map<String, dynamic>>[
      <String, dynamic>{'estilo': 'Casual', 'usos': 4},
      <String, dynamic>{'estilo': 'Formal', 'usos': 1},
    ],
    'ocasiones': <Map<String, dynamic>>[
      <String, dynamic>{'ocasion': 'Universidad', 'usos': 3},
      <String, dynamic>{'ocasion': 'Trabajo', 'usos': 2},
    ],
    'periodo': <String, dynamic>{
      'desde': '2026-11-01',
      'hasta': '2026-11-28',
      'dias': 30,
    },
    'inventarioIndependienteDelPeriodo': true,
    'estado': estado,
    'actualizadoEn': '2026-11-28T10:30:00.000Z',
  };
}

StatsSnapshot snapshotDePrueba({
  int prendas = 12,
  int guardados = 4,
  int usados = 3,
  int eventos = 5,
  double rotacion = 75,
  String estado = 'con-datos',
  List<Map<String, dynamic>>? categorias,
  List<Map<String, dynamic>>? coloresRegistrados,
  List<Map<String, dynamic>>? coloresUsados,
}) => StatsSnapshot.fromJson(
  estadisticasDePrueba(
    prendas: prendas,
    guardados: guardados,
    usados: usados,
    eventos: eventos,
    rotacion: rotacion,
    estado: estado,
    categorias: categorias,
    coloresRegistrados: coloresRegistrados,
    coloresUsados: coloresUsados,
  ),
);
