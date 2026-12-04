import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Colección editorial responsive; no es una lista administrativa.
///
/// En pantallas amplias usa una composición tipo flat lay, en pantallas estrechas
/// conserva una sola columna. No recorta acciones ni requiere altura fija.
class WardrobeCollection extends StatelessWidget {
  const WardrobeCollection({
    super.key,
    required this.children,
    this.title,
    this.subtitle,
    this.spacing = StyleMateTheme.spaceM12,
  });

  final List<Widget> children;
  final String? title;
  final String? subtitle;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (title != null && title!.isNotEmpty) ...<Widget>[
            Text(
              title!,
              style: Theme.of(context).textTheme.titleMedium,
              softWrap: true,
            ),
            SizedBox(height: spacing),
          ],
          if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
            Text(
              subtitle!,
              style: Theme.of(context).textTheme.bodyMedium,
              softWrap: true,
            ),
            SizedBox(height: spacing),
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              final available = constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : 320.0;
              final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final columns = available >= 600 && textScale <= 1.2 ? 2 : 1;
              final childWidth = columns == 1
                  ? available
                  : (available - spacing) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: <Widget>[
                  for (final child in children)
                    SizedBox(width: childWidth, child: child),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
