// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/models/wardrobe_filter_state.dart';
import 'package:stylemate/features/wardrobe/widgets/wardrobe_painters.dart';

/// BottomSheet «Refinar armario» / «Encuentra tus prendas más fácil».
///
/// Edita una copia de [WardrobeFilterState] (estado real, no local) y solo
/// aplica al confirmar con «Ver resultados (N)». Volver o descartar no pierde
/// la selección actual de la pantalla.
///
/// Simplificación TASK-105: el filtro se reduce a categoría; el resto de
/// grupos se retira de la interfaz por solicitud de la usuaria.
class WardrobeFilterBottomSheet extends StatefulWidget {
  const WardrobeFilterBottomSheet({
    super.key,
    required this.currentFilters,
    required this.garments,
    required this.query,
    required this.onApply,
  });

  final WardrobeFilterState currentFilters;
  final List<Garment> garments;
  final String query;
  final void Function(WardrobeFilterState) onApply;

  @override
  State<WardrobeFilterBottomSheet> createState() =>
      _WardrobeFilterBottomSheetState();
}

class _WardrobeFilterBottomSheetState
    extends State<WardrobeFilterBottomSheet> {
  late WardrobeFilterState _candidate;

  @override
  void initState() {
    super.initState();
    _candidate = widget.currentFilters;
  }

  void _toggle(String dimension, String value) {
    setState(() {
      _candidate = _candidate.toggle(dimension, value);
    });
  }

  void _clear() {
    setState(() {
      _candidate = _candidate.clear();
    });
  }

  /// Conteo real de prendas que coincidirían con la copia de filtros y la
  /// búsqueda actual (sin inventar datos).
  int _visibleCount() {
    final q = widget.query.toLowerCase().trim();
    return widget.garments.where((g) {
      final nombre = (g.nombreEtiqueta ?? '').toLowerCase();
      final categoria = g.categoria.toLowerCase();
      if (q.isNotEmpty && !nombre.contains(q) && !categoria.contains(q)) {
        return false;
      }
      return _candidate.matches(
        categoria: g.categoria,
        color: g.color,
        colorDominante: g.colorDominante,
        estilo: g.estilo,
        estilos: g.estilosIds,
        clima: g.clima,
        ocasiones: g.ocasiones,
        esFavorita: g.esFavorita,
        estadoDisponibilidad: g.disponibilidad,
        subcategoria: g.subcategoria,
      );
    }).length;
  }

  List<Widget> _categoryChips() {
    return <Widget>[
      for (final id in GarmentFormState.categorias)
        StyleMateCatalogChip(
          value: 'filter-${WardrobeFilterState.dimensionCategoria}-$id',
          label: GarmentFormState.etiqueta(id),
          selected: _candidate.categorias.contains(id),
          onSelected: (_) => _toggle(
            WardrobeFilterState.dimensionCategoria,
            id,
          ),
        ),
    ];
  }

  Widget _group({
    required String title,
    required IconData icon,
    required List<Widget> chips,
  }) {
    return StyleMateCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Row(
              children: <Widget>[
                Icon(icon, size: 18, color: StyleMateTheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Wrap(spacing: 6, runSpacing: 6, children: chips),
          ),
        ],
      ),
    );
  }

  /// Simplificación TASK-105: el filtro se reduce a categoría. El resto de
  /// grupos se retira de la interfaz por solicitud de la usuaria.
  Widget _groups() {
    return _group(
      title: 'Categoría',
      icon: flutter.Icons.category_outlined,
      chips: _categoryChips(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Center(
                  child: SizedBox(
                    height: 22,
                    child: CustomPaint(
                      size: const Size(120, 22),
                      painter: const WardrobeSheetAccentPainter(),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Refinar armario',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: StyleMateTheme.contrast,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Encuentra tus prendas más fácil',
                  style: TextStyle(
                    fontSize: 14,
                    color: StyleMateTheme.muted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: _groups(),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: <Widget>[
                TextButton(
                  onPressed: _clear,
                  child: const Text('Limpiar'),
                ),
                const Spacer(),
                StyleMateButton(
                  key: const ValueKey<String>('wardrobe-filter-apply'),
                  label: 'Ver resultados (${_visibleCount()})',
                  onPressed: () => widget.onApply(_candidate),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
