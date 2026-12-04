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
  };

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
