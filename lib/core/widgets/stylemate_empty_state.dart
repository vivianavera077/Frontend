import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';

/// Estado vacío o sin resultados con explicación y acción real.
class StyleMateEmptyState extends StatelessWidget {
  const StyleMateEmptyState({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      child: StyleMateCard(
        padding: const EdgeInsets.all(StyleMateTheme.spaceXL24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: StyleMateColors.surfaceVariant,
                  shape: BoxShape.circle,
                  border: Border.all(color: StyleMateColors.line),
                ),
                child: Icon(icon, color: StyleMateColors.textPrimary, size: 28),
              ),
            ),
            const SizedBox(height: StyleMateTheme.spaceM12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (message != null && message!.isNotEmpty) ...<Widget>[
              const SizedBox(height: StyleMateTheme.spaceS8),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ],
            if (actionLabel != null && onAction != null) ...<Widget>[
              const SizedBox(height: StyleMateTheme.spaceL16),
              StyleMateButton(label: actionLabel!, onPressed: onAction),
            ],
          ],
        ),
      ),
    );
  }
}
