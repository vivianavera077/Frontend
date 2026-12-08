// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/core/widgets/stylemate_overlays.dart';

/// Opción de un desplegado personalizado: solo se ve la etiqueta, viaja el ID.
class StyleMateSelectOption {
  const StyleMateSelectOption({required this.id, required this.label});

  final String id;
  final String label;
}

/// Desplegado custom visual y compacto: elige una opción del catálogo en una
/// hoja inferior segura. Nunca expone texto libre ni IDs internos como entrada.
/// Conserva el valor actual mientras la hoja está abierta y solo notifica al
/// elegir una distinta. `null` representa «ninguno» inicialmente.
class StyleMateSelect extends StatelessWidget {
  const StyleMateSelect({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.label,
    this.hint,
    this.semanticLabel,
    this.enabled = true,
  });

  final String? value;
  final List<StyleMateSelectOption> items;
  final ValueChanged<String?> onChanged;
  final String? label;
  final String? hint;
  final String? semanticLabel;
  final bool enabled;

  Future<void> _abrir(BuildContext context) async {
    if (!enabled || items.isEmpty) {
      return;
    }
    final resultado = await showStyleMateBottomSheet<String?>(
      context: context,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if ((label ?? '').isNotEmpty) ...<Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                label!,
                style: Theme.of(sheetContext).textTheme.labelMedium,
              ),
            ),
          ],
          for (final opcion in items) ...<Widget>[
            const SizedBox(height: 8),
            StyleMateCatalogChip(
              value: opcion.id,
              label: opcion.label,
              semanticsLabel: 'Seleccionar ${opcion.label}',
              selected: opcion.id == value,
              enabled: enabled,
              onSelected: (_) => Navigator.of(sheetContext).pop(opcion.id),
            ),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
    if (resultado != null && resultado != value) {
      onChanged(resultado);
    }
  }

  String? _textoSeleccionado() {
    if (value == null || value!.isEmpty) {
      return null;
    }
    for (final opcion in items) {
      if (opcion.id == value) {
        return opcion.label;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final texto = _textoSeleccionado();
    final tieneSeleccion = texto != null && texto.isNotEmpty;

    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel ?? (label ?? (tieneSeleccion ? texto : hint ?? '')),
      hint:
          enabled
              ? 'Toca para elegir ${(label ?? 'una opción').toLowerCase()}'
              : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(StyleMateTheme.radiusM12),
        onTap: enabled ? () => _abrir(context) : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: enabled ? StyleMateColors.surface : StyleMateColors.disabled,
            borderRadius: BorderRadius.circular(StyleMateTheme.radiusM12),
            border: Border.all(
              color:
                  enabled
                      ? (tieneSeleccion
                          ? StyleMateTheme.primary
                          : StyleMateTheme.line)
                      : StyleMateColors.disabledBorder,
              width: StyleMateTheme.borderWidth,
            ),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  texto ?? (hint ?? ''),
                  softWrap: true,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color:
                        tieneSeleccion
                            ? StyleMateTheme.contrast
                            : StyleMateColors.textSecondary,
                    fontWeight:
                        tieneSeleccion ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                flutter.Icons.keyboard_arrow_down,
                size: 20,
                color: enabled ? StyleMateTheme.primary : StyleMateColors.disabledText,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
