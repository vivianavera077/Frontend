/// Estado de búsqueda/filtros del armario (RF-213/RF-214, TASK-011;
/// RF-219/RF-221, TASK-013).
///
/// Ocho dimensiones independientes: las seis originales más `disponibilidad`
/// (RF-219) y `subcategoriaCalzado` (RF-221). Dentro de cada dimensión las
/// opciones se combinan con OR; entre dimensiones activas se combinan con AND.
/// Un valor ausente en la prenda solo la excluye cuando esa dimensión tiene
/// selección.
///
/// Es inmutable y usa únicamente `dart:core`: no importa `Garment`, Flutter ni
/// catálogos. La ViewModel traduce los campos de la prenda a `matches`.
class WardrobeFilterState {
  const WardrobeFilterState({
    this.categorias = const <String>{},
    this.colores = const <String>{},
    this.estilos = const <String>{},
    this.climas = const <String>{},
    this.ocasiones = const <String>{},
    this.favoritas,
    this.disponibilidad = const <String>{},
    this.subcategoriaCalzado = const <String>{},
    this.subcategorias = const <String>{},
  });

  static const String dimensionCategoria = 'categoria';
  static const String dimensionColor = 'color';
  static const String dimensionEstilo = 'estilo';
  static const String dimensionClima = 'clima';
  static const String dimensionOcasion = 'ocasion';
  static const String dimensionFavoritas = 'favoritas';

  /// RF-219: 7.ª dimensión (estados de `Disponibilidad`, OR intra-dimensión).
  static const String dimensionDisponibilidad = 'disponibilidad';

  /// RF-221: subcategorías cerradas de calzado; comparación exacta.
  static const String dimensionSubcategoriaCalzado = 'subcategoriaCalzado';

  /// TASK-044: estampados y subtipos de accesorio/cabello (catálogo único).
  static const String dimensionSubcategoria = 'subcategoria';

  /// ID estable del catálogo `GarmentFormState.categorias`. Se replica como
  /// literal para mantener este archivo libre de importaciones de catálogos.
  static const String _categoriaCalzado = 'calzado';

  final Set<String> categorias;
  final Set<String> colores;
  final Set<String> estilos;
  final Set<String> climas;
  final Set<String> ocasiones;

  /// `null` = dimensión inactiva; `true`/`false` = solo favoritas/otras.
  final bool? favoritas;

  /// RF-219: IDs canónicos de `Disponibilidad` seleccionados.
  final Set<String> disponibilidad;

  /// RF-221: IDs de `subcategoriasCalzado` seleccionados.
  final Set<String> subcategoriaCalzado;

  /// TASK-044: IDs del catálogo único de `subcategoria` seleccionados.
  final Set<String> subcategorias;

  bool get isActive =>
      categorias.isNotEmpty ||
      colores.isNotEmpty ||
      estilos.isNotEmpty ||
      climas.isNotEmpty ||
      ocasiones.isNotEmpty ||
      favoritas != null ||
      disponibilidad.isNotEmpty ||
      subcategoriaCalzado.isNotEmpty ||
      subcategorias.isNotEmpty;

  static const Object _sentinel = Object();

  WardrobeFilterState copyWith({
    Object? categorias = _sentinel,
    Object? colores = _sentinel,
    Object? estilos = _sentinel,
    Object? climas = _sentinel,
    Object? ocasiones = _sentinel,
    Object? favoritas = _sentinel,
    Object? disponibilidad = _sentinel,
    Object? subcategoriaCalzado = _sentinel,
    Object? subcategorias = _sentinel,
  }) {
    Set<String> pick(Object? value, Set<String> previous) =>
        identical(value, _sentinel)
        ? previous
        : Set<String>.unmodifiable(value as Iterable<String>);
    return WardrobeFilterState(
      categorias: pick(categorias, this.categorias),
      colores: pick(colores, this.colores),
      estilos: pick(estilos, this.estilos),
      climas: pick(climas, this.climas),
      ocasiones: pick(ocasiones, this.ocasiones),
      favoritas: identical(favoritas, _sentinel)
          ? this.favoritas
          : favoritas as bool?,
      disponibilidad: pick(disponibilidad, this.disponibilidad),
      subcategoriaCalzado: pick(subcategoriaCalzado, this.subcategoriaCalzado),
      subcategorias: pick(subcategorias, this.subcategorias),
    );
  }

  /// Alterna un valor dentro de su dimensión (multi-selección).
  ///
  /// En `favoritas`, [value] es `'true'` o `'false'`; volver a elegir el valor
  /// activo deja la dimensión inactiva (`null`).
  WardrobeFilterState toggle(String dimension, String value) {
    if (dimension == dimensionFavoritas) {
      final parsed = bool.tryParse(value.toLowerCase().trim());
      return parsed == null ? this : toggleFavoritas(parsed);
    }
    Set<String> current;
    switch (dimension) {
      case dimensionCategoria:
        current = categorias;
      case dimensionColor:
        current = colores;
      case dimensionEstilo:
        current = estilos;
      case dimensionClima:
        current = climas;
      case dimensionOcasion:
        current = ocasiones;
      case dimensionDisponibilidad:
        current = disponibilidad;
      case dimensionSubcategoriaCalzado:
        current = subcategoriaCalzado;
      case dimensionSubcategoria:
        current = subcategorias;
      default:
        return this;
    }
    final next = Set<String>.from(current);
    if (!next.remove(value)) {
      next.add(value);
    }
    return _withSet(dimension, Set<String>.unmodifiable(next));
  }

  WardrobeFilterState toggleFavoritas(bool value) =>
      copyWith(favoritas: favoritas == value ? null : value);

  /// Estado inicial: ninguna dimensión activa.
  WardrobeFilterState clear() => const WardrobeFilterState();

  WardrobeFilterState _withSet(String dimension, Set<String> values) {
    switch (dimension) {
      case dimensionCategoria:
        return copyWith(categorias: values);
      case dimensionColor:
        return copyWith(colores: values);
      case dimensionEstilo:
        return copyWith(estilos: values);
      case dimensionClima:
        return copyWith(climas: values);
      case dimensionOcasion:
        return copyWith(ocasiones: values);
      case dimensionDisponibilidad:
        return copyWith(disponibilidad: values);
      case dimensionSubcategoriaCalzado:
        return copyWith(subcategoriaCalzado: values);
      case dimensionSubcategoria:
        return copyWith(subcategorias: values);
      default:
        return this;
    }
  }

  static Set<String> _normalized(Iterable<String> values) =>
      Set<String>.unmodifiable(
        values
            .map((value) => value.toLowerCase().trim())
            .where((value) => value.isNotEmpty),
      );

  static String _normalizedValue(String? value) =>
      value == null ? '' : value.toLowerCase().trim();

  static bool _contains(Set<String> selected, String? raw) {
    final value = _normalizedValue(raw);
    return value.isNotEmpty && _normalized(selected).contains(value);
  }

  /// OR intra-dimensión, AND entre dimensiones. `color` es el nombre exacto
  /// (incluye personalizados) y `colorDominante` el ID/slug de la paleta.
  bool matches({
    required String categoria,
    String? color,
    String? colorDominante,
    String? estilo,
    Iterable<String> estilos = const <String>[],
    String? clima,
    Iterable<String> ocasiones = const <String>[],
    bool esFavorita = false,
    String? estadoDisponibilidad,
    String? subcategoria,
  }) {
    if (categorias.isNotEmpty && !_contains(categorias, categoria)) {
      return false;
    }

    if (colores.isNotEmpty) {
      final selected = _normalized(colores);
      if (!selected.contains(_normalizedValue(color)) &&
          !selected.contains(_normalizedValue(colorDominante))) {
        return false;
      }
    }

    if (this.estilos.isNotEmpty) {
      final seleccionados = _normalized(this.estilos);
      final valores = <String>{
        ..._normalized(estilos),
        if (estilo != null && estilo.trim().isNotEmpty)
          ..._normalized(estilo.split(',')),
      };
      if (!valores.intersection(seleccionados).isNotEmpty) {
        return false;
      }
    }

    if (climas.isNotEmpty) {
      final selected = _normalized(climas);
      final values = clima == null
          ? const <String>{}
          : clima
                .split(',')
                .map((value) => value.toLowerCase().trim())
                .where((value) => value.isNotEmpty)
                .toSet();
      if (!values.intersection(selected).isNotEmpty) {
        return false;
      }
    }

    if (this.ocasiones.isNotEmpty) {
      final selected = _normalized(this.ocasiones);
      if (!_normalized(ocasiones).intersection(selected).isNotEmpty) {
        return false;
      }
    }

    if (favoritas != null && esFavorita != favoritas) {
      return false;
    }

    // RF-219: estado legible; la OR intra-dimensión usa los IDs canónicos.
    if (disponibilidad.isNotEmpty &&
        !_contains(disponibilidad, estadoDisponibilidad)) {
      return false;
    }

    // RF-221: solo aplica a calzado y la comparación es EXACTA sobre el ID
    // guardado: `botas` nunca satisface `tacones` ni un prefijo/sufijo.
    if (subcategoriaCalzado.isNotEmpty) {
      if (_normalizedValue(categoria) != _categoriaCalzado) {
        return false;
      }
      if (!_normalized(subcategoriaCalzado)
          .contains(_normalizedValue(subcategoria))) {
        return false;
      }
    }

    // TASK-044: comparación exacta contra el ID canónico del catálogo único.
    // Sirve tanto para estampados de categorías base como para subtipos de
    // accesorio/cabello; no crea valores nuevos ni cruza categorías.
    if (subcategorias.isNotEmpty && !_contains(subcategorias, subcategoria)) {
      return false;
    }

    return true;
  }

  /// Un chip por valor seleccionado, con su dimensión para poder quitarlo.
  List<WardrobeFilterChip> activeChips() {
    final chips = <WardrobeFilterChip>[
      for (final value in categorias)
        WardrobeFilterChip(dimension: dimensionCategoria, value: value),
      for (final value in colores)
        WardrobeFilterChip(dimension: dimensionColor, value: value),
      for (final value in estilos)
        WardrobeFilterChip(dimension: dimensionEstilo, value: value),
      for (final value in climas)
        WardrobeFilterChip(dimension: dimensionClima, value: value),
      for (final value in ocasiones)
        WardrobeFilterChip(dimension: dimensionOcasion, value: value),
      for (final value in disponibilidad)
        WardrobeFilterChip(dimension: dimensionDisponibilidad, value: value),
      for (final value in subcategoriaCalzado)
        WardrobeFilterChip(
          dimension: dimensionSubcategoriaCalzado,
          value: value,
        ),
      for (final value in subcategorias)
        WardrobeFilterChip(dimension: dimensionSubcategoria, value: value),
    ];
    if (favoritas != null) {
      chips.add(
        WardrobeFilterChip(
          dimension: dimensionFavoritas,
          value: favoritas! ? 'true' : 'false',
        ),
      );
    }
    return List<WardrobeFilterChip>.unmodifiable(chips);
  }
}

/// Chip activo: [dimension] identifica la dimensión y [value] el valor elegido.
class WardrobeFilterChip {
  const WardrobeFilterChip({required this.dimension, required this.value});

  final String dimension;
  final String value;

  @override
  bool operator ==(Object other) =>
      other is WardrobeFilterChip &&
      other.dimension == dimension &&
      other.value == value;

  @override
  int get hashCode => Object.hash(dimension, value);

  @override
  String toString() => 'WardrobeFilterChip($dimension: $value)';
}
