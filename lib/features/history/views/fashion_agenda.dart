import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_surface.dart';

/// Marco editorial de la agenda de moda; no cambia estados ni fechas.
class FashionAgenda extends StatelessWidget {
  const FashionAgenda({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
  });

  final Widget child;
  final String? title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return StyleMateSurface(
      border: false,
      padding: const EdgeInsets.all(StyleMateTheme.spaceS8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (title != null && title!.isNotEmpty)
            Text(
              title!,
              style: Theme.of(context).textTheme.titleMedium,
              softWrap: true,
            ),
          if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
            const SizedBox(height: StyleMateTheme.spaceXs4),
            Text(
              subtitle!,
              style: Theme.of(context).textTheme.bodyMedium,
              softWrap: true,
            ),
          ],
          if (title != null && title!.isNotEmpty ||
              subtitle != null && subtitle!.isNotEmpty)
            const SizedBox(height: StyleMateTheme.spaceM12),
          Expanded(child: child),
        ],
      ),
    );
  }
}
