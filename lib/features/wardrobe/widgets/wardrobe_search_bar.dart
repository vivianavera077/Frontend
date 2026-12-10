// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';

/// Buscador redondeado de «Mi armario» (TASK-105/TASK-164/TASK-176/TASK-203).
///
/// Lupa a la izquierda, placeholder existente y, a la derecha, solo la acción
/// de limpiar cuando hay texto. El filtro no se repite aquí: los chips de
/// categoría y «Favoritos» de la fila inferior ya filtran el armario. Old
/// Money: fondo blanco y bordes dorados suaves. No consulta datos por su
/// cuenta.
class WardrobeSearchBar extends StatefulWidget {
  const WardrobeSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  State<WardrobeSearchBar> createState() => _WardrobeSearchBarState();
}

class _WardrobeSearchBarState extends State<WardrobeSearchBar> {
  void _clear() {
    widget.controller.clear();
    widget.onChanged('');
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Semantics(
            label: 'Buscar por nombre o categoría',
            child: TextField(
              key: const ValueKey<String>('wardrobe-search-field'),
              controller: widget.controller,
              onChanged: widget.onChanged,
              textInputAction: TextInputAction.search,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: StyleMateColors.oldMoneyText,
              ),
              decoration: InputDecoration(
                hintText: 'Buscar por nombre o categoría',
                hintStyle: TextStyle(
                  color: StyleMateColors.oldMoneyMuted.withValues(alpha: 0.85),
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                ),
                prefixIcon: const Icon(
                  flutter.Icons.search,
                  color: StyleMateColors.oldMoneyText,
                  size: 20,
                ),
                suffixIconConstraints: const BoxConstraints(
                  minWidth: 0,
                  minHeight: 0,
                ),
                suffixIcon: widget.controller.text.isEmpty
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: IconButton(
                          key: const ValueKey<String>('wardrobe-search-clear'),
                          tooltip: 'Limpiar búsqueda',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            flutter.Icons.close,
                            color: StyleMateColors.oldMoneyMuted,
                            size: 18,
                          ),
                          onPressed: _clear,
                        ),
                      ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide(
                    color: StyleMateColors.oldMoneyGold.withValues(alpha: 0.5),
                    width: 1,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide(
                    color: StyleMateColors.oldMoneyGold.withValues(alpha: 0.5),
                    width: 1,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: const BorderSide(
                    color: StyleMateColors.oldMoneyGold,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
