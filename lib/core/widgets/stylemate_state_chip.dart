import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Estado con texto, icono, forma y semántica; nunca color como único indicio.
class StyleMateStateChip extends StatelessWidget {
  const StyleMateStateChip({
    super.key,
    required this.label,
    this.icon,
    this.selected = false,
    this.color,
    this.semanticLabel,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? StyleMateTheme.primary;
    return Semantics(
      container: true,
      selected: selected,
      label: semanticLabel ?? label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 32, minWidth: 48),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? StyleMateTheme.secondary
              : StyleMateTheme.complementary,
          borderRadius: BorderRadius.circular(StyleMateTheme.radiusPill),
          border: Border.all(color: accent, width: selected ? 2 : 1),
        ),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: <Widget>[
            if (icon != null)
              Icon(icon, size: 16, color: StyleMateTheme.contrast),
            Text(
              label,
              softWrap: true,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: StyleMateTheme.contrast,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
