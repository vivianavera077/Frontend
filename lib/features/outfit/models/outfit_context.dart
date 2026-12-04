import 'package:flutter/foundation.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Marcado en memoria de la compatibilidad de una prenda con la selección.
///
/// No es una puntuación ni una recomendación: solo indica si los metadatos
/// guardados (escritos libremente en el armario) coinciden con el ID elegido
/// en el asistente. El futuro motor decidirá qué hacer con esta información.
@immutable
class ElegibilidadPrenda {
  const ElegibilidadPrenda({required this.ocasion, required this.clima});

  final bool ocasion;
  final bool clima;

  bool get coincideConContexto => ocasion && clima;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ElegibilidadPrenda &&
          other.ocasion == ocasion &&
          other.clima == clima;

  @override
  int get hashCode => Object.hash(ocasion, clima);
}

/// Normalización de metadatos ya guardados, sin reescribirlos ni migrarlos.
///
/// Se comparan IDs del asistente contra palabras de `ocasiones[]` y `clima`
/// (que pueden traer tildes, comas o guiones bajos). No se inventan sinónimos:
/// la única equivalencia semántica acordada es climática (`lluvioso` ↔
/// `lluvia`, TASK-028) y se aplica solo en `coincideClima`. Las ocasiones se
/// comparan de forma estricta: no se asimila `universidad` a `diario` ni a
/// ninguna otra ocasión.
abstract final class MetadataMatcher {
  static const Map<String, String> _diacriticos = <String, String>{
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n',
  };
  static final RegExp _separadores = RegExp(r'[,;_/\-]+');
  static final RegExp _espacios = RegExp(r'\s+');

  static String normalizar(String valor) {
    final sinTildes = valor
        .toLowerCase()
        .split('')
        .map((caracter) => _diacriticos[caracter] ?? caracter)
        .join();
    return sinTildes
        .replaceAll(_separadores, ' ')
        .replaceAll(_espacios, ' ')
        .trim();
  }

  static Set<String> tokens(String valor) =>
      normalizar(valor).split(' ').where((token) => token.isNotEmpty).toSet();

  /// Equivalencia semántica acordada solo para clima (TASK-028): el ID
  /// canónico `lluvioso` y el metadato histórico `lluvia` describen la misma
  /// condición. No se extiende a ocasiones ni a ninguna otra regla.
  static const Map<String, String> _equivalenciasClima = <String, String>{
    'lluvioso': 'lluvia',
    'lluvia': 'lluvia',
  };

  /// Tokens canónicos de clima: normaliza igual que siempre y aplica solo las
  /// equivalencias anteriores. No altera [normalizar] ni [tokens] globales.
  static Set<String> _tokensClima(String valor) =>
      tokens(valor).map((token) => _equivalenciasClima[token] ?? token).toSet();

  static bool coincideOcasion(Garment prenda, String ocasionId) {
    if (!GenerationOptions.esOcasionValida(ocasionId)) {
      return false;
    }
    final esperado = tokens(ocasionId);
    if (esperado.isEmpty) {
      return false;
    }
    for (final metadata in prenda.ocasiones) {
      if (esperado.every(tokens(metadata).contains)) {
        return true;
      }
    }
    return false;
  }

  static bool coincideClima(Garment prenda, String climaId) {
    if (!GenerationOptions.esClimaValido(climaId)) {
      return false;
    }
    final esperado = _tokensClima(climaId);
    final clima = prenda.clima;
    if (esperado.isEmpty || clima == null || clima.trim().isEmpty) {
      return false;
    }
    return esperado.every(_tokensClima(clima).contains);
  }
}

/// Estado inmutable que viaja al futuro motor (RF-301/302/303).
///
/// `fecha` se conserva tal cual: este objeto no la copia ni la convierte a UTC.
/// `prendasElegibles` contiene solo prendas propias, activas y disponibles,
/// derivadas del `WardrobeViewModel` de la sesión. No se envía a ningún
/// endpoint: el payload se construye en memoria y se conserva en la pantalla.
@immutable
class OutfitContext {
  factory OutfitContext({
    required String uid,
    DateTime? fecha,
    String? ocasion,
    String? clima,
    required List<Garment> prendasElegibles,

    /// RF-317: ID real de la prenda principal elegida en P15. Opcional; cuando
    /// existe, el motor debe conservarla en todas las propuestas.
    String? anclaId,
    bool incluirAccesorios = false,
    bool incluirCartera = false,
    String? tipoCartera,
    String? tipoCalzado,
    List<Garment>? accesoriosElegibles,
    List<Garment>? carterasElegibles,

    /// RF-404: tope de accesorios. Default conservador 1; la UI puede pedir
    /// hasta 3. Se acota aquí para que ningún cliente pueda saturar el outfit.
    int maxAccesorios = 1,

    /// TASK-040/F4: `null` conserva RF-308, `false` excluye y `true` solo
    /// admite una chaqueta real y compatible con la base y el clima.
    bool? incluirChaqueta,

    /// Catálogo 6.1 y campos nuevos retrocompatibles (contrato TASK-039).
    /// No crean valores nuevos ni activan puertas académicas.
    List<String>? ocasiones,
    List<String>? estilos,
    String? patron,

    /// TASK-051/RF-505: petición explícita de maquillaje al agente. Nace
    /// desactivada y es independiente de accesorio, cartera y chaqueta.
    bool incluirMaquillaje = false,

    /// Contrato v7 (TASK-088): usar productos propios activos y disponibles.
    /// Default `false`: sin esta señal el agente entrega guía cromática general.
    bool usarMaquillajePropio = false,
  }) {
    final elegibilidad = <String, ElegibilidadPrenda>{};
    for (final prenda in prendasElegibles) {
      elegibilidad[prenda.id] = ElegibilidadPrenda(
        ocasion: ocasion == null || ocasion.isEmpty
            ? false
            : MetadataMatcher.coincideOcasion(prenda, ocasion),
        clima: clima == null || clima.isEmpty
            ? false
            : MetadataMatcher.coincideClima(prenda, clima),
      );
    }
    return OutfitContext._(
      uid: uid,
      fecha: fecha,
      ocasion: ocasion,
      clima: clima,
      prendasElegibles: List<Garment>.unmodifiable(prendasElegibles),
      anclaId: anclaId?.trim().isEmpty == true ? null : anclaId,
      elegibilidad: Map<String, ElegibilidadPrenda>.unmodifiable(elegibilidad),
      incluirAccesorios: incluirAccesorios,
      incluirCartera: incluirCartera,
      tipoCartera: tipoCartera,
      tipoCalzado: tipoCalzado,
      accesoriosElegibles: List<Garment>.unmodifiable(
        accesoriosElegibles ?? const <Garment>[],
      ),
      carterasElegibles: List<Garment>.unmodifiable(
        carterasElegibles ?? const <Garment>[],
      ),
      maxAccesorios: _tope(maxAccesorios),
      incluirChaqueta: incluirChaqueta,
      ocasiones: _valores(
        ocasiones ??
            (ocasion != null && GenerationOptions.esOcasionValida(ocasion)
                ? <String>[ocasion]
                : const <String>[]),
      ),
      estilos: _valores(estilos),
      patron: patron?.trim().isEmpty == true ? null : patron,
      incluirMaquillaje: incluirMaquillaje,
      usarMaquillajePropio: usarMaquillajePropio,
    );
  }

  /// Rango acordado en `docs/contratos/TASK-039-FASE1.md`: 0..3.
  static int _tope(int valor) => valor < 0 ? 0 : (valor > 3 ? 3 : valor);

  /// Recorta, descarta vacíos y deduplica conservando el orden recibido.
  static List<String> _valores(Iterable<String>? valores) {
    // El literal de conjunto deduplica conservando el primer orden recibido.
    final limpios = <String>{
      for (final valor in valores ?? const <String>[])
        if (valor.trim().isNotEmpty) valor.trim(),
    }.toList(growable: false);
    return List<String>.unmodifiable(limpios);
  }

  const OutfitContext._({
    required this.uid,
    required this.fecha,
    required this.ocasion,
    required this.clima,
    required this.prendasElegibles,
    required this.anclaId,
    required this.elegibilidad,
    required this.incluirAccesorios,
    required this.incluirCartera,
    required this.tipoCartera,
    required this.tipoCalzado,
    required this.accesoriosElegibles,
    required this.carterasElegibles,
    required this.maxAccesorios,
    required this.incluirChaqueta,
    required this.ocasiones,
    required this.estilos,
    required this.patron,
    required this.incluirMaquillaje,
    required this.usarMaquillajePropio,
  });

  final String uid;
  final DateTime? fecha;
  final String? ocasion;
  final String? clima;
  final List<Garment> prendasElegibles;

  /// RF-317/318/319: ancla fija de esta búsqueda. No se sustituye ni se retira;
  /// `cambiarPieza` tampoco puede usar este ID como alternativa.
  final String? anclaId;
  final Map<String, ElegibilidadPrenda> elegibilidad;

  /// RF-305/306: decisiones de contexto tomadas antes de generar. Ambas son
  /// independientes y nacen desactivadas: nada se incluye automáticamente.
  final bool incluirAccesorios;
  final bool incluirCartera;
  final String? tipoCartera;

  /// RF-307: preferencia de calzado elegida en P18B. `null` equivale a
  /// «Cualquiera». El motor la respeta por igualdad exacta normalizada.
  final String? tipoCalzado;
  final List<Garment> accesoriosElegibles;
  final List<Garment> carterasElegibles;

  /// RF-404: tope de accesorios por propuesta (0..3, cartera aparte).
  final int maxAccesorios;

  /// Compuerta tri-state de chaqueta (TASK-040/F4).
  final bool? incluirChaqueta;

  /// Catálogo 6.1: listas derivadas de `ocasion`/`estilo` cuando no se envían.
  /// Los alias históricos se unifican en la capa de entrada, sin reescribir
  /// metadatos ni crear valores nuevos.
  final List<String> ocasiones;
  final List<String> estilos;

  /// Estampado manual, preparado pero no activado como RF (puerta académica).
  final String? patron;

  /// TASK-051/RF-505: `false` por defecto. Viaja al agente como
  /// `contexto.incluirMaquillaje`; desactivado no altera ninguna otra decisión.
  final bool incluirMaquillaje;

  /// Contrato v7: `contexto.usarMaquillajePropio`; `false` por defecto.
  final bool usarMaquillajePropio;

  /// Fecha civil local en `YYYY-MM-DD`, sin desplazamiento de zona horaria.
  String? get fechaCivil {
    final valor = fecha;
    if (valor == null) {
      return null;
    }
    final anio = valor.year.toString().padLeft(4, '0');
    final mes = valor.month.toString().padLeft(2, '0');
    final dia = valor.day.toString().padLeft(2, '0');
    return '$anio-$mes-$dia';
  }

  ElegibilidadPrenda? elegibilidadDe(String prendaId) => elegibilidad[prendaId];

  static const Object _sinAncla = Object();
  static const Object _sinValor = Object();

  /// Copia inmutable con sustitución explícita del ancla (RF-317). El resto de
  /// decisiones de contexto —incluidos los campos v2— se conserva tal cual;
  /// sin argumento se mantiene.
  OutfitContext copyWith({
    Object? anclaId = _sinAncla,
    Object? maxAccesorios = _sinValor,
    Object? incluirChaqueta = _sinValor,
    Object? ocasiones = _sinValor,
    Object? estilos = _sinValor,
    Object? patron = _sinValor,
    Object? incluirMaquillaje = _sinValor,
    Object? usarMaquillajePropio = _sinValor,
  }) => OutfitContext(
    uid: uid,
    fecha: fecha,
    ocasion: ocasion,
    clima: clima,
    prendasElegibles: prendasElegibles,
    anclaId: identical(anclaId, _sinAncla) ? this.anclaId : anclaId as String?,
    incluirAccesorios: incluirAccesorios,
    incluirCartera: incluirCartera,
    tipoCartera: tipoCartera,
    tipoCalzado: tipoCalzado,
    accesoriosElegibles: accesoriosElegibles,
    carterasElegibles: carterasElegibles,
    maxAccesorios: identical(maxAccesorios, _sinValor)
        ? this.maxAccesorios
        : maxAccesorios as int,
    incluirChaqueta: identical(incluirChaqueta, _sinValor)
        ? this.incluirChaqueta
        : incluirChaqueta as bool?,
    ocasiones: identical(ocasiones, _sinValor)
        ? this.ocasiones
        : ocasiones as List<String>?,
    estilos: identical(estilos, _sinValor)
        ? this.estilos
        : estilos as List<String>?,
    patron: identical(patron, _sinValor) ? this.patron : patron as String?,
    incluirMaquillaje: identical(incluirMaquillaje, _sinValor)
        ? this.incluirMaquillaje
        : incluirMaquillaje as bool,
    usarMaquillajePropio: identical(usarMaquillajePropio, _sinValor)
        ? this.usarMaquillajePropio
        : usarMaquillajePropio as bool,
  );

  /// Payload preparado para el futuro motor. Nunca se envía desde esta fase.
  Map<String, Object?> toPayload() => <String, Object?>{
    // El UID es de la sesión y nunca viaja en un payload local: la API lo
    // deriva del JWT. Se conserva como campo del objeto para filtrar elegibles.
    'fecha': fechaCivil,
    'ocasion': ocasion,
    'clima': clima,
    'prendasElegibles': prendasElegibles,
    'anclaId': anclaId,
    'incluirAccesorios': incluirAccesorios,
    'incluirCartera': incluirCartera,
    'tipoCartera': tipoCartera,
    'tipoCalzado': tipoCalzado,
    'accesoriosElegibles': accesoriosElegibles,
    'carterasElegibles': carterasElegibles,
    'maxAccesorios': maxAccesorios,
    'incluirChaqueta': incluirChaqueta,
    'ocasiones': ocasiones,
    'estilos': estilos,
    'patron': patron,
    'incluirMaquillaje': incluirMaquillaje,
    'usarMaquillajePropio': usarMaquillajePropio,
  };
}
