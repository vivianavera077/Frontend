import 'package:stylemate/features/outfit/models/generation_options.dart';

/// Catálogo único y cerrado de valores de `garments.subcategoria` (TASK-044).
///
/// Un mismo concepto tiene un solo ID estable; los sinónimos viven aquí solo
/// como alias de lectura y nunca se persisten como valor nuevo. La tilde vive
/// únicamente en la etiqueta visible. No se crea tabla ni catálogo
/// administrativo (pendiente de aprobación académica).
///
/// * Categorías base: `subcategoria` guarda el **estampado** elegido a mano.
/// * Calzado: `subcategoria` sigue siendo el subtipo de zapato (RF-221).
/// * Accesorios: `subcategoria` es el tipo de complemento o de accesorio para
///   el cabello.
/// * Carteras: `subcategoria` es `cartera` (RF-306, control independiente).
abstract final class SubcategoriaCatalog {
  // Estampados de las categorías base (sin tilde en el ID).
  static const String liso = 'liso';
  static const String rayas = 'rayas';
  static const String floral = 'floral';
  static const String puntos = 'puntos';
  static const String cuadros = 'cuadros';
  static const String otroPatron = 'otro_patron';

  // Complementos oficiales (RF-401 / catálogo 6.1). `cartera` pertenece a la
  // categoría `carteras`, por eso no se ofrece dos veces como accesorio.
  static const String reloj = 'reloj';
  static const String cadena = 'cadena';
  static const String aretes = 'aretes';
  static const String pulsera = 'pulsera';
  static const String cinturon = 'cinturon';
  static const String cartera = 'cartera';

  // Accesorios para el cabello (ampliación ratificada por Viviana, aún sin
  // aprobación académica: se documenta, no se presenta como RF formal).
  static const String vincha = 'vincha';
  static const String lazo = 'lazo';
  static const String mono = 'mono';
  static const String pinza = 'pinza';
  static const String brocheCabello = 'broche_cabello';
  static const String coletero = 'coletero';
  static const String otroAccesorio = 'otro';

  /// ID de PRESENTACIÓN del grupo de accesorios para el cabello. Desde
  /// TASK-143 también es el valor general que se guarda cuando la usuaria
  /// elige «Cabello» sin una pieza histórica previa.
  static const String grupoCabello = 'cabello';

  /// IDs que representan cabello: el valor general y los históricos.
  static const List<String> cabello = <String>[
    grupoCabello,
    vincha,
    lazo,
    mono,
    pinza,
    brocheCabello,
    coletero,
  ];

  static bool esCabello(String? id) =>
      id != null && cabello.contains(canonico(id));

  static const List<String> patrones = <String>[
    liso,
    rayas,
    floral,
    puntos,
    cuadros,
    otroPatron,
  ];

  static const List<String> calzado = <String>[
    'tenis',
    'tacones',
    'sandalias',
    'botas',
    'mocasines',
    'otros',
  ];

  static const List<String> accesorios = <String>[
    reloj,
    cadena,
    aretes,
    pulsera,
    cinturon,
    vincha,
    lazo,
    mono,
    pinza,
    brocheCabello,
    coletero,
    otroAccesorio,
  ];

  /// Grupos VISUALES de accesorios (TASK-126). No sustituyen a [accesorios]:
  /// solo ordenan su presentación. «Cabello» engloba vincha, lazo, moño,
  /// pinza, broche y coletero; cada opción conserva su ID y su etiqueta.
  static const List<GrupoSubcategoriaAccesorio> gruposAccesorios =
      <GrupoSubcategoriaAccesorio>[
        GrupoSubcategoriaAccesorio(
          id: reloj,
          etiqueta: 'Reloj',
          opciones: <String>[reloj],
        ),
        GrupoSubcategoriaAccesorio(
          id: cadena,
          etiqueta: 'Cadena',
          opciones: <String>[cadena],
        ),
        GrupoSubcategoriaAccesorio(
          id: aretes,
          etiqueta: 'Aretes',
          opciones: <String>[aretes],
        ),
        GrupoSubcategoriaAccesorio(
          id: cinturon,
          etiqueta: 'Cinturón',
          opciones: <String>[cinturon],
        ),
        GrupoSubcategoriaAccesorio(
          id: grupoCabello,
          etiqueta: 'Cabello',
          opciones: <String>[
            vincha,
            lazo,
            mono,
            pinza,
            brocheCabello,
            coletero,
          ],
        ),
        GrupoSubcategoriaAccesorio(
          id: otroAccesorio,
          etiqueta: 'Otro',
          opciones: <String>[otroAccesorio],
        ),
      ];

  static const List<String> carteras = <String>[cartera];

  static const Map<String, String> etiquetas = <String, String>{
    liso: 'Liso',
    rayas: 'Rayas',
    floral: 'Floral',
    puntos: 'Puntos',
    cuadros: 'Cuadros',
    otroPatron: 'Otro estampado',
    'tenis': 'Tenis',
    'tacones': 'Tacones',
    'sandalias': 'Sandalias',
    'botas': 'Botas',
    'mocasines': 'Mocasines',
    'otros': 'Otros',
    reloj: 'Reloj',
    cadena: 'Cadena',
    aretes: 'Aretes',
    pulsera: 'Pulsera',
    cinturon: 'Cinturón',
    cartera: 'Cartera',
    vincha: 'Vincha',
    lazo: 'Lazo',
    mono: 'Moño',
    pinza: 'Pinza',
    brocheCabello: 'Broche para cabello',
    coletero: 'Coletero',
    otroAccesorio: 'Otro',
    grupoCabello: 'Cabello',
  };

  /// Valores admitidos para accesorios: los complementos, los subtipos de
  /// cabello y el valor general de cabello (TASK-143).
  static final Set<String> permitidosAccesorios = <String>{
    ...accesorios,
    ...cabello,
  };

  /// Separa un valor guardado en IDs canónicos sin repetidos.
  ///
  /// TASK-143: accesorios guarda varios IDs separados por coma en la misma
  /// columna; los valores antiguos de un solo ID se leen igual.
  static List<String> separar(String? valor) {
    if (valor == null || valor.trim().isEmpty) {
      return const <String>[];
    }
    final vistos = <String>{};
    final ids = <String>[];
    for (final parte in valor.split(RegExp(r'[,;]+'))) {
      final id = canonico(parte);
      if (id.isEmpty || !vistos.add(id)) {
        continue;
      }
      ids.add(id);
    }
    return ids;
  }

  /// Une IDs en el formato persistido (coma), conservando su orden y sin
  /// duplicados.
  static String unir(Iterable<String> ids) {
    final vistos = <String>{};
    final resultado = <String>[];
    for (final id in ids) {
      final canon = canonico(id);
      if (canon.isEmpty || !vistos.add(canon)) {
        continue;
      }
      resultado.add(canon);
    }
    return resultado.join(',');
  }

  /// Etiquetas legibles de un valor simple o múltiple, sin exponer IDs
  /// técnicos ni códigos.
  static String etiquetaMultiple(String? valor) {
    final ids = separar(valor);
    if (ids.isEmpty) {
      return '';
    }
    return ids.map(etiqueta).join(' · ');
  }

  /// Alias de solo lectura: normalizan texto histórico al ID canónico sin
  /// reescribir la fila ni crear valores nuevos.
  static const Map<String, String> alias = <String, String>{
    'lisa': liso,
    'rayado': rayas,
    'a cuadros': cuadros,
    'estampado floral': floral,
    'lunares': puntos,
    'otro estampado': otroPatron,
    // TASK-085: el ID histórico `otro_patron` se canoniza a `otro patron`
    // antes de buscar la etiqueta; sin este alias se mostraba el ID crudo.
    'otro patron': otroPatron,
    'reloj de pulsera': reloj,
    'collar': cadena,
    'pendientes': aretes,
    'brazalete': pulsera,
    'cinto': cinturon,
    'bolso': cartera,
    'diadema': vincha,
    'banda para el cabello': vincha,
    'lacito': lazo,
    'lazo para el cabello': lazo,
    'moño': mono,
    'nudo': mono,
    'pinza para el cabello': pinza,
    'broche': brocheCabello,
    'broche para el pelo': brocheCabello,
    'scrunchie': coletero,
    'goma para el cabello': coletero,
    'liga para el cabello': coletero,
  };

  static final Set<String> _todos = <String>{
    ...patrones,
    ...calzado,
    ...accesorios,
    ...carteras,
  };

  /// IDs válidos, sin repetidos, en el orden del catálogo.
  static List<String> normalizar(Iterable<String> valores) {
    final vistos = valores
        .map((valor) => canonico(valor))
        .where((valor) => valor.isNotEmpty && _todos.contains(valor))
        .toSet();
    return _todos.where(vistos.contains).toList(growable: false);
  }

  static String canonico(String valor) {
    final texto = valor
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[,;_/\-]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return alias[texto] ?? texto;
  }

  static String etiqueta(String? id) {
    if (id == null || id.trim().isEmpty) {
      return '';
    }
    final idCanonico = canonico(id);
    return etiquetas[idCanonico] ?? id;
  }

  static bool esPatron(String? id) =>
      id != null && patrones.contains(canonico(id));

  static bool esSubtipoAccesorio(String? id) =>
      id != null && accesorios.contains(canonico(id));

  /// Etiqueta del grupo VISIBLE de un accesorio (TASK-126): Reloj, Cadena,
  /// Aretes, Cinturón, Cabello u Otro. Los IDs históricos no agrupados
  /// (p. ej. `pulsera`) conservan su propia etiqueta y los vacíos/desconocidos
  /// caen en el texto del ID o «Otro». Nunca cambia el ID guardado.
  static String grupoAccesorioDe(String? id) {
    if (id == null || id.trim().isEmpty) {
      return 'Otro';
    }
    final idCanonico = canonico(id);
    for (final grupo in gruposAccesorios) {
      if (grupo.opciones.contains(idCanonico)) {
        return grupo.etiqueta;
      }
    }
    final propia = etiqueta(idCanonico);
    return propia.isEmpty ? 'Otro' : propia;
  }

  /// Opciones que se ofrecen para una categoría. Nunca hay dos chips con el
  /// mismo significado: `cartera` vive solo en su categoría.
  static List<String> opcionesPara(String categoria) => switch (categoria) {
    'calzado' => calzado,
    'accesorios' => accesorios,
    'carteras' => carteras,
    _ => patrones,
  };

  /// Etiquetas legibles del clima del asistente, sin el duplicado histórico
  /// `lluvia`: `lluvioso` es el ID canónico y el metadato antiguo se conserva.
  static List<GenerationOption> get opcionesClima => GenerationOptions.climas;
}

/// Agrupación SOLO de presentación para los accesorios (TASK-126).
///
/// [id] identifica el grupo en la interfaz y no se guarda en la base de datos;
/// [opciones] son IDs reales del catálogo que se conservan intactos.
class GrupoSubcategoriaAccesorio {
  const GrupoSubcategoriaAccesorio({
    required this.id,
    required this.etiqueta,
    required this.opciones,
  });

  final String id;
  final String etiqueta;
  final List<String> opciones;
}
