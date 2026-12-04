import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';

/// Confirmación accesible; la opción segura se enfoca y no ejecuta la acción.
Future<bool> showStyleMateConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancelar',
  bool destructive = false,
  Key? confirmKey,
  Key? cancelKey,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierColor: StyleMateTheme.contrast.withValues(alpha: 0.24),
    builder: (dialogContext) {
      return AlertDialog(
        title: Text(title, softWrap: true),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: SingleChildScrollView(child: Text(message, softWrap: true)),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        actions: <Widget>[
          StyleMateButton(
            key: cancelKey,
            autofocus: true,
            label: cancelLabel,
            onPressed: () => Navigator.of(dialogContext).pop(false),
            variant: StyleMateButtonType.secondary,
          ),
          StyleMateButton(
            key: confirmKey,
            label: confirmLabel,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            variant: destructive
                ? StyleMateButtonType.destructive
                : StyleMateButtonType.primary,
          ),
        ],
      );
    },
  );
  return result ?? false;
}

/// Hoja inferior segura, desplazable, con salida explícita.
Future<T?> showStyleMateBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool showCancel = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: StyleMateTheme.contrast.withValues(alpha: 0.24),
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.88,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(StyleMateTheme.spaceL16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  builder(sheetContext),
                  if (showCancel) ...<Widget>[
                    const SizedBox(height: StyleMateTheme.spaceM12),
                    StyleMateButton(
                      label: 'Cancelar',
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      variant: StyleMateButtonType.secondary,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Confirmación breve; una región live y salida automática.
void showStyleMateSnackBar(
  BuildContext context,
  String message, {
  Key? key,
  String? actionLabel,
  VoidCallback? onAction,
  List<Widget> actions = const <Widget>[],
  Duration duration = const Duration(seconds: 3),
}) {
  final messenger = ScaffoldMessenger.of(context);
  final hasSimpleAction = actionLabel != null && onAction != null;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: key,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        backgroundColor: StyleMateTheme.complementary,
        content: Semantics(
          liveRegion: true,
          container: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                message,
                style: const TextStyle(color: StyleMateTheme.contrast),
              ),
              if (actions.isNotEmpty) ...<Widget>[
                const SizedBox(height: StyleMateTheme.spaceS8),
                Wrap(
                  spacing: StyleMateTheme.spaceS8,
                  runSpacing: StyleMateTheme.spaceS8,
                  children: actions,
                ),
              ],
            ],
          ),
        ),
        action: hasSimpleAction && actions.isEmpty
            ? SnackBarAction(
                label: actionLabel,
                textColor: StyleMateTheme.contrast,
                onPressed: onAction,
              )
            : null,
      ),
    );
}
