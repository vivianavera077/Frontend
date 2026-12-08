import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Fila con interruptor y etiqueta, área táctil ≥ 48 dp y semántica en español.
///
/// Reutilizable para disponibilidad, incluir accesorios/cartera/chaqueta y
/// preferencias de perfil.
class StyleMateToggleRow extends StatelessWidget {
  const StyleMateToggleRow({
    super.key,
    required this.titulo,
    required this.valor,
    required this.onChanged,
    this.ayuda,
    this.semanticLabel,
    this.enabled = true,
  });

  final String titulo;
  final bool valor;
  final ValueChanged<bool> onChanged;
  final String? ayuda;
  final String? semanticLabel;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel ?? titulo,
      value: valor ? 'Activado' : 'Desactivado',
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              titulo,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
            subtitle: (ayuda != null && enabled)
                ? Text(
                    ayuda!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: StyleMateColors.textSecondary,
                    ),
                  )
                : null,
            value: valor,
            onChanged: enabled ? onChanged : null,
            activeThumbColor: StyleMateTheme.primary,
            activeColor: StyleMateTheme.secondary,
          ),
        ),
      ),
    );
  }
}
