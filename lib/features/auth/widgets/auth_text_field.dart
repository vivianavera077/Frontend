import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/widgets/stylemate_field.dart';

/// Compatibilidad con las pantallas existentes y acceso al campo unificado.
class StyleMateTextField extends StatelessWidget {
  const StyleMateTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hintText,
    this.errorText,
    this.icon,
    this.optional = false,
    this.showMarker = true,
    this.helpText,
    this.obscureText = false,
    this.keyboardType,
    this.onChanged,
    this.suffixIcon,
    this.enabled = true,
    this.textInputAction,
    this.autofillHints,
    this.onFieldSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String? hintText;
  final String? errorText;
  final IconData? icon;
  final bool optional;
  final bool showMarker;
  final String? helpText;
  final bool obscureText;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final Widget? suffixIcon;
  final bool enabled;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onFieldSubmitted;

  @override
  Widget build(BuildContext context) => StyleMateField(
    label: label,
    controller: controller,
    hintText: hintText,
    errorText: errorText,
    icon: icon,
    optional: optional,
    showMarker: showMarker,
    helpText: helpText,
    obscureText: obscureText,
    keyboardType: keyboardType,
    onChanged: onChanged,
    suffixIcon: suffixIcon,
    enabled: enabled,
    textInputAction: textInputAction,
    autofillHints: autofillHints,
    onFieldSubmitted: onFieldSubmitted,
  );
}
