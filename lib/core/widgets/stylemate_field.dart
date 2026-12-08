import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Campo con label permanente, ayuda, error accesible y sin truncado esencial.
class StyleMateField extends StatelessWidget {
  const StyleMateField({
    super.key,
    required this.label,
    this.controller,
    this.initialValue,
    this.hintText,
    this.helpText,
    this.errorText,
    this.icon,
    this.suffixIcon,
    this.optional = false,
    this.showMarker = true,
    this.obscureText = false,
    this.enabled = true,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onChanged,
    this.onFieldSubmitted,
    this.onSubmitted,
    this.maxLength,
    this.maxLines = 1,
    this.minLines,
    this.textCapitalization = TextCapitalization.none,
    this.focusNode,
    this.autofocus = false,
    this.textInputType,
    this.semanticLabel,
  }) : assert(
         controller == null || initialValue == null,
         'No proporcionar controller e initialValue a la vez',
       );

  final String label;
  final TextEditingController? controller;
  final String? initialValue;
  final String? hintText;
  final String? helpText;
  final String? errorText;
  final IconData? icon;
  final Widget? suffixIcon;
  final bool optional;

  /// Si es `false`, no añade «(opcional)» ni «*» tras la etiqueta.
  final bool showMarker;
  final bool obscureText;
  final bool enabled;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final ValueChanged<String>? onSubmitted;
  final int? maxLength;
  final int? maxLines;
  final int? minLines;
  final TextCapitalization textCapitalization;
  final FocusNode? focusNode;
  final bool autofocus;
  final TextInputType? textInputType;
  final String? semanticLabel;

  bool get _hasError => errorText != null && errorText!.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      label: semanticLabel ?? label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(text: label),
                if (showMarker)
                  if (optional)
                    const TextSpan(
                      text: ' (opcional)',
                      style: TextStyle(fontWeight: FontWeight.w500),
                    )
                  else
                    const TextSpan(
                      text: ' *',
                      style: TextStyle(
                        color: StyleMateColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
              ],
            ),
            style: theme.textTheme.titleSmall?.copyWith(
              color: StyleMateColors.textPrimary,
            ),
          ),
          const SizedBox(height: StyleMateTheme.spaceS8),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: TextFormField(
              controller: controller,
              initialValue: controller == null ? initialValue : null,
              focusNode: focusNode,
              autofocus: autofocus,
              enabled: enabled,
              obscureText: obscureText,
              keyboardType: keyboardType ?? textInputType,
              textInputAction: textInputAction,
              autofillHints: autofillHints,
              onChanged: onChanged,
              onFieldSubmitted: onFieldSubmitted ?? onSubmitted,
              cursorColor: StyleMateColors.textPrimary,
              scrollPadding: const EdgeInsets.all(StyleMateTheme.spaceL16),
              maxLength: maxLength,
              maxLines: obscureText ? 1 : maxLines,
              minLines: minLines,
              textCapitalization: textCapitalization,
              scrollPhysics: const ClampingScrollPhysics(),
              // La semántica del label la aporta el contenedor accesible.
              decoration: InputDecoration(
                hintText: hintText,
                prefixIcon: icon == null ? null : Icon(icon),
                suffixIcon: suffixIcon,
                filled: true,
                fillColor: enabled
                    ? StyleMateColors.surface
                    : StyleMateColors.disabled,
              ),
            ),
          ),
          if (_hasError)
            _BelowText(
              text: errorText!,
              color: StyleMateColors.onError,
              error: true,
            )
          else if (helpText != null && helpText!.isNotEmpty)
            _BelowText(
              text: helpText!,
              color: StyleMateColors.textSecondary,
              error: false,
            ),
        ],
      ),
    );
  }
}

class _BelowText extends StatelessWidget {
  const _BelowText({
    required this.text,
    required this.color,
    required this.error,
  });

  final String text;
  final Color color;
  final bool error;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: error,
      child: Padding(
        padding: const EdgeInsets.only(top: StyleMateTheme.spaceS8),
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
        ),
      ),
    );
  }
}
