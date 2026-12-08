// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';

/// Buscador minimalista de «Mi armario» (TASK-105). La elección de categoría
/// vive en el carrusel de chips bajo el buscador; no hay botón «Filtrar».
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
                color: Color(0xFF2E1A47),
              ),
              decoration: InputDecoration(
                hintText: 'Buscar por nombre o categoría',
                hintStyle: TextStyle(
                  color: Colors.grey[500],
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                ),
                prefixIcon: const Icon(
                  flutter.Icons.search,
                  color: Color(0xFF4A148C),
                  size: 20,
                ),
                suffixIcon: widget.controller.text.isEmpty
                    ? null
                    : IconButton(
                        key: const ValueKey<String>('wardrobe-search-clear'),
                        tooltip: 'Limpiar búsqueda',
                        icon: Icon(
                          flutter.Icons.close,
                          color: Colors.grey[600],
                          size: 20,
                        ),
                        onPressed: _clear,
                      ),
                filled: true,
                fillColor: Colors.grey[100],
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide(
                    color: Colors.grey.shade200,
                    width: 1,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide(
                    color: Colors.grey.shade200,
                    width: 1,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: const BorderSide(
                    color: Color(0xFFB39DDB),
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
