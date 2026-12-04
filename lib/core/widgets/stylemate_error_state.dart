import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';

/// Error recuperable sin detalles técnicos ni éxito falso.
class StyleMateErrorState extends StatelessWidget {
  const StyleMateErrorState({
    super.key,
    required this.message,
    this.title = 'No pudimos completar la acción',
    this.onRetry,
    this.onBack,
    this.onCorrect,
    this.retryLabel = 'Reintentar',
    this.backLabel = 'Volver',
    this.correctLabel = 'Corregir',
  });

  final String message;
  final String title;
  final VoidCallback? onRetry;
  final VoidCallback? onBack;
  final VoidCallback? onCorrect;
  final String retryLabel;
  final String backLabel;
  final String correctLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      child: StyleMateCard(
        color: StyleMateColors.surfaceVariant,
        borderColor: StyleMateColors.destructive,
        padding: const EdgeInsets.all(StyleMateTheme.spaceL16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.error_outline,
                    color: StyleMateColors.destructive,
                  ),
                ),
                const SizedBox(width: StyleMateTheme.spaceS8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: theme.textTheme.titleMedium),
                      const SizedBox(height: StyleMateTheme.spaceXs4),
                      Text(message, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
            if (onRetry != null ||
                onBack != null ||
                onCorrect != null) ...<Widget>[
              const SizedBox(height: StyleMateTheme.spaceM12),
              Wrap(
                spacing: StyleMateTheme.spaceS8,
                runSpacing: StyleMateTheme.spaceS8,
                children: <Widget>[
                  if (onRetry != null)
                    StyleMateButton(
                      label: retryLabel,
                      onPressed: onRetry,
                      icon: Icons.refresh,
                    ),
                  if (onCorrect != null)
                    StyleMateButton(
                      label: correctLabel,
                      onPressed: onCorrect,
                      variant: StyleMateButtonType.secondary,
                    ),
                  if (onBack != null)
                    StyleMateButton(
                      label: backLabel,
                      onPressed: onBack,
                      variant: StyleMateButtonType.secondary,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
