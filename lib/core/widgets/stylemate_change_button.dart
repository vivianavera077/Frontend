import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Acción canónica «Cambiar …»: botón contextual compacto, sin relleno,
/// etiqueta siempre visible (hasta dos líneas, nunca se elide) e ícono
/// reconocible. Altura mínima 48 dp y área táctil ≥ 48 dp.
class StyleMateChangeButton extends StatelessWidget {
  const StyleMateChangeButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.focusNode,
    this.icon = Icons.swap_horiz,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final FocusNode? focusNode;
  final IconData icon;
  final bool enabled;

  static const TextStyle textStyle = TextStyle(
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w500,
    color: StyleMateTheme.contrast,
    fontFamily: StyleMateTheme.kFontFamily,
    fontFamilyFallback: StyleMateTheme.fontFamilyFallback,
  );

  @override
  Widget build(BuildContext context) {
    final effective = enabled && onPressed != null;
    final text = Text(
      label,
      softWrap: true,
      maxLines: 2,
      style: textStyle.copyWith(
        color: effective ? StyleMateTheme.contrast : StyleMateColors.disabledText,
      ),
      textAlign: TextAlign.start,
    );

    return Semantics(
      container: true,
      button: true,
      enabled: effective,
      label: label,
      hint: effective ? null : 'No disponible',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: TextButton(
          key: buttonKey,
          focusNode: focusNode,
          onPressed: effective ? onPressed : null,
          style: ButtonStyle(
            alignment: Alignment.centerLeft,
            padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
              EdgeInsets.symmetric(horizontal: 8),
            ),
            minimumSize: const WidgetStatePropertyAll<Size>(Size.zero),
            tapTargetSize: MaterialTapTargetSize.padded,
            foregroundColor: WidgetStatePropertyAll<Color>(
              effective ? StyleMateTheme.primary : StyleMateColors.disabledText,
            ),
            textStyle: WidgetStatePropertyAll<TextStyle>(
              textStyle.copyWith(
                color: effective ? StyleMateTheme.contrast : StyleMateColors.disabledText,
              ),
            ),
            overlayColor: WidgetStatePropertyAll<Color>(
              StyleMateTheme.primary.withValues(alpha: 0.08),
            ),
          ),
          child: Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Icon(
                icon,
                size: 16,
                color: effective ? StyleMateTheme.primary : StyleMateColors.disabledText,
              ),
              text,
            ],
          ),
        ),
      ),
    );
  }
}
