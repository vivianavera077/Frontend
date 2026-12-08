import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/subcategoria_catalog.dart';

/// Estado inmutable del formulario P14/P14B (RF-206/207/208/209).
///
/// La categoría es obligatoria y editable; todos los metadatos nuevos son
/// opcionales. La foto pendiente se conserva como ancla. `color` guarda el
/// nombre exacto (legible o escrito por la usuaria) y `color_dominante` el ID
/// o slug estable. No hay reconocimiento automático de categoría.
class GarmentFormState {
  const GarmentFormState({
    required this.photo,
    this.categoria = '',
    this.subcategoria,
    this.nombreEtiqueta = '',
    this.color = '',
    this.colorId,
    this.estilo = '',
    this.marca = '',
    this.clima = const <String>{},
    this.ocasiones = const <String>{},
    this.esFavorita = false,
  });

  final PreparedPhoto photo;
  final String categoria;
  final String? subcategoria;
  final String nombreEtiqueta;
  final String color;

  /// ID de la paleta de 11 confirmado o corregido por la usuaria.
  final String? colorId;

  /// IDs de estilo del catálogo único, separados por coma y sin duplicados.
  /// Un solo ID conserva el contrato v1 (`garments.estilo` sigue siendo texto).
  final String estilo;
  final String marca;

  /// Texto libre elegido manualmente; nunca impone reglas de combinación.
  final Set<String> clima;
  final Set<String> ocasiones;
  final bool esFavorita;

  /// P16 (RF-210): precarga el formulario desde la prenda existente sin
  /// inventar metadatos. `clima` se guarda como texto separado por comas y
  /// `color`/`color_dominante` conservan nombre exacto e ID estable.
  factory GarmentFormState.fromGarment(Garment garment) {
    final clima =
        garment.clima
            ?.split(',')
            .map((value) => value.trim())
            .where((value) => value.isNotEmpty) ??
        const <String>[];
    return GarmentFormState(
      photo: PreparedPhoto(
        localPath: '',
        storagePath: garment.photoPath,
        signedUrl: garment.photoUrl ?? '',
      ),
      categoria: garment.categoria,
      subcategoria: garment.subcategoria,
      nombreEtiqueta: garment.nombreEtiqueta ?? '',
      color: garment.color ?? '',
      colorId: garment.colorDominante,
      estilo: garment.estilo ?? '',
      marca: garment.marca ?? '',
      clima: clima.toSet(),
      ocasiones: garment.ocasiones.toSet(),
      esFavorita: garment.esFavorita,
    );
  }

  /// Catálogo cerrado acordado (ORQ/DIS), con IDs estables.
  static const String categoriaCalzado = 'calzado';
  static const List<String> categorias = <String>[
    'blusas-tops',
    'pantalones',
    'faldas',
    'shorts',
    'vestidos',
    'chaquetas',
    categoriaCalzado,
    'carteras',
    'accesorios',
  ];
  static const List<String> subcategoriasCalzado = <String>[
    'tenis',
    'tacones',
    'sandalias',
    'botas',
    'mocasines',
    'otros',
  ];

  /// Reutilización de catálogos ya aprobados en M1 (sin duplicarlos).
  static const List<String> estilos = ProfilePreferenceCatalog.estiloIds;
  static const List<String> colores = ProfilePreferenceCatalog.colorIds;

  /// Estampados manuales y subtipos viven en un único catálogo.
  static const List<String> patrones = SubcategoriaCatalog.patrones;
  static const List<String> subcategoriasAccesorios =
      SubcategoriaCatalog.accesorios;

  /// Clima: única fuente `GenerationOptions`. `lluvioso` sustituye al texto
  /// histórico `lluvia`; las filas antiguas se siguen leyendo y comparando.
  static Set<String> get climaSugerencias => GenerationOptions.climaIds.toSet();
  static List<GenerationOption> get climaOpciones => GenerationOptions.climas;

  /// TASK-040: el catálogo oficial DERCAS 6.1 es la única fuente de ocasiones.
  /// Se reutiliza `GenerationOptions` en lugar de declarar una segunda lista;
  /// la etiqueta visible viaja con el ID y nunca se muestra el ID al usuario.
  static List<GenerationOption> get ocasionesOpciones =>
      GenerationOptions.ocasiones;
  static Set<String> get ocasionSugerencias =>
      GenerationOptions.ocasionIds.toSet();

  /// Alias históricos de solo lectura (TASK-039/040): normalizan texto ya
  /// guardado al ID canónico **en memoria**. No crean un séptimo valor, no
  /// reescriben la fila y no se persisten como selección nueva.
  static const Map<String, String> ocasionAlias = <String, String>{
    'diario': 'salida_casual',
    'deporte': 'salida_casual',
  };

  static String ocasionCanonica(String valor) {
    final id = valor.trim().toLowerCase();
    return ocasionAlias[id] ?? id;
  }

  /// Todos los textos que equivalen a una ocasión canónica. `salida_casual`
  /// incluye los alias históricos; el resto conserva únicamente su propio ID.
  static Set<String> grupoOcasion(String id) {
    final canonico = ocasionCanonica(id);
    if (canonico != 'salida_casual') {
      return <String>{canonico};
    }
    return <String>{'salida_casual', 'diario', 'deporte'};
  }

  /// Normalización en memoria para el contexto del asistente: el texto
  /// histórico se compara como equivalente sin tocar la prenda guardada.
  static List<String> ocasionesCanonicas(Iterable<String> valores) {
    final vistos = <String>{};
    final resultado = <String>[];
    for (final valor in valores) {
      final canonico = ocasionCanonica(valor);
      if (vistos.add(canonico)) {
        resultado.add(canonico);
      }
    }
    return List<String>.unmodifiable(resultado);
  }

  /// Etiquetas visibles en español; el valor guardado sigue siendo el ID.
  static const Map<String, String> categoriaEtiquetas = <String, String>{
    'blusas-tops': 'Blusas y tops',
    'pantalones': 'Pantalones',
    'faldas': 'Faldas',
    'shorts': 'Shorts',
    'vestidos': 'Vestidos',
    'chaquetas': 'Chaquetas',
    categoriaCalzado: 'Calzado',
    'carteras': 'Carteras',
    'accesorios': 'Accesorios',
  };
  static const Map<String, String> subcategoriaEtiquetas =
      SubcategoriaCatalog.etiquetas;

  static String etiqueta(String id) {
    final subcategoria = SubcategoriaCatalog.etiqueta(id);
    return categoriaEtiquetas[id] ?? (subcategoria.isEmpty ? id : subcategoria);
  }

  /// Calzado → subtipo, accesorios → tipo/cabello, carteras → `cartera` y
  /// categorías base → estampado. Un único campo, sin valores duplicados.
  List<String> get subcategoriasDisponibles => categoria.trim().isEmpty
      ? const <String>[]
      : SubcategoriaCatalog.opcionesPara(categoria);

  /// IDs de estilo ya normalizados; `estilo` puede traer una lista separada
  /// por comas de una versión anterior del formulario.
  List<String> get estiloIds => ProfilePreferenceCatalog.normalizeEstilos(
    estilo.split(',').map((valor) => valor.trim()),
  );

  /// Todos los IDs separados por coma, tal como se persisten en `garments.estilo`
  /// (y en `estilos[]` cuando la base lo admite). Un solo ID conserva el
  /// contrato v1; recortar a `first` haría perder los estilos restantes.
  String? get estiloValue => estiloIds.isEmpty ? null : estiloIds.join(', ');
  List<String> get estilosValue => List<String>.unmodifiable(estiloIds);

  /// El estampado se guarda en `subcategoria` solo para categorías base.
  String? get patronValue {
    if (categoria == categoriaCalzado ||
        categoria == 'accesorios' ||
        categoria == 'carteras') {
      return null;
    }
    final id = SubcategoriaCatalog.canonico(subcategoria ?? '');
    return SubcategoriaCatalog.patrones.contains(id) ? id : null;
  }

  bool get isValid => validationError == null;

  String? get validationError =>
      categoria.trim().isEmpty ? WardrobeMessages.categoryRequired : null;

  static String? _nullable(String value) {
    final text = value.trim();
    return text.isEmpty ? null : text;
  }

  static Set<String> _cleanSet(Set<String> values) => Set<String>.unmodifiable(
    values.map((value) => value.trim()).where((value) => value.isNotEmpty),
  );

  String? get nombreEtiquetaValue => _nullable(nombreEtiqueta);

  /// El nombre exacto prevalece; el ID/slug queda como respaldo de filas
  /// antiguas que solo guardaron la paleta.
  String? get colorValue {
    final exact = _nullable(color);
    return exact ?? _nullable(colorId ?? '');
  }

  String? get colorDominante => _nullable(colorId ?? '');
  String? get marcaValue => _nullable(marca);

  /// `clima` es `text` en la base: se unen las opciones elegidas.
  String? get climaValue => clima.isEmpty ? null : _cleanSet(clima).join(', ');

  /// `ocasiones` es `text[]`: se envía la lista tal cual.
  List<String> get ocasionesValue =>
      _cleanSet(ocasiones).toList(growable: false);

  GarmentFormState copyWith({
    String? categoria,
    Object? subcategoria = _sentinel,
    String? nombreEtiqueta,
    String? color,
    Object? colorId = _sentinel,
    String? estilo,
    Object? estilos = _sentinel,
    String? marca,
    Object? clima = _sentinel,
    Object? ocasiones = _sentinel,
    bool? esFavorita,
  }) {
    final nextCategoria = categoria ?? this.categoria;
    final nextSubcategoria = identical(subcategoria, _sentinel)
        ? this.subcategoria
        : subcategoria as String?;
    final nextColorId = identical(colorId, _sentinel)
        ? this.colorId
        : colorId as String?;
    final nextEstilo = identical(estilos, _sentinel)
        ? (estilo ?? this.estilo)
        : ProfilePreferenceCatalog.normalizeEstilos(
            (estilos as Iterable<String>),
          ).join(', ');
    final nextClima = identical(clima, _sentinel)
        ? this.clima
        : _cleanSet(clima as Set<String>);
    final nextOcasiones = identical(ocasiones, _sentinel)
        ? this.ocasiones
        : _cleanSet(ocasiones as Set<String>);
    // Conservar solo si el valor es válido en la nueva categoría: al pasar de
    // calzado a accesorios (o a estampado) no queda un valor oculto.
    final effectiveSubcategoria = _normalizarSubcategoria(
      nextCategoria,
      nextSubcategoria,
    );
    return GarmentFormState(
      photo: photo,
      categoria: nextCategoria,
      subcategoria: effectiveSubcategoria,
      nombreEtiqueta: nombreEtiqueta ?? this.nombreEtiqueta,
      color: color ?? this.color,
      colorId: nextColorId,
      estilo: nextEstilo,
      marca: marca ?? this.marca,
      clima: nextClima,
      ocasiones: nextOcasiones,
      esFavorita: esFavorita ?? this.esFavorita,
    );
  }

  /// Normaliza la subcategoría según la categoría: en accesorios admite varios
  /// IDs canónicos separados por coma (incluido el valor general de cabello);
  /// en el resto se conserva un único valor válido del catálogo.
  static String? _normalizarSubcategoria(String categoria, String? valor) {
    if (valor == null || valor.trim().isEmpty) {
      return null;
    }
    if (categoria == 'accesorios') {
      final ids = SubcategoriaCatalog.separar(valor)
          .where(SubcategoriaCatalog.permitidosAccesorios.contains);
      return ids.isEmpty ? null : SubcategoriaCatalog.unir(ids);
    }
    final canonico = SubcategoriaCatalog.canonico(valor);
    return SubcategoriaCatalog.opcionesPara(categoria).contains(canonico)
        ? canonico
        : null;
  }

  static const Object _sentinel = Object();
}
