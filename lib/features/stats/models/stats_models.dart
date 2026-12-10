import 'package:flutter/foundation.dart';
import 'package:stylemate/features/history/models/history_models.dart';

/// Periodos predefinidos del M7 (RF-707). Los agregados SIEMPRE los calcula el
/// backend; aquí solo se resuelve la ventana civil que se envía y su rótulo.
enum TipoPeriodoStats { siete, treinta, noventa, personalizado }

extension TipoPeriodoStatsEtiqueta on TipoPeriodoStats {
  String get etiqueta => switch (this) {
    TipoPeriodoStats.siete => '7 días',
    TipoPeriodoStats.treinta => '30 días',
    TipoPeriodoStats.noventa => '90 días',
    TipoPeriodoStats.personalizado => 'Personalizado',
  };

  int? get dias => switch (this) {
    TipoPeriodoStats.siete => 7,
    TipoPeriodoStats.treinta => 30,
    TipoPeriodoStats.noventa => 90,
    TipoPeriodoStats.personalizado => null,
  };
}

/// Fechas en formato civil local (`YYYY-MM-DD`) y marca de actualización.
/// Ninguna ventana se convierte a UTC: se operan los componentes del dispositivo.
abstract final class StatsFecha {
  static String corta(Object? valor) {
    final fecha = FechaCivil.desdeTexto(valor);
    if (fecha == null) {
      return 'fecha no disponible';
    }
    return '${_dos(fecha.day)}/${_dos(fecha.month)}/${fecha.year}';
  }

  /// El backend entrega `actualizadoEn` como timestamp ISO. Se muestran sus
  /// componentes locales; nunca se usa esa marca para filtrar los agregados.
  static String? marca(Object? valor) {
    if (valor is! String || valor.trim().isEmpty) {
      return null;
    }
    final texto = valor.trim();
    final fecha = DateTime.tryParse(texto);
    if (fecha == null) {
      final civil = FechaCivil.desdeTexto(texto);
      return civil == null ? null : corta(FechaCivil.aTexto(civil));
    }
    // La marca del backend es un timestamp ISO (UTC); solo para mostrar se
    // conviene al reloj local. Nunca se usa para filtrar fechas civiles.
    final local = fecha.toLocal();
    final base = corta(
      FechaCivil.aTexto(DateTime(local.year, local.month, local.day)),
    );
    if (!texto.contains('T') && !texto.contains(' ')) {
      return base;
    }
    return '$base ${_dos(local.hour)}:${_dos(local.minute)}';
  }

  static String marcaDeConsulta(DateTime consulta) =>
      '${corta(FechaCivil.aTexto(consulta))} '
      '${_dos(consulta.hour)}:${_dos(consulta.minute)}';

  static String _dos(int valor) => valor.toString().padLeft(2, '0');
}

/// Validación del rango personalizado. Los tres textos son los acordados en
/// TASK-059 §2; mientras el rango sea inválido se conserva el periodo anterior.
abstract final class ValidadorPeriodoStats {
  static String? personalizado({
    required String desde,
    required String hasta,
    required String hoy,
  }) {
    final inicio = FechaCivil.desdeTexto(desde);
    final fin = FechaCivil.desdeTexto(hasta);
    if (inicio == null || fin == null) {
      return 'Escribe las dos fechas para aplicar el rango.';
    }
    if (inicio.isAfter(fin)) {
      return 'La fecha de inicio no puede ser posterior a la fecha de fin.';
    }
    final referencia = FechaCivil.desdeTexto(hoy) ?? FechaCivil.hoy();
    if (fin.isAfter(referencia)) {
      return 'La fecha de fin no puede ser futura.';
    }
    return null;
  }
}

/// Ventana enviada a `/api/v1/stats`. «Últimos N días» es inclusiva:
/// desde `hoy − (N−1)` hasta `hoy`, con `hoy` civil del dispositivo.
@immutable
class PeriodoStats {
  const PeriodoStats._({
    required this.tipo,
    required this.desde,
    required this.hasta,
  });

  factory PeriodoStats.preset(TipoPeriodoStats tipo, {required String hoy}) {
    final base = FechaCivil.desdeTexto(hoy) ?? FechaCivil.hoy();
    final dias = tipo.dias ?? 30;
    return PeriodoStats._(
      tipo: tipo,
      desde: FechaCivil.aTexto(
        DateTime(base.year, base.month, base.day - (dias - 1)),
      ),
      hasta: FechaCivil.aTexto(base),
    );
  }

  factory PeriodoStats.personalizado({
    required String desde,
    required String hasta,
  }) => PeriodoStats._(
    tipo: TipoPeriodoStats.personalizado,
    desde: desde,
    hasta: hasta,
  );

  final TipoPeriodoStats tipo;
  final String desde;
  final String hasta;

  String get etiquetaVisible => tipo == TipoPeriodoStats.personalizado
      ? 'Del ${StatsFecha.corta(desde)} al ${StatsFecha.corta(hasta)}'
      : 'Últimos ${tipo.dias ?? 30} días';

  Map<String, String> get consulta => <String, String>{
    'desde': desde,
    'hasta': hasta,
  };
}

Map<String, dynamic>? _mapa(Object? valor) {
  if (valor is Map<String, dynamic>) {
    return valor;
  }
  if (valor is Map) {
    return Map<String, dynamic>.from(valor);
  }
  return null;
}

String _texto(Object? valor) =>
    valor is String && valor.trim().isNotEmpty ? valor.trim() : '';

int? _enteroNullable(Object? valor) {
  if (valor == null) return null;
  if (valor is int) return valor;
  if (valor is num) return valor.round();
  return int.tryParse(_texto(valor));
}

int _entero(Object? valor) {
  if (valor is int) {
    return valor;
  }
  if (valor is num) {
    return valor.round();
  }
  return int.tryParse(_texto(valor)) ?? 0;
}

double _decimal(Object? valor) {
  if (valor is num) {
    return valor.toDouble();
  }
  return double.tryParse(_texto(valor)) ?? 0;
}

bool _booleano(Object? valor) => valor == true;

/// Totales del contrato v4 §4. FE formatea el porcentaje que entrega el
/// backend; nunca vuelve a calcularlo ni lo redondea para cuadrar otras cifras.
@immutable
class StatsTotales {
  const StatsTotales({
    required this.prendasActuales,
    required this.outfitsGuardados,
    required this.outfitsUsadosDistintos,
    required this.eventosUso,
    required this.rotacionPorcentaje,
    this.outfitsGuardadosRelevantes,
    this.planificados,
    this.outfitsPlanificadosDistintos,
    this.sinUsar,
    this.eventos,
  });

  factory StatsTotales.fromJson(Map<String, dynamic> map) => StatsTotales(
    prendasActuales: _entero(map['prendasActuales']),
    outfitsGuardados: _entero(map['outfitsGuardados']),
    outfitsUsadosDistintos: _entero(map['outfitsUsadosDistintos']),
    eventosUso: _entero(map['eventosUso'] ?? map['eventos']),
    rotacionPorcentaje: _decimal(map['rotacionPorcentaje']),
    outfitsGuardadosRelevantes: _enteroNullable(
      map['outfitsGuardadosRelevantes'],
    ),
    planificados: _enteroNullable(map['planificados']),
    outfitsPlanificadosDistintos: _enteroNullable(
      map['outfitsPlanificadosDistintos'],
    ),
    sinUsar: _enteroNullable(map['sinUsar']),
    eventos: _enteroNullable(map['eventos'] ?? map['eventosUso']),
  );

  final int prendasActuales;
  final int outfitsGuardados;
  final int outfitsUsadosDistintos;
  final int eventosUso;
  final double rotacionPorcentaje;

  /// Campos TASK-094 opcionales: `null` significa ausentes, nunca cero.
  final int? outfitsGuardadosRelevantes;
  final int? planificados;
  final int? outfitsPlanificadosDistintos;
  final int? sinUsar;
  final int? eventos;

  String get rotacionLegible {
    final texto = rotacionPorcentaje % 1 == 0
        ? rotacionPorcentaje.toInt().toString()
        : rotacionPorcentaje.toStringAsFixed(2);
    return '$texto %';
  }

  /// Salvaguarda de TASK-059 §4.6: no se dibuja un arco recortado con datos
  /// incoherentes; el número se muestra con una nota y se reporta a ORQ/BE.
  bool get rotacionIncoherente =>
      rotacionPorcentaje < 0 ||
      rotacionPorcentaje > 100 ||
      outfitsUsadosDistintos > (outfitsGuardadosRelevantes ?? outfitsGuardados);
}

/// Conteo de usos por prenda distinta, deduplicado en backend por `garment_ids`.
@immutable
class UsoPrenda {
  const UsoPrenda({
    required this.garmentId,
    required this.nombre,
    required this.categoria,
    required this.usos,
  });

  factory UsoPrenda.fromJson(Map<String, dynamic> map) => UsoPrenda(
    garmentId: _texto(map['garmentId']),
    nombre: _texto(map['nombre']).isEmpty ? 'Prenda' : _texto(map['nombre']),
    categoria: _texto(map['categoria']),
    usos: _entero(map['usos']),
  );

  final String garmentId;
  final String nombre;
  final String categoria;
  final int usos;
}

/// Serie de categorías, estilos u ocasiones. El nombre de la clave depende de
/// la serie; las etiquetas del catálogo 6.1 llegan del backend.
@immutable
class SerieConteo {
  const SerieConteo({required this.nombre, required this.usos});

  factory SerieConteo.fromJson(Map<String, dynamic> map, String clave) =>
      SerieConteo(nombre: _texto(map[clave]), usos: _entero(map['usos']));

  final String nombre;
  final int usos;
}

/// Una prenda cuenta una sola vez por serie de color (RF-704, CP-46).
@immutable
class SerieColor {
  const SerieColor({
    required this.color,
    required this.hex,
    required this.prendas,
    required this.esEstampado,
  });

  factory SerieColor.fromJson(Map<String, dynamic> map) => SerieColor(
    color: _texto(map['color']),
    hex: _texto(map['hex']),
    prendas: _entero(map['prendas']),
    esEstampado: _booleano(map['esEstampado']),
  );

  final String color;
  final String hex;
  final int prendas;
  final bool esEstampado;
}

/// Un día de la serie diaria del M7 (TASK-184): usos confirmados y planes de
/// ese día civil. Los planes nunca se suman a los usos (RN-11).
@immutable
class PuntoSerieDiaria {
  const PuntoSerieDiaria({
    required this.fecha,
    required this.usos,
    required this.planificados,
  });

  factory PuntoSerieDiaria.fromJson(Map<String, dynamic> map) {
    final usos = _entero(map['usos']);
    final planificados = _entero(map['planificados']);
    return PuntoSerieDiaria(
      fecha: _texto(map['fecha']),
      usos: usos < 0 ? 0 : usos,
      planificados: planificados < 0 ? 0 : planificados,
    );
  }

  final String fecha;
  final int usos;
  final int planificados;

  bool get sinActividad => usos == 0 && planificados == 0;
}

/// Parseo tolerante de `serieDiaria`: si falta o trae filas inválidas se
/// conserva lo válido (o una lista vacía) sin romper la instantánea.
List<PuntoSerieDiaria> _serieDiariaDe(Object? crudos) {
  if (crudos is! List) {
    return const <PuntoSerieDiaria>[];
  }
  final puntos = <PuntoSerieDiaria>[];
  for (final crudo in crudos) {
    final mapa = _mapa(crudo);
    if (mapa == null) {
      continue;
    }
    final punto = PuntoSerieDiaria.fromJson(mapa);
    if (punto.fecha.isEmpty || FechaCivil.desdeTexto(punto.fecha) == null) {
      continue;
    }
    puntos.add(punto);
  }
  return List<PuntoSerieDiaria>.unmodifiable(puntos);
}

@immutable
class StatsPeriodo {
  const StatsPeriodo({
    required this.desde,
    required this.hasta,
    required this.dias,
    this.serieDiaria = const <PuntoSerieDiaria>[],
  });

  factory StatsPeriodo.fromJson(
    Map<String, dynamic> map, {
    List<PuntoSerieDiaria> serieDiaria = const <PuntoSerieDiaria>[],
  }) => StatsPeriodo(
    desde: _texto(map['desde']),
    hasta: _texto(map['hasta']),
    dias: map['dias'] is int ? map['dias'] as int : null,
    serieDiaria: serieDiaria,
  );

  final String desde;
  final String hasta;
  final int? dias;

  /// Desglose diario del periodo. Se guarda junto al periodo para que un
  /// adaptador que reconstruya la instantánea copiando `periodo`
  /// (`StyleMateStatsSnapshot`) no pierda la serie; `StatsSnapshot.serieDiaria`
  /// la expone.
  final List<PuntoSerieDiaria> serieDiaria;
}

/// Instantánea de agregados devuelta por `GET /api/v1/stats`. Se construye solo
/// con datos del JWT de la sesión: ningún campo se calcula ni se inventa aquí.
@immutable
class StatsSnapshot {
  const StatsSnapshot({
    required this.totales,
    required this.usosPorPrenda,
    required this.menosUsadas,
    required this.categorias,
    required this.coloresRegistrados,
    required this.coloresUsados,
    required this.estilos,
    required this.ocasiones,
    required this.periodo,
    required this.inventarioIndependienteDelPeriodo,
    required this.estado,
    required this.actualizadoEn,
  });

  factory StatsSnapshot.fromJson(Object? decoded) {
    final raiz = raizRespuesta(decoded);
    if (raiz == null || _mapa(raiz['totales']) == null) {
      throw const FormatException('Agregados de estadísticas ausentes');
    }
    List<Map<String, dynamic>> lista(String clave) {
      final crudos = raiz[clave];
      if (crudos is! List) {
        return const <Map<String, dynamic>>[];
      }
      return crudos
          .map(_mapa)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);
    }

    List<SerieConteo> serie(String clave, String nombre) =>
        lista(clave)
            .map((mapa) => SerieConteo.fromJson(mapa, nombre))
            .toList(growable: false);

    return StatsSnapshot(
      totales: StatsTotales.fromJson(_mapa(raiz['totales'])!),
      usosPorPrenda: lista('usosPorPrenda')
          .map(UsoPrenda.fromJson)
          .toList(growable: false),
      menosUsadas: lista('menosUsadas')
          .map(UsoPrenda.fromJson)
          .toList(growable: false),
      categorias: serie('categorias', 'categoria'),
      coloresRegistrados: lista('coloresRegistrados')
          .map(SerieColor.fromJson)
          .toList(growable: false),
      coloresUsados: lista('coloresUsados')
          .map(SerieColor.fromJson)
          .toList(growable: false),
      estilos: serie('estilos', 'estilo'),
      ocasiones: serie('ocasiones', 'ocasion'),
      periodo: StatsPeriodo.fromJson(
        _mapa(raiz['periodo']) ?? <String, dynamic>{},
        serieDiaria: _serieDiariaDe(raiz['serieDiaria']),
      ),
      inventarioIndependienteDelPeriodo: _booleano(
        raiz['inventarioIndependienteDelPeriodo'],
      ),
      estado: _texto(raiz['estado']),
      actualizadoEn: _texto(raiz['actualizadoEn']),
    );
  }

  final StatsTotales totales;
  final List<UsoPrenda> usosPorPrenda;
  final List<UsoPrenda> menosUsadas;
  final List<SerieConteo> categorias;
  final List<SerieColor> coloresRegistrados;
  final List<SerieColor> coloresUsados;
  final List<SerieConteo> estilos;
  final List<SerieConteo> ocasiones;
  final StatsPeriodo periodo;
  final bool inventarioIndependienteDelPeriodo;
  final String estado;
  final String actualizadoEn;

  /// Serie diaria del periodo consultado (TASK-184). Lista vacía si el backend
  /// no la envió; nunca se inventan puntos.
  List<PuntoSerieDiaria> get serieDiaria => periodo.serieDiaria;

  /// El backend confirma cero usos: se muestran cifras reales y el texto
  /// pedagógico en los gráficos, nunca datos de demostración.
  bool get sinUsos => estado == 'vacio' || totales.eventosUso == 0;

  /// Nota de TASK-059 §4.4: colores registrados que no aparecen entre usados.
  List<String> get coloresSinUsos {
    final usados = coloresUsados.map((color) => color.color).toSet();
    return coloresRegistrados
        .where((color) => !usados.contains(color.color))
        .map((color) => color.color)
        .toList(growable: false);
  }
}

/// Fila ya limitada de un gráfico. [detalle] es el hex real del color, cuando
/// el backend lo entregó; nunca se genera un color por defecto.
@immutable
class BarraResumen {
  const BarraResumen({
    required this.etiqueta,
    required this.valor,
    this.detalle,
  });

  final String etiqueta;
  final int valor;
  final String? detalle;
}

/// Tope de 6 barras con una última fila «Otros (N)» cuya N es la suma del
/// resto, para que la suma visible cuadre con el total de la serie. Orden
/// estable: mayor valor, luego etiqueta alfabética.
abstract final class ResumenBarras {
  static const int tope = 6;

  static List<BarraResumen> deConteos(
    List<SerieConteo> series, {
    int maximo = tope,
  }) => _limitar(
    series
        .map((serie) => BarraResumen(etiqueta: serie.nombre, valor: serie.usos))
        .toList(),
    maximo: maximo,
  );

  static List<BarraResumen> deColores(
    List<SerieColor> series, {
    int maximo = tope,
  }) => _limitar(
    series
        .map(
          (serie) => BarraResumen(
            etiqueta: serie.color,
            valor: serie.prendas,
            detalle: serie.hex.isEmpty ? null : serie.hex,
          ),
        )
        .toList(),
    maximo: maximo,
  );

  static List<BarraResumen> _limitar(
    List<BarraResumen> filas, {
    required int maximo,
  }) {
    final ordenadas = filas.where((fila) => fila.valor > 0).toList()
      ..sort((a, b) {
        final porValor = b.valor.compareTo(a.valor);
        return porValor != 0 ? porValor : a.etiqueta.compareTo(b.etiqueta);
      });
    if (ordenadas.length <= maximo) {
      return List<BarraResumen>.unmodifiable(ordenadas);
    }
    final visibles = ordenadas.take(maximo).toList();
    final resto = ordenadas
        .skip(maximo)
        .fold<int>(0, (suma, fila) => suma + fila.valor);
    visibles.add(BarraResumen(etiqueta: 'Otros ($resto)', valor: resto));
    return List<BarraResumen>.unmodifiable(visibles);
  }
}
