import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Burbuja flotante del asistente de estilo (TASK-116).
///
/// Se dibuja sobre las pestañas del shell sin añadir un destino a la
/// navegación inferior. Mantiene el área táctil de 56 dp (≥ 48 dp), anuncia la
/// acción en español y usa la paleta blanco/lavanda/morado tierno.
///
/// TASK-118: el shell la hace arrastrable; la activación por toque, teclado o
/// lector de pantalla sigue abriendo el chat.
class AssistantBubble extends StatelessWidget {
  const AssistantBubble({
    super.key,
    required this.onPressed,
    this.etiqueta = 'Asistente de estilo',
  });

  /// Diámetro táctil de la burbuja; nunca menor al objetivo mínimo de 48 dp.
  static const double tamano = 56;

  final VoidCallback onPressed;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: const ValueKey<String>('asistente-burbuja'),
      button: true,
      label: etiqueta,
      hint:
          'Abre el chat para crear un outfit o pedir consejos. '
          'También puedes moverlo arrastrándolo',
      excludeSemantics: true,
      child: Tooltip(
        message: etiqueta,
        child: Material(
          color: StyleMateColors.actionPrimary,
          elevation: 3,
          shadowColor: StyleMateColors.smDeepPurple.withValues(alpha: 0.30),
          shape: const CircleBorder(
            side: BorderSide(color: StyleMateTheme.complementary, width: 2),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: const SizedBox(
              width: tamano,
              height: tamano,
              child: Center(
                child: Icon(
                  Icons.smart_toy_outlined,
                  size: 30,
                  color: StyleMateColors.onActionPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
