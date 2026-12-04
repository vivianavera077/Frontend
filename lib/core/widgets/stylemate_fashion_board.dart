import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_surface.dart';

enum StyleMateFashionBoardStyle { moodboard, flatLay, editorial }

/// Mesa/moodboard/flat lay visual sobre piezas reales ya proporcionadas.
///
/// No persiste, no genera imágenes, no oculta accesorios, no recorta textos y
/// no añade acciones. Las piezas conservan sus propios controles y semántica.
class StyleMateFashionBoard extends StatelessWidget {
  const StyleMateFashionBoard({
    super.key,
    required this.children,
    this.title,
    this.semanticLabel,
    this.style = StyleMateFashionBoardStyle.moodboard,
    this.spacing = StyleMateTheme.spaceM12,
    this.padding = const EdgeInsets.all(StyleMateTheme.spaceL16),
  });

  final List<Widget> children;
  final String? title;
  final String? semanticLabel;
  final StyleMateFashionBoardStyle style;
  final double spacing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: semanticLabel ?? title,
      child: StyleMateSurface(
        padding: padding,
        color: StyleMateTheme.complementary,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (title != null && title!.trim().isNotEmpty) ...<Widget>[
              Text(
                title!,
                style: Theme.of(context).textTheme.titleMedium,
                softWrap: true,
              ),
              SizedBox(height: spacing),
            ],
            LayoutBuilder(
              builder: (context, constraints) => Wrap(
                spacing: spacing,
                runSpacing: spacing,
                crossAxisAlignment: WrapCrossAlignment.start,
                children: <Widget>[
                  for (final child in children)
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth.isFinite
                            ? constraints.maxWidth
                            : 320,
                      ),
                      child: child,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
