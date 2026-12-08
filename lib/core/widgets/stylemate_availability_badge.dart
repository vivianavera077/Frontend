import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Insignia de disponibilidad con color, texto e icono (nunca solo color).
///
/// `disponibilidad` espera uno de los estados del catálogo de M2:
/// `disponible`, `lavanderia`, `prestada`, `temporada`, `archivada`. Cualquier
/// otro valor se muestra con el estilo neutro y el texto provisto.
class StyleMateAvailabilityBadge extends StatelessWidget {
  const StyleMateAvailabilityBadge({
    super.key,
    required this.disponibilidad,
    this.label,
    this.icon,
    this.semanticLabel,
  });

  final String disponibilidad;
  final String? label;
  final IconData? icon;
  final String? semanticLabel;

  static const _disponible = 'disponible';
  static const _lavanderia = 'lavanderia';
  static const _prestada = 'prestada';
  static const _temporada = 'temporada';
  static const _archivada = 'archivada';

  @override
  Widget build(BuildContext context) {
    final valor = disponibilidad.trim().toLowerCase();
    Color color;
    Color textoColor;
    IconData iconoPredeterminado;
    String etiquetaPredeterminada;

    switch (valor) {
      case _disponible:
        color = StyleMateColors.available;
        textoColor = StyleMateColors.onAvailable;
        iconoPredeterminado = Icons.check_circle_outline;
        etiquetaPredeterminada = 'Disponible';
        break;
      case _lavanderia:
        color = StyleMateColors.laundry;
        textoColor = StyleMateColors.onLaundry;
        iconoPredeterminado = Icons.hourglass_empty;
        etiquetaPredeterminada = 'En lavandería';
        break;
      case _prestada:
        color = StyleMateColors.borrowed;
        textoColor = StyleMateColors.onBorrowed;
        iconoPredeterminado = Icons.person_outline;
        etiquetaPredeterminada = 'Prestada';
        break;
      case _temporada:
        color = StyleMateColors.seasonal;
        textoColor = StyleMateColors.onSeasonal;
        iconoPredeterminado = Icons.folder_outlined;
        etiquetaPredeterminada = 'De temporada';
        break;
      case _archivada:
        color = StyleMateColors.archived;
        textoColor = StyleMateColors.onArchived;
        iconoPredeterminado = Icons.archive_outlined;
        etiquetaPredeterminada = 'Archivada';
        break;
      default:
        color = StyleMateTheme.line;
        textoColor = StyleMateColors.textSecondary;
        iconoPredeterminado = Icons.help_outline;
        etiquetaPredeterminada = (label ?? disponibilidad).isNotEmpty
            ? label!
            : disponibilidad;
        break;
    }

    final etiqueta = (label ?? '').isNotEmpty ? label! : etiquetaPredeterminada;
    final icono = icon ?? iconoPredeterminado;

    return Semantics(
      container: true,
      label: semanticLabel ?? etiqueta,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(StyleMateTheme.radiusPill),
          border: Border.all(
            color: textoColor,
            width: StyleMateTheme.borderWidth,
          ),
        ),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: <Widget>[
            Icon(
              icono,
              size: 16,
              color: textoColor,
            ),
            Text(
              etiqueta,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
