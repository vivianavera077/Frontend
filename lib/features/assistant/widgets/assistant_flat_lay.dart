import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';

/// Pieza real que se coloca en la cuadrícula.
///
/// Solo viajan el rol, la etiqueta ya existente en el armario y la URL firmada
/// de la foto propia. Nunca se crea una prenda, una foto ni una etiqueta nueva.
@immutable
class AssistantFlatLayPieza {
  const AssistantFlatLayPieza({
    required this.rol,
    required this.etiqueta,
    this.fotoUrl,
    this.posicion = 0,
  });

  final RolPrenda rol;
  final String etiqueta;
  final String? fotoUrl;
  final int posicion;
}

/// Collage «flat lay» de una propuesta real como cuadrícula limpia de revista.
///
/// Dos columnas exactas (`GridView.builder`), sin `Stack` ni tarjetas: cada
/// prenda es solo su foto recortada (`BoxFit.contain`, fondo transparente).
/// Las piezas ausentes no reservan hueco; la cuadrícula solo pinta las reales.
class AssistantFlatLay extends StatelessWidget {
  const AssistantFlatLay({super.key, required this.piezas});

  final List<AssistantFlatLayPieza> piezas;

  /// Fondo de la zona: blanco puro, sin bordes ni sombras (TASK-158).
  static const Color fondo = Colors.white;

  /// Padding uniforme de cada celda.
  static const double paddingCelda = 16;

  /// Orden de lectura de revista:
  /// TASK-165: la blusa/top ocupa el lugar de la chaqueta y la chaqueta el de
  /// la blusa (se intercambian posiciones, no prendas). El vestido sigue siendo
  /// la pieza principal. Después: bolso, pantalón/short, accesorio principal,
  /// zapatos y otros accesorios.
  static int _ordenDe(AssistantFlatLayPieza pieza) => switch (pieza.rol) {
    RolPrenda.vestido => -1,
    RolPrenda.chaqueta => 0,
    RolPrenda.superior => 1,
    RolPrenda.cartera => 2,
    RolPrenda.inferior => 3,
    RolPrenda.accesorio => pieza.posicion == 0 ? 4 : 6,
    RolPrenda.calzado => 5,
  };

  @override
  Widget build(BuildContext context) {
    final ordenadas = piezas.toList()
      ..sort((a, b) {
        final porOrden = _ordenDe(a).compareTo(_ordenDe(b));
        if (porOrden != 0) {
          return porOrden;
        }
        final porPosicion = a.posicion.compareTo(b.posicion);
        return porPosicion != 0
            ? porPosicion
            : a.etiqueta.compareTo(b.etiqueta);
      });
    final descripcion = ordenadas.isEmpty
        ? 'sin prendas'
        : ordenadas
              .map((pieza) => '${pieza.rol.etiqueta}: ${pieza.etiqueta}')
              .join(', ');

    return Semantics(
      container: true,
      label: 'Vista plana del outfit con fotos reales. $descripcion',
      child: Container(
        key: const ValueKey<String>('asistente-flatlay'),
        width: double.infinity,
        color: fondo,
        child: ordenadas.isEmpty
            ? const SizedBox(height: 96)
            : GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.all(paddingCelda),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemCount: ordenadas.length,
                itemBuilder: (context, indice) {
                  final pieza = ordenadas[indice];
                  return StyleMatePhoto(
                    key: ValueKey<String>(
                      'asistente-flatlay-${pieza.rol.name}-${pieza.posicion}',
                    ),
                    imageUrl: pieza.fotoUrl,
                    semanticLabel: '${pieza.rol.etiqueta}: ${pieza.etiqueta}',
                    fit: BoxFit.contain,
                    backgroundColor: Colors.transparent,
                    borderRadius: 0,
                    cacheWidth: 320,
                    emptyLabel: pieza.etiqueta,
                  );
                },
              ),
      ),
    );
  }
}
