// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';

/// Botón principal «+ Añadir prenda»: acción principal del armario, compacto,
/// ícono reconocible, etiquética visible y área táctil ≥ 48 dp.
///
/// Conserva el mismo contrato de `onPressed` que el widget anterior; solo
/// cambia la presentación visual a la familia `StyleMateButton`.
class WardrobeAddButton extends StatelessWidget {
  const WardrobeAddButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return StyleMateButton(
      key: key,
      label: '+ Añadir prenda',
      icon: flutter.Icons.add,
      onPressed: onPressed,
      variant: StyleMateButtonType.primary,
      expand: false,
    );
  }
}
