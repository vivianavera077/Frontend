import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';

/// Indicador real con unidad, periodo, definición y fuente cuando existen.
class StyleMateKpiCard extends StatelessWidget {
  const StyleMateKpiCard({
    super.key,
    required this.title,
    required this.value,
    this.description,
    this.icon,
    this.unit,
    this.period,
    this.source,
    this.definition,
  });

  final String title;
  final String value;
  final String? description;
  final IconData? icon;
  final String? unit;
  final String? period;
  final String? source;
  final String? definition;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final details = <String>[
      if (description != null && description!.isNotEmpty) description!,
      // La unidad se muestra una sola vez, junto al valor.
      if (period != null && period!.isNotEmpty) period!,
      if (definition != null && definition!.isNotEmpty) definition!,
      if (source != null && source!.isNotEmpty) source!,
    ].join(' · ');
    return Semantics(
      container: true,
      label: <String>[
        title,
        value,
        details,
      ].where((part) => part.isNotEmpty).join(', '),
      child: SizedBox(
        width: double.infinity,
        child: StyleMateCard(
          padding: const EdgeInsets.all(StyleMateTheme.spaceM12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.labelMedium,
                      softWrap: true,
                    ),
                  ),
                  if (icon != null) ...<Widget>[
                    const SizedBox(width: StyleMateTheme.spaceS8),
                    Icon(icon, size: 20, color: StyleMateTheme.primary),
                  ],
                ],
              ),
              const SizedBox(height: StyleMateTheme.spaceS8),
              Text(
                value,
                style: StyleMateTypography.typeStat.copyWith(
                  color: StyleMateTheme.contrast,
                ),
                softWrap: true,
              ),
              if (unit != null && unit!.isNotEmpty) ...<Widget>[
                const SizedBox(height: StyleMateTheme.spaceXs4),
                Text(unit!, style: theme.textTheme.bodySmall),
              ],
              if (details.isNotEmpty) ...<Widget>[
                const SizedBox(height: StyleMateTheme.spaceS8),
                Text(details, style: theme.textTheme.bodySmall, softWrap: true),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

typedef StyleMateKpi = StyleMateKpiCard;
