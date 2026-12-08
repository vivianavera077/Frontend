import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';

/// Acción compacta de una barra de herramientas.
class StyleMateAction {
  const StyleMateAction({
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = StyleMateButtonType.secondary,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final StyleMateButtonType variant;
  final bool enabled;
}

/// Barra de acciones compactas para pantallas de detalle y resultados.
///
/// Los botones mantienen el área táctil ≥ 48 dp y semántica en español.
class StyleMateActionToolbar extends StatelessWidget {
  const StyleMateActionToolbar({
    super.key,
    required this.actions,
    this.direccion = Axis.horizontal,
    this.espaciamiento = StyleMateTheme.spaceS8,
  });

  final List<StyleMateAction> actions;
  final Axis direccion;
  final double espaciamiento;

  @override
  Widget build(BuildContext context) {
    final hijos = <Widget>[];
    for (var indice = 0; indice < actions.length; indice++) {
      final accion = actions[indice];
      hijos.add(
        StyleMateButton(
          label: accion.label,
          onPressed: accion.enabled ? accion.onPressed : null,
          icon: accion.icon,
          variant: accion.variant,
          enabled: accion.enabled,
        ),
      );
      if (indice < actions.length - 1 && direccion == Axis.vertical) {
        hijos.add(const SizedBox(height: 8));
      }
    }

    return Semantics(
      container: true,
      child: direccion == Axis.horizontal
          ? Wrap(
              spacing: espaciamiento,
              runSpacing: espaciamiento,
              children: hijos,
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: hijos,
            ),
    );
  }
}
