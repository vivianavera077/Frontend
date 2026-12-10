import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Cuadrícula uniforme de 2 columnas para «Mi armario» (TASK-105).
class WardrobeCollection extends StatelessWidget {
  const WardrobeCollection({
    super.key,
    required this.children,
    this.featured,
    this.title,
    this.subtitle,
    this.spacing = 12.0,
  });

  /// Conservado por compatibilidad opcional de API, ya no se destaca diferente.
  final Widget? featured;
  final List<Widget> children;
  final String? title;
  final String? subtitle;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final allItems = <Widget>[...children];
    if (featured != null) {
      allItems.insert(0, featured!);
    }

    return Semantics(
      container: true,
      label: title ?? 'Mi armario',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (title != null && title!.isNotEmpty) ...<Widget>[
            Text(
              title!,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
              softWrap: true,
            ),
            SizedBox(height: spacing / 2),
          ],
          if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
            Text(
              subtitle!,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: Colors.grey[600],
              ),
              softWrap: true,
            ),
            SizedBox(height: spacing),
          ],
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: allItems.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: spacing,
              mainAxisSpacing: spacing,
              childAspectRatio: 0.65,
            ),
            itemBuilder: (context, index) => allItems[index],
          ),
        ],
      ),
    );
  }
}
