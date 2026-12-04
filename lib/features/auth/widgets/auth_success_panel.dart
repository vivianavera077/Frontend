import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';

/// Éxito editorial con acción real y sin confirmaciones superpuestas.
class AuthSuccessPanel extends StatelessWidget {
  const AuthSuccessPanel({
    super.key,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: StyleMateTheme.secondary,
                shape: BoxShape.circle,
                border: Border.all(color: StyleMateTheme.contrast),
              ),
              child: const Icon(
                Icons.check,
                size: 32,
                color: StyleMateTheme.contrast,
              ),
            ),
          ),
          const SizedBox(height: StyleMateTheme.spaceL16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: StyleMateTheme.spaceS8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          if (actionLabel != null) ...<Widget>[
            const SizedBox(height: StyleMateTheme.spaceXL24),
            StyleMateButton(
              label: actionLabel!,
              onPressed: onAction,
              enabled: onAction != null,
            ),
          ],
        ],
      ),
    );
  }
}
