import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';

/// Galería editorial asimétrica con fotos reales propias.
///
/// Las piezas se disponen en tarjetas de distinto tamaño sin inventar imágenes
/// ni recortar contenido. Cada foto conserva su semántica, placeholder y
/// reintento mediante [StyleMatePhoto].
class StyleMateOutfitFlatlay extends StatelessWidget {
  const StyleMateOutfitFlatlay({
    super.key,
    required this.fotos,
    this.espaciamiento = StyleMateTheme.spaceM12,
  });

  final List<String> fotos;
  final double espaciamiento;

  Widget _foto(BuildContext context, String imageUrl, String etiqueta, double ancho, double alto) {
    return SizedBox(
      width: ancho,
      height: alto,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(StyleMateTheme.radiusXL16),
        child: StyleMatePhoto(
          imageUrl: imageUrl.isNotEmpty ? imageUrl : null,
          semanticLabel: etiqueta,
          fit: BoxFit.cover,
          cacheWidth: 512,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (fotos.isEmpty) {
      return const SizedBox.shrink();
    }

    return Semantics(
      container: true,
      label: 'Galería del outfit con ${fotos.length} foto${fotos.length == 1 ? '' : 's'}',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final ancho = constraints.maxWidth.isFinite ? constraints.maxWidth : 320;
          final mitad = (ancho - espaciamiento) / 2;
          final mitadAlta = (mitad - espaciamiento) / 2;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Fila principal: una grande a la izquierda, dos pequeñas a la derecha.
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _foto(
                    context,
                    fotos.length > 0 ? fotos[0] : '',
                    'Foto principal del outfit',
                    mitad,
                    mitad,
                  ),
                  if (fotos.length > 1) ...<Widget>[
                    SizedBox(width: espaciamiento),
                    // TASK-150: un hijo no flexible de un Row recibe ancho
                    // máximo infinito; con `stretch` la Column intentaba
                    // ocuparlo y rompía el layout. Se fija su ancho real.
                    SizedBox(
                      width: mitad,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _foto(
                            context,
                            fotos[1],
                            'Foto secundaria del outfit',
                            mitad,
                            mitadAlta,
                          ),
                          SizedBox(height: espaciamiento),
                          if (fotos.length > 2)
                            _foto(
                              context,
                              fotos[2],
                              'Foto terciaria del outfit',
                              mitad,
                              mitadAlta,
                            )
                          else
                            SizedBox(width: mitad, height: mitadAlta),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              SizedBox(height: espaciamiento),
              // Fila inferior: el resto de fotos en ancho parcial.
              if (fotos.length > 3) ...<Widget>[
                Wrap(
                  spacing: espaciamiento,
                  runSpacing: espaciamiento,
                  children: <Widget>[
                    for (var indice = 3; indice < fotos.length; indice++)
                      _foto(
                        context,
                        fotos[indice],
                        'Foto ${indice + 1} del outfit',
                        mitad,
                        mitad,
                      ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
