import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

enum StyleMateButtonType {
  primary,
  secondary,
  contextual,
  destructive,
  icon,
  disabled,
  loading,
}

typedef StyleMateButtonVariant = StyleMateButtonType;

/// Botón único, accesible, compacto y sin doble envío; siempre conserva una etiqueta.
///
/// Familia visual uniforme para acciones principales, secundarias, contextuales,
/// destructivas, de navegación y de confirmación. Altura mínima 48 dp, radio 12 dp,
/// área táctil ≥ 48 dp y semántica en español. Nunca usa botones gigantes ni cápsulas ovaladas.
class StyleMateButton extends StatelessWidget {
  const StyleMateButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.enabled = true,
    this.variant = StyleMateButtonType.primary,
    this.icon,
    this.trailingIcon,
    this.loadingLabel,
    this.disabledReason,
    this.semanticLabel,
    this.hint,
    this.tooltip,
    this.focusNode,
    this.autofocus = false,
    this.expand = false,
    this.hideLabel = false,
    this.minimumSize = const Size(48, 48),
    this.padding,
    this.textStyle,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool enabled;
  final StyleMateButtonType variant;
  final IconData? icon;
  final IconData? trailingIcon;
  final String? loadingLabel;
  final String? disabledReason;
  final String? semanticLabel;
  final String? hint;
  final String? tooltip;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool expand;

  /// Oculta la etiqueta visible y deja solo el icono; la semántica y el
  /// tooltip conservan el nombre accesible de la acción.
  final bool hideLabel;
  final Size minimumSize;
  final EdgeInsetsGeometry? padding;
  final TextStyle? textStyle;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;

  bool get _forcedDisabled =>
      variant == StyleMateButtonType.disabled ||
      variant == StyleMateButtonType.loading;
  bool get _busy => isLoading || variant == StyleMateButtonType.loading;
  bool get _enabled =>
      enabled && !_forcedDisabled && !_busy && onPressed != null;

  @override
  Widget build(BuildContext context) {
    final visibleLabel = _busy ? (loadingLabel ?? label) : label;
    final effectiveLabel = visibleLabel.trim().isEmpty ? label : visibleLabel;
    final colors = _colors();
    final effectiveTextStyle =
        textStyle ??
        const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          fontFamily: StyleMateTheme.kFontFamily,
          fontFamilyFallback: StyleMateTheme.fontFamilyFallback,
        ).copyWith(color: colors.foreground);

    Widget button = Semantics(
      container: true,
      button: true,
      enabled: _enabled,
      label: semanticLabel ?? effectiveLabel,
      hint: hint ?? (!_enabled && disabledReason != null ? disabledReason : null),
      liveRegion: _busy,
      excludeSemantics: true,
      child: SizedBox(
        width: expand ? double.infinity : null,
        child:
            (variant == StyleMateButtonType.secondary ||
                variant == StyleMateButtonType.icon ||
                variant == StyleMateButtonType.contextual)
            ? OutlinedButton(
                focusNode: focusNode,
                autofocus: autofocus,
                onPressed: _enabled ? onPressed : null,
                style: ButtonStyle(
                  foregroundColor: WidgetStatePropertyAll<Color>(
                    colors.foreground,
                  ),
                  backgroundColor: WidgetStatePropertyAll<Color>(
                    colors.background,
                  ),
                  side: WidgetStatePropertyAll<BorderSide>(
                    BorderSide(color: colors.border, width: 1),
                  ),
                  textStyle: WidgetStatePropertyAll<TextStyle>(
                    effectiveTextStyle,
                  ),
                  minimumSize: WidgetStatePropertyAll<Size>(minimumSize),
                  padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
                    padding ??
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                  shape: WidgetStatePropertyAll<OutlinedBorder>(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(StyleMateTheme.radiusM12),
                    ),
                  ),
                  tapTargetSize: MaterialTapTargetSize.padded,
                  elevation: const WidgetStatePropertyAll<double>(0),
                ),
                child: _content(
                  effectiveLabel,
                  colors.foreground,
                  effectiveTextStyle,
                ),
              )
            : FilledButton(
                focusNode: focusNode,
                autofocus: autofocus,
                onPressed: _enabled ? onPressed : null,
                style: ButtonStyle(
                  foregroundColor: WidgetStatePropertyAll<Color>(
                    colors.foreground,
                  ),
                  backgroundColor: WidgetStatePropertyAll<Color>(
                    colors.background,
                  ),
                  textStyle: WidgetStatePropertyAll<TextStyle>(
                    effectiveTextStyle,
                  ),
                  minimumSize: WidgetStatePropertyAll<Size>(minimumSize),
                  padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
                    padding ??
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                  shape: WidgetStatePropertyAll<OutlinedBorder>(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(StyleMateTheme.radiusM12),
                    ),
                  ),
                  tapTargetSize: MaterialTapTargetSize.padded,
                  elevation: const WidgetStatePropertyAll<double>(0),
                ),
                child: _content(
                  effectiveLabel,
                  colors.foreground,
                  effectiveTextStyle,
                ),
              ),
      ),
    );

    if (tooltip != null || hideLabel) {
      button = Tooltip(message: tooltip ?? label, child: button);
    }
    return button;
  }

  Widget _content(String label, Color color, TextStyle style) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.center,
      children: <Widget>[
        if (_busy)
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: color),
          )
        else if (icon != null)
          Icon(icon, size: 20, color: color),
        if (!hideLabel) Text(label, softWrap: true, style: style),
        if (trailingIcon != null && !_busy)
          Icon(trailingIcon, size: 18, color: color),
      ],
    );
  }

  _ButtonColors _colors() {
    if (!_enabled) {
      return const _ButtonColors(
        foreground: StyleMateColors.disabledText,
        background: StyleMateColors.disabled,
        border: StyleMateColors.disabledBorder,
      );
    }
    return switch (variant) {
      StyleMateButtonType.secondary ||
      StyleMateButtonType.icon => _ButtonColors(
        foreground: StyleMateColors.onActionSecondary,
        background: backgroundColor ?? StyleMateColors.actionSecondary,
        border: borderColor ?? StyleMateColors.actionSecondaryBorder,
      ),
      StyleMateButtonType.contextual => _ButtonColors(
        foreground: StyleMateColors.onContextual,
        background: Colors.transparent,
        border: borderColor ?? Colors.transparent,
      ),
      StyleMateButtonType.destructive => _ButtonColors(
        foreground: StyleMateColors.onDestructive,
        background: backgroundColor ?? StyleMateColors.destructive,
        border: borderColor ?? StyleMateColors.destructive,
      ),
      _ => _ButtonColors(
        foreground: foregroundColor ?? StyleMateColors.onActionPrimary,
        background: backgroundColor ?? StyleMateColors.actionPrimary,
        border: borderColor ?? StyleMateColors.actionPrimary,
      ),
    };
  }
}

class _ButtonColors {
  const _ButtonColors({
    required this.foreground,
    required this.background,
    required this.border,
  });

  final Color foreground;
  final Color background;
  final Color border;
}
