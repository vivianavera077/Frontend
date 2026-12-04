import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_surface.dart';

/// Tarjeta editorial; no se usa como sustituto de una acción real.
class StyleMateCard extends StatelessWidget {
  const StyleMateCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(StyleMateTheme.cardPadding),
    this.margin = EdgeInsets.zero,
    this.semanticLabel,
    this.onTap,
    this.borderColor,
    this.color = StyleMateTheme.complementary,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final String? semanticLabel;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final content = StyleMateSurface(
      padding: padding,
      margin: margin,
      borderColor: borderColor,
      color: color,
      semanticLabel: onTap == null ? semanticLabel : null,
      child: child,
    );

    Widget result = content;
    if (onTap != null) {
      result = Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(StyleMateTheme.radiusXL16),
          focusColor: StyleMateTheme.contrast.withValues(alpha: 0.12),
          hoverColor: StyleMateTheme.primary.withValues(alpha: 0.06),
          child: result,
        ),
      );
      result = Semantics(
        container: true,
        button: true,
        label: semanticLabel,
        child: result,
      );
    }
    return result;
  }
}
