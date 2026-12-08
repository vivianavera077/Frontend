import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';

/// Opción de un grupo de selección mutuamente exclusiva.
class StyleMateOption {
  const StyleMateOption({
    required this.id,
    required this.label,
    this.semanticLabel,
  });

  final String id;
  final String label;
  final String? semanticLabel;
}

/// Grupo de opciones de selección única mostrado como chips accesibles.
///
/// Viaja el ID en el callback; solo se ve la etiqueta legible. Reutilizable en
/// formularios (ocasión, clima, calzado, estilos, colores, disponibilidad).
class StyleMateOptionGroup extends StatelessWidget {
  const StyleMateOptionGroup({
    super.key,
    required this.titulo,
    required this.grupo,
    required this.opciones,
    required this.seleccion,
    required this.onSeleccionar,
    this.pie,
    this.primerFoco,
    this.espacioSuperior = 12,
    this.alineacion = WrapAlignment.start,
  });

  final String titulo;
  final String grupo;
  final List<StyleMateOption> opciones;
  final String? seleccion;
  final ValueChanged<String> onSeleccionar;
  final Widget? pie;
  final FocusNode? primerFoco;

  /// Espacio entre el título y las opciones; permite compactar formularios.
  final double espacioSuperior;

  /// Alineación de los chips dentro de la fila (centrada en preferencias).
  final WrapAlignment alineacion;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          titulo,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
          ),
        ),
        SizedBox(height: espacioSuperior),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: alineacion,
          children: <Widget>[
            for (var indice = 0; indice < opciones.length; indice++)
              StyleMateCatalogChip(
                value: opciones[indice].id,
                label: opciones[indice].label,
                semanticsLabel: opciones[indice].semanticLabel ??
                    '$grupo: ${opciones[indice].label}',
                selected: seleccion == opciones[indice].id,
                focusNode: indice == 0 ? primerFoco : null,
                onSelected: (_) => onSeleccionar(opciones[indice].id),
              ),
          ],
        ),
        if (pie != null) ...<Widget>[
          const SizedBox(height: 12),
          pie!,
        ],
      ],
    );
  }
}
