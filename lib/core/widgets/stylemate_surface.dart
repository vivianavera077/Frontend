import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Superficie editorial sin obligar a convertir todo en una lista de tarjetas.
class StyleMateSurface extends StatelessWidget {
  const StyleMateSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(StyleMateTheme.spaceL16),
    this.margin = EdgeInsets.zero,
    this.elevation = StyleMateTheme.elevationCard,
    this.border = true,
    this.borderColor,
    this.radius = StyleMateTheme.radiusXL16,
    this.color = StyleMateTheme.complementary,
    this.semanticLabel,
    this.header = false,
    this.constraints,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double elevation;
  final bool border;
  final Color? borderColor;
  final double radius;
  final Color color;
  final String? semanticLabel;
  final bool header;
  final BoxConstraints? constraints;

  @override
  Widget build(BuildContext context) {
    final surface = Container(
      margin: margin,
      constraints: constraints,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: border
            ? Border.all(
                color: borderColor ?? StyleMateTheme.cardBorder,
                width: StyleMateTheme.borderWidth,
              )
            : null,
        boxShadow: elevation <= 0
            ? null
            : <BoxShadow>[
                BoxShadow(
                  color: StyleMateTheme.contrast.withValues(alpha: 0.06),
                  blurRadius: elevation * 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Padding(padding: padding, child: child),
    );

    final labelled = semanticLabel == null
        ? surface
        : Semantics(
            container: true,
            label: semanticLabel,
            header: header,
            child: surface,
          );
    return labelled;
  }
}
