import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/widgets/stylemate_fashion_board.dart';

/// Dashboard interno sobre agregados reales, sin glosario ni servicio externo.
class StyleMateDashboard extends StatelessWidget {
  const StyleMateDashboard({
    super.key,
    required this.children,
    this.title,
    this.subtitle,
  });

  final List<Widget> children;
  final String? title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => StyleMateFashionBoard(
    title: title,
    semanticLabel: title,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
    children: <Widget>[
      if (subtitle != null && subtitle!.isNotEmpty)
        Text(
          subtitle!,
          style: Theme.of(context).textTheme.bodyMedium,
          softWrap: true,
        ),
      ...children,
    ],
  );
}
