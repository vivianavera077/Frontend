// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/models/wardrobe_filter_state.dart';

/// Fila horizontal desplazable de filtros por categoría (TASK-105/159/203).
///
/// «Todo» retira los filtros de categoría activos, «Favoritos» alterna la
/// dimensión `favoritas` ya existente y cada categoría se alterna con la misma
/// lógica del ViewModel. Solo cambia la presentación: el estado sigue viviendo
/// en [WardrobeFilterState].
class WardrobeCategoryCarousel extends StatelessWidget {
  const WardrobeCategoryCarousel({
    super.key,
    required this.filters,
    required this.onCategoryTap,
    required this.onTodo,
    required this.onFavoritas,
  });

  final WardrobeFilterState filters;
  final ValueChanged<String> onCategoryTap;

  /// Quita los filtros de categoría activos (sin tocar el resto).
  final VoidCallback onTodo;

  /// Alterna «solo favoritas» con la dimensión existente del filtro.
  final VoidCallback onFavoritas;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      child: Row(
        children: <Widget>[
          _CategoryFilterChip(
            id: 'todo',
            label: 'Todo',
            selected: filters.categorias.isEmpty,
            onSelected: (_) => onTodo(),
          ),
          const SizedBox(width: 8),
          _FavoritasFilterChip(
            selected: filters.favoritas == true,
            onSelected: (_) => onFavoritas(),
          ),
          const SizedBox(width: 8),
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
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          // Old Money: el dorado es claro, así que el texto va oscuro para
          // conservar contraste accesible también en el chip seleccionado.
          color: StyleMateColors.oldMoneyText,
        ),
        backgroundColor: StyleMateColors.oldMoneyCream,
        selectedColor: StyleMateColors.oldMoneyGold,
        checkmarkColor: StyleMateColors.oldMoneyText,
        showCheckmark: false,
        side: BorderSide(
          color: selected
              ? StyleMateColors.oldMoneyGold
              : StyleMateColors.oldMoneyLine,
          width: selected ? 1.5 : 1,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
    );
  }
}

/// Chip «Favoritos»: usa la dimensión `favoritas` existente y se marca con el
/// mismo dorado que el resto para que el estado activo sea inequívoco.
class _FavoritasFilterChip extends StatelessWidget {
  const _FavoritasFilterChip({
    required this.selected,
    required this.onSelected,
  });

  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Favoritos ${selected ? 'seleccionada' : ''}',
      child: FilterChip(
        key: const ValueKey<String>('wardrobe-favoritos-chip'),
        avatar: Icon(
          selected ? flutter.Icons.favorite : flutter.Icons.favorite_border,
          size: 16,
          color: StyleMateColors.oldMoneyText,
        ),
        label: const Text('Favoritos'),
        selected: selected,
        onSelected: onSelected,
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: StyleMateColors.oldMoneyText,
        ),
        backgroundColor: StyleMateColors.oldMoneyCream,
        selectedColor: StyleMateColors.oldMoneyGold,
        showCheckmark: false,
        side: BorderSide(
          color: selected
              ? StyleMateColors.oldMoneyGold
              : StyleMateColors.oldMoneyLine,
          width: selected ? 1.5 : 1,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
    );
  }
}
