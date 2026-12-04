import 'package:flutter/foundation.dart';
import 'package:stylemate/features/history/models/repeticion_umbral.dart';
import 'package:stylemate/features/outfit/models/maquillaje.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';

/// Utilidades de **fecha civil local** (`YYYY-MM-DD`) del M6 (RF-605/RF-610).
///
/// Ninguna función convierte a UTC: los componentes `year/month/day` se leen y
/// se escriben tal cual los entiende el dispositivo. `DateTime.tryParse` de una
/// fecha sin hora ya produce un `DateTime` local en Dart; por eso no se usa
/// `toUtc()`, `toIso8601String()` con `Z` ni zonas alternativas.
abstract final class FechaCivil {
  static const List<String> meses = <String>[
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  /// Hoy según los componentes locales del dispositivo, sin hora.
  static DateTime hoy() {
    final ahora = DateTime.now();
    return DateTime(ahora.year, ahora.month, ahora.day);
  }

  static String aTexto(DateTime fecha) =>
      '${fecha.year.toString().padLeft(4, '0')}-'
      '${fecha.month.toString().padLeft(2, '0')}-'
      '${fecha.day.toString().padLeft(2, '0')}';

  static DateTime? desdeTexto(Object? valor) {
    if (valor is! String) {
      return null;
    }
    final texto = valor.trim();
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(texto)) {
      return null;
    }
    final partes = texto.split('-');
    final anio = int.tryParse(partes[0]);
    final mes = int.tryParse(partes[1]);
    final dia = int.tryParse(partes[2]);
    if (anio == null || mes == null || dia == null) {
      return null;
    }
    final fecha = DateTime(anio, mes, dia);
    // Rechaza fechas imposibles (p. ej. 2026-02-31) sin lanzar.
    return fecha.year == anio && fecha.month == mes && fecha.day == dia
        ? fecha
        : null;
  }

  static String legible(Object? valor) {
    final fecha = desdeTexto(valor);
    if (fecha == null) {
      // Marcador seguro: nunca se inventa una fecha ni se muestra un UUID.
      return 'fecha no disponible';
    }
    return '${fecha.day} de ${meses[fecha.month - 1]} de ${fecha.year}';
  }

  /// Acepta tanto fechas civiles como timestamps del contrato (`fechaCreacion`).
  static String legibleDeCualquiera(Object? valor) {
    final civil = desdeTexto(valor);
    if (civil != null) {
      return legible(aTexto(civil));
    }
    if (valor is String) {
      final fecha = DateTime.tryParse(valor.trim());
      if (fecha != null) {
        // Solo componentes locales; sin toUtc() ni cadenas con Z.
        return legible(aTexto(DateTime(fecha.year, fecha.month, fecha.day)));
      }
    }
    return 'fecha no disponible';
  }

  /// `true` solo cuando hay una fecha real interpretables; evita prefijos
  /// gramaticales («el», «del») delante de «fecha no disponible».
  static bool tieneValor(Object? valor) {
    if (desdeTexto(valor) != null) {
      return true;
    }
    return valor is String && DateTime.tryParse(valor.trim()) != null;
  }

  static bool esFutura(Object? valor, {DateTime? hoy}) {
    final fecha = desdeTexto(valor);
    if (fecha == null) {
      return false;
    }
    final referencia = hoy ?? FechaCivil.hoy();
    return fecha.isAfter(referencia);
  }

  static DateTime siguienteDia(DateTime fecha) =>
      DateTime(fecha.year, fecha.month, fecha.day + 1);

  static DateTime diaAnterior(DateTime fecha) =>
      DateTime(fecha.year, fecha.month, fecha.day - 1);

  static String rangoSemana(DateTime lunes) {
    final domingo = DateTime(lunes.year, lunes.month, lunes.day + 6);
    return 'del ${lunes.day} de ${meses[lunes.month - 1]} al ${domingo.day} '
        'de ${meses[domingo.month - 1]} de ${domingo.year}';
  }
}

/// Estado literal devuelto por `/history/outfits`. FE **no** calcula un estado
/// compuesto: si llega «guardado» con planes, se conserva esa etiqueta y las
/// fechas se muestran en su propia línea (TASK-055 §2.1).
enum EstadoHistorial { guardado, planificado, usado }

extension EstadoHistorialEtiqueta on EstadoHistorial {
  String get etiqueta => switch (this) {
    EstadoHistorial.guardado => 'Guardado',
    EstadoHistorial.planificado => 'Planificado',
    EstadoHistorial.usado => 'Usado',
  };
}

EstadoHistorial estadoHistorialDesde(String? valor) => switch (valor) {
  'planificado' => EstadoHistorial.planificado,
  'usado' => EstadoHistorial.usado,
  _ => EstadoHistorial.guardado,
};

Map<String, dynamic>? _mapa(Object? valor) {
  if (valor is Map<String, dynamic>) {
    return valor;
  }
  if (valor is Map) {
    return Map<String, dynamic>.from(valor);
  }
  return null;
}

/// Desenvuelve la envoltura `data` usada por la API sin perder compatibilidad
/// con respuestas planas (TASK-054 contrato v4).
Map<String, dynamic>? raizRespuesta(Object? decoded) {
  final mapa = _mapa(decoded);
  if (mapa == null) {
    return null;
  }
  final data = _mapa(mapa['data']);
  return data ?? mapa;
}

List<Map<String, dynamic>> listaRespuesta(Object? decoded) {
  if (decoded is List) {
    return decoded
        .map(_mapa)
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
  }
  final data = raizRespuesta(decoded)?['data'];
  if (data is List) {
    return data
        .map(_mapa)
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
  }
  return const <Map<String, dynamic>>[];
}

List<String> _textos(Object? valor, {int limite = 200}) {
  if (valor is! List) {
    return const <String>[];
  }
  return valor
      .whereType<String>()
      .map((texto) => texto.trim())
      .where((texto) => texto.isNotEmpty)
      .take(limite)
      .toList(growable: false);
}

String? _texto(Object? valor) {
  if (valor is! String) {
    return null;
  }
  final texto = valor.trim();
  return texto.isEmpty ? null : texto;
}

Map<String, Object?> _mapaObjetos(Object? valor) =>
    _mapa(valor)?.map<String, Object?>(
      (clave, item) => MapEntry<String, Object?>(clave, item),
    ) ??
    const <String, Object?>{};

/// Tarjeta compacta de P21. Es una instantánea: el backend entrega los IDs de
/// las miniaturas y el resumen literal; la interfaz nunca inventa fotos ni
/// recalcula el estado (RF-601/RF-612).
@immutable
class ResumenOutfitHistorial {
  const ResumenOutfitHistorial({
    required this.id,
    this.fechaCreacion,
    this.ocasion,
    this.clima,
    required this.estado,
    this.planes = const <String>[],
    this.planesDetalle = const <PlanOutfit>[],
    this.ultimoUso,
    this.eventos = const <EventoUso>[],
    this.miniaturaIds = const <String>[],
    this.miniaturaUrls = const <String, String>{},
    this.resumen = '',
  });

  factory ResumenOutfitHistorial.fromJson(Map<String, dynamic> map) {
    return ResumenOutfitHistorial(
      id: _texto(map['id']) ?? '',
      fechaCreacion: _texto(map['fechaCreacion']) ?? _texto(map['createdAt']),
      ocasion: _texto(map['ocasion']),
      clima: _texto(map['clima']),
      estado: estadoHistorialDesde(_texto(map['estado'])),
      planes: _textos(map['planes']),
      planesDetalle: (map['planesDetalle'] is List)
          ? (map['planesDetalle'] as List)
                .map(_mapa)
                .whereType<Map<String, dynamic>>()
                .map(PlanOutfit.fromJson)
                .toList(growable: false)
          : const <PlanOutfit>[],
      ultimoUso: _texto(map['ultimoUso']),
      eventos: (map['eventos'] is List)
          ? (map['eventos'] as List)
                .map(_mapa)
                .whereType<Map<String, dynamic>>()
                .map(EventoUso.fromJson)
                .toList(growable: false)
          : const <EventoUso>[],
      miniaturaIds: _textos(map['miniaturaIds'], limite: 30),
      miniaturaUrls:
          (_mapa(map['miniaturaUrls']) ?? const <String, dynamic>{}).map(
            (clave, valor) => MapEntry<String, String>(
              clave.toString(),
              valor is String ? valor : '',
            ),
          )..removeWhere((_, valor) => valor.isEmpty),
      resumen: _texto(map['resumen']) ?? '',
    );
  }

  final String id;
  final String? fechaCreacion;
  final String? ocasion;
  final String? clima;
  final EstadoHistorial estado;
  final List<String> planes;

  /// Planes reales con `id`, `outfitId`, `fecha` y `creadoEn`; `planes` intacto.
  final List<PlanOutfit> planesDetalle;
  final String? ultimoUso;
  final List<EventoUso> eventos;
  final List<String> miniaturaIds;

  /// URLs firmadas reales resueltas por el adaptador, por ID de prenda.
  /// Nunca contiene `photo_path` ni rutas de Storage.
  final Map<String, String> miniaturaUrls;
  final String resumen;

  String get fechaCreacionLegible =>
      FechaCivil.legibleDeCualquiera(fechaCreacion);

  bool get tieneFechaCreacion => FechaCivil.tieneValor(fechaCreacion);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ResumenOutfitHistorial &&
          other.id == id &&
          other.estado == estado &&
          other.planes.length == planes.length &&
          other.eventos.length == eventos.length;

  @override
  int get hashCode => Object.hash(id, estado, planes.length, eventos.length);
}

/// Evento confirmado de uso (RF-603/604/610/611). `fechaUso` es civil local.
@immutable
class EventoUso {
  const EventoUso({
    required this.id,
    required this.outfitId,
    required this.fechaUso,
    this.firmaPrendas,
    this.garmentIds = const <String>[],
    this.creadoEn,
  });

  factory EventoUso.fromJson(Map<String, dynamic> map) => EventoUso(
    id: _texto(map['id']) ?? '',
    outfitId: _texto(map['outfitId']) ?? '',
    fechaUso: _texto(map['fechaUso']) ?? '',
    firmaPrendas: _texto(map['firmaPrendas']),
    garmentIds: _textos(map['garmentIds']),
    creadoEn: _texto(map['creadoEn']),
  );

  final String id;
  final String outfitId;
  final String fechaUso;
  final String? firmaPrendas;
  final List<String> garmentIds;
  final String? creadoEn;

  String get fechaLegible => FechaCivil.legible(fechaUso);
}

/// Planificación confirmada (RF-606/607). Nunca es un evento de uso.
@immutable
class PlanOutfit {
  const PlanOutfit({
    required this.id,
    required this.outfitId,
    required this.fecha,
    this.creadoEn,
  });

  factory PlanOutfit.fromJson(Map<String, dynamic> map) => PlanOutfit(
    id: _texto(map['id']) ?? '',
    outfitId: _texto(map['outfitId']) ?? '',
    fecha: _texto(map['fecha']) ?? '',
    creadoEn: _texto(map['creadoEn']),
  );

  final String id;
  final String outfitId;
  final String fecha;
  final String? creadoEn;

  String get fechaLegible => FechaCivil.legible(fecha);
}

/// Resultado idempotente de `POST /history/usage` (RF-604).
@immutable
class ResultadoUso {
  const ResultadoUso({required this.evento, required this.duplicado});

  factory ResultadoUso.fromJson(Map<String, dynamic> map) {
    final data = _mapa(map['data']) ?? map;
    return ResultadoUso(
      evento: EventoUso.fromJson(_mapa(data['evento']) ?? <String, dynamic>{}),
      duplicado: data['duplicado'] == true,
    );
  }

  final EventoUso evento;
  final bool duplicado;
}

/// Aviso no bloqueante de repetición (RF-608). Sin CNC ni días como único dato.
@immutable
class RepeticionInfo {
  const RepeticionInfo({
    this.ultimoUso,
    required this.avisar,
    required this.umbralDias,
  });

  factory RepeticionInfo.fromJson(Map<String, dynamic> map) {
    final data = _mapa(map['data']) ?? map;
    final umbral = data['umbralDias'];
    return RepeticionInfo(
      ultimoUso: _texto(data['ultimoUso']),
      avisar: data['avisar'] == true,
      umbralDias: umbral is int && UmbralRepeticion.esValido(umbral)
          ? umbral
          : UmbralRepeticion.predeterminado,
    );
  }

  final String? ultimoUso;
  final bool avisar;
  final int umbralDias;

  String get ultimoUsoLegible => FechaCivil.legible(ultimoUso);
}

/// Detalle histórico completo (RF-602/612): se lee la instantánea tal cual se
/// guardó; no se releen prendas archivadas ni se recalcula el maquillaje.
@immutable
class DetalleHistorial {
  const DetalleHistorial({
    required this.id,
    this.fechaCreacion,
    this.ocasion,
    this.clima,
    this.calzado,
    this.estilo,
    required this.criterios,
    required this.sugerencias,
    required this.items,
    this.fotoUrls = const <String, String>{},
    required this.planes,
    required this.eventos,
    required this.explicacion,
  });

  factory DetalleHistorial.fromJson(Map<String, dynamic> map) {
    final raiz = raizRespuesta(map) ?? map;
    final criterios = _mapaObjetos(raiz['criterios']);
    final sugerencias = _mapaObjetos(raiz['sugerencias']);
    final crudos = raiz['items'];
    final items = <ItemGuardado>[];
    if (crudos is List) {
      for (final entrada in crudos) {
        final fila = _mapa(entrada);
        if (fila == null) {
          continue;
        }
        items.add(
          ItemGuardado(
            id: _texto(fila['id']) ?? '',
            garmentId:
                _texto(fila['garmentId']) ?? _texto(fila['garment_id']) ?? '',
            rol: _texto(fila['rol']) ?? '',
            posicion: fila['posicion'] is int ? fila['posicion'] as int : 0,
            subtipo: _texto(fila['subtipo']),
          ),
        );
      }
    }
    final fechas = _mapaObjetos(raiz['fechas']);
    final planesCrudos = fechas['planes'] ?? raiz['planes'];
    final eventosCrudos = fechas['usos'] ?? raiz['eventos'];
    final eventos = <EventoUso>[];
    if (eventosCrudos is List) {
      for (final entrada in eventosCrudos) {
        final fila = _mapa(entrada);
        if (fila != null) {
          eventos.add(EventoUso.fromJson(fila));
        }
      }
    }
    return DetalleHistorial(
      id: _texto(raiz['id']) ?? '',
      fechaCreacion: _texto(raiz['fechaCreacion']) ?? _texto(raiz['createdAt']),
      ocasion: _texto(criterios['ocasion']) ?? _texto(raiz['ocasion']),
      clima: _texto(criterios['clima']) ?? _texto(raiz['clima']),
      calzado: _texto(criterios['calzadoSolicitado']),
      estilo: _texto(criterios['estilo']),
      criterios: Map<String, Object?>.unmodifiable(criterios),
      sugerencias: Map<String, Object?>.unmodifiable(sugerencias),
      items: List<ItemGuardado>.unmodifiable(items),
      fotoUrls: (_mapa(raiz['fotoUrls']) ?? const <String, dynamic>{}).map(
        (clave, valor) => MapEntry<String, String>(
          clave.toString(),
          valor is String ? valor : '',
        ),
      )..removeWhere((_, valor) => valor.isEmpty),
      planes: List<String>.unmodifiable(_textos(planesCrudos)),
      eventos: List<EventoUso>.unmodifiable(eventos),
      explicacion:
          _texto(sugerencias['explicacion']) ??
          _texto(raiz['explicacion']) ??
          '',
    );
  }

  final String id;
  final String? fechaCreacion;
  final String? ocasion;
  final String? clima;
  final String? calzado;
  final String? estilo;
  final Map<String, Object?> criterios;
  final Map<String, Object?> sugerencias;
  final List<ItemGuardado> items;

  /// Miniaturas reales ya firmadas, por ID de prenda (sin `photo_path`).
  final Map<String, String> fotoUrls;
  final List<String> planes;
  final List<EventoUso> eventos;
  final String explicacion;

  List<ItemGuardado> get itemsOrdenados {
    final copia = items.toList()
      ..sort((a, b) {
        final porRol = a.ordenRol.compareTo(b.ordenRol);
        return porRol != 0 ? porRol : a.posicion.compareTo(b.posicion);
      });
    return List<ItemGuardado>.unmodifiable(copia);
  }

  /// Instantánea de maquillaje histórico; `null` si el guardado es anterior a M5.
  Maquillaje? get maquillaje => Maquillaje.fromJson(sugerencias['maquillaje']);

  String get fechaCreacionLegible =>
      FechaCivil.legibleDeCualquiera(fechaCreacion);

  bool get tieneFechaCreacion => FechaCivil.tieneValor(fechaCreacion);

  /// URL firmada de una pieza de la instantánea, si el adaptador la resolvió.
  String? fotoUrlDe(String garmentId) => fotoUrls[garmentId];
}

enum TipoEntradaCalendario { plan, uso }

/// Una fila del panel del día de P22. Planes y usos nunca se mezclan.
@immutable
class EntradaCalendario {
  const EntradaCalendario({
    required this.tipo,
    required this.fecha,
    required this.outfitId,
    required this.resumen,
    this.eventoId,
    this.planId,
    this.miniaturaIds = const <String>[],
    this.creadoEn,
  });

  final TipoEntradaCalendario tipo;
  final String fecha;
  final String outfitId;
  final String resumen;
  final String? eventoId;
  final String? planId;
  final List<String> miniaturaIds;
  final String? creadoEn;
}

/// Agrupación pura de planes y usos por día civil. Se prueba sin Flutter.
abstract final class CalendarioHistorial {
  static Map<String, List<EntradaCalendario>> agrupar({
    required List<ResumenOutfitHistorial> outfits,
    required List<PlanOutfit> planes,
  }) {
    final resultado = <String, List<EntradaCalendario>>{};
    void agregar(String fecha, EntradaCalendario entrada) {
      if (FechaCivil.desdeTexto(fecha) == null) {
        return;
      }
      (resultado[fecha] ??= <EntradaCalendario>[]).add(entrada);
    }

    final porId = <String, ResumenOutfitHistorial>{
      for (final outfit in outfits) outfit.id: outfit,
    };

    // El listado de planes trae el ID necesario para mover/cancelar, así que
    // se agrega primero y enriquece con la miniatura del resumen del outfit.
    final planesYaIncluidos = <String>{};
    for (final plan in planes) {
      final outfit = porId[plan.outfitId];
      planesYaIncluidos.add('${plan.outfitId}|${plan.fecha}');
      agregar(
        plan.fecha,
        EntradaCalendario(
          tipo: TipoEntradaCalendario.plan,
          fecha: plan.fecha,
          outfitId: plan.outfitId,
          resumen: outfit?.resumen ?? '',
          planId: plan.id,
          miniaturaIds:
              outfit?.miniaturaIds.take(3).toList(growable: false) ??
              const <String>[],
          creadoEn: plan.creadoEn,
        ),
      );
    }

    for (final outfit in outfits) {
      final miniaturas = outfit.miniaturaIds.take(3).toList(growable: false);
      // El contrato v4 expone `ultimoUso` por outfit. Si el backend incluye
      // `eventos`, se usan todos; si no, ese único uso es la fila disponible.
      if (outfit.eventos.isNotEmpty) {
        for (final evento in outfit.eventos) {
          agregar(
            evento.fechaUso,
            EntradaCalendario(
              tipo: TipoEntradaCalendario.uso,
              fecha: evento.fechaUso,
              outfitId: outfit.id,
              resumen: outfit.resumen,
              eventoId: evento.id,
              miniaturaIds: miniaturas,
              creadoEn: evento.creadoEn,
            ),
          );
        }
      } else if (outfit.ultimoUso != null) {
        agregar(
          outfit.ultimoUso!,
          EntradaCalendario(
            tipo: TipoEntradaCalendario.uso,
            fecha: outfit.ultimoUso!,
            outfitId: outfit.id,
            resumen: outfit.resumen,
            miniaturaIds: miniaturas,
          ),
        );
      }
      for (final fecha in outfit.planes) {
        // Una sola fila por plan: se conserva la del listado con identificador.
        if (planesYaIncluidos.contains('${outfit.id}|$fecha')) {
          continue;
        }
        agregar(
          fecha,
          EntradaCalendario(
            tipo: TipoEntradaCalendario.plan,
            fecha: fecha,
            outfitId: outfit.id,
            resumen: outfit.resumen,
            miniaturaIds: miniaturas,
          ),
        );
      }
    }
    final ordenadas = resultado.map(
      (fecha, entradas) => MapEntry<String, List<EntradaCalendario>>(
        fecha,
        List<EntradaCalendario>.unmodifiable(
          entradas.toList()..sort((a, b) {
            final porTipo = a.tipo.index.compareTo(b.tipo.index);
            if (porTipo != 0) {
              return porTipo;
            }
            return (a.creadoEn ?? '').compareTo(b.creadoEn ?? '');
          }),
        ),
      ),
    );
    return Map<String, List<EntradaCalendario>>.unmodifiable(ordenadas);
  }
}
