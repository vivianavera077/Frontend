import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Chip de catálogo accesible; la etiqueta nunca se trunca y no es no-op.
class StyleMateCatalogChip extends StatelessWidget {
  const StyleMateCatalogChip({
    super.key,
    required this.value,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.avatar,
    this.semanticsLabel,
    this.focusNode,
    this.enabled = true,
  });

  final String value;
  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final Widget? avatar;
  final String? semanticsLabel;
  final FocusNode? focusNode;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Semantics(
        button: true,
        selected: selected,
        enabled: enabled,
        label: semanticsLabel ?? label,
        excludeSemantics: true,
        child: ConstrainedBox(
          key: ValueKey<String>(value),
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: ChoiceChip(
            key: ValueKey<String>('chip-$value'),
            avatar: avatar,
            label: Text(
              label,
              softWrap: true,
              overflow: TextOverflow.visible,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontSize: 14,
                color: enabled
                    ? StyleMateTheme.contrast
                    : StyleMateTheme.disabledForeground,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
            selected: selected,
            onSelected: enabled ? onSelected : null,
            focusNode: focusNode,
            showCheckmark: true,
            checkmarkColor: StyleMateTheme.contrast,
            backgroundColor: StyleMateTheme.complementary,
            disabledColor: StyleMateTheme.disabledBackground,
            selectedColor: StyleMateTheme.secondary,
            side: BorderSide(
              color: !enabled
                  ? StyleMateTheme.line
                  : selected
                  ? StyleMateTheme.tertiary
                  : StyleMateTheme.line,
              width: selected ? 1.5 : 1,
            ),
            labelPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 4,
            ),
            materialTapTargetSize: MaterialTapTargetSize.padded,
            visualDensity: VisualDensity.standard,
          ),
        ),
      ),
    );
  }
}
