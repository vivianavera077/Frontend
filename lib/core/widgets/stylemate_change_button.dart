import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Acción canónica «Cambiar …» conservando compatibilidad `TextButton`.
///
/// `key` pertenece al componente; `buttonKey` se expone en el `TextButton`
/// real. `focusNode` no se comparte entre instancias. La etiqueta siempre
/// permanece visible, se envuelve en hasta dos líneas y no se elide.
class StyleMateChangeButton extends StatelessWidget {
  const StyleMateChangeButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.focusNode,
    this.wrap = false,
  });

  final String label;
  final VoidCallback onPressed;
  final Key? buttonKey;
  final FocusNode? focusNode;
  final bool wrap;

  static const TextStyle textStyle = TextStyle(
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w500,
    color: StyleMateTheme.contrast,
  );

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      softWrap: true,
      maxLines: 2,
      style: textStyle,
      textAlign: TextAlign.start,
    );

    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: TextButton(
          key: buttonKey,
          focusNode: focusNode,
          onPressed: onPressed,
          style: ButtonStyle(
            alignment: Alignment.centerLeft,
            padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
              EdgeInsets.symmetric(horizontal: 6),
            ),
            minimumSize: const WidgetStatePropertyAll<Size>(Size.zero),
            tapTargetSize: MaterialTapTargetSize.padded,
            foregroundColor: const WidgetStatePropertyAll<Color>(
              StyleMateTheme.primary,
            ),
            textStyle: const WidgetStatePropertyAll<TextStyle>(textStyle),
          ),
          child: Wrap(
            spacing: 4,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              const Icon(
                Icons.swap_horiz,
                size: 16,
                color: StyleMateTheme.primary,
              ),
              text,
            ],
          ),
        ),
      ),
    );
  }
}
