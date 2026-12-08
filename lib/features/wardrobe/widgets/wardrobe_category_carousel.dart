import 'package:material_ui/material_ui.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/models/wardrobe_filter_state.dart';

/// Carrusel horizontal minimalista con FilterChips de fondo blanco (TASK-105).
class WardrobeCategoryCarousel extends StatelessWidget {
  const WardrobeCategoryCarousel({
    super.key,
    required this.filters,
    required this.onCategoryTap,
  });

  final WardrobeFilterState filters;
  final ValueChanged<String> onCategoryTap;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      child: Row(
        children: <Widget>[
          for (final id in GarmentFormState.categorias) ...<Widget>[
            _CategoryFilterChip(
              id: id,
              label: GarmentFormState.etiqueta(id),
              selected: filters.categorias.contains(id),
              onSelected: (_) => onCategoryTap(id),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _CategoryFilterChip extends StatelessWidget {
  const _CategoryFilterChip({
    required this.id,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String id;
  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label ${selected ? 'seleccionada' : ''}',
      child: FilterChip(
        key: ValueKey<String>('wardrobe-category-chip-$id'),
        label: Text(label),
        selected: selected,
        onSelected: onSelected,
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? const Color(0xFF4A148C) : Colors.grey[800],
        ),
        backgroundColor: Colors.white,
        selectedColor: const Color(0xFFEDE7F6),
        checkmarkColor: const Color(0xFF4A148C),
        showCheckmark: false,
        side: BorderSide(
          color: selected ? const Color(0xFFB39DDB) : Colors.grey.shade300,
          width: selected ? 1.5 : 1.0,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
    );
  }
}
