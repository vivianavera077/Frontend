import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';

/// Pieza real que se coloca en la vista plana.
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

/// Zona del lienzo en fracciones (0..1) con una rotación ligera opcional.
@immutable
class _Zona {
  const _Zona(
    this.left,
    this.top,
    this.width,
    this.height, {
    this.rotacion = 0,
  });

  final double left;
  final double top;
  final double width;
  final double height;
  final double rotacion;
}

/// Collage «flat lay» profesional de una propuesta real.
///
/// Lienzo fijo sobre blanco puro, sin tarjetas ni bordes. Cada prenda es solo
/// su foto recortada (`BoxFit.contain`, fondo transparente), siempre 2D: nunca
/// se dibuja un maniquí, una silueta ni una prenda que no exista.
/// La distribución se recalcula según lo que exista en la propuesta: si
/// falta una categoría, las demás ocupan su espacio en lugar de dejar huecos.
class AssistantFlatLay extends StatelessWidget {
  const AssistantFlatLay({super.key, required this.piezas});

  final List<AssistantFlatLayPieza> piezas;

  /// Alto fijo del collage, como una superficie de moda extendida.
  static const double altoLienzo = 440;

  @override
  Widget build(BuildContext context) {
    final ordenadas = piezas.toList()
      ..sort((a, b) {
        final capa = a.rol.orden.compareTo(b.rol.orden);
        return capa != 0 ? capa : a.posicion.compareTo(b.posicion);
      });
    final descripcion = ordenadas.isEmpty
        ? 'sin prendas'
        : ordenadas
              .map((pieza) => '${pieza.rol.etiqueta}: ${pieza.etiqueta}')
              .join(', ');

    return Semantics(
      container: true,
      label: 'Vista plana del outfit con fotos reales. $descripcion',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final ancho = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 320.0;
          final zonas = _distribuir(ordenadas);
          return Container(
            key: const ValueKey<String>('asistente-flatlay'),
            width: double.infinity,
            height: altoLienzo,
            color: Colors.white,
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: <Widget>[
                for (final pieza in ordenadas)
                  _pieza(pieza, zonas[pieza]!, ancho),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _pieza(AssistantFlatLayPieza pieza, _Zona zona, double ancho) {
    final foto = StyleMatePhoto(
      key: ValueKey<String>(
        'asistente-flatlay-${pieza.rol.name}-${pieza.posicion}',
      ),
      imageUrl: pieza.fotoUrl,
      semanticLabel: '${pieza.rol.etiqueta}: ${pieza.etiqueta}',
      fit: BoxFit.contain,
      backgroundColor: Colors.transparent,
      cacheWidth: 320,
      emptyLabel: pieza.etiqueta,
    );
    // Recorte suave: sin esquinas de recuadro visibles alrededor de la prenda.
    final recortada = ClipPath(
      clipper: _RecorteClipper(pieza.rol),
      child: foto,
    );
    return Positioned(
      left: zona.left * ancho,
      top: zona.top * altoLienzo,
      width: zona.width * ancho,
      height: zona.height * altoLienzo,
      child: zona.rotacion == 0
          ? recortada
          : Transform.rotate(angle: zona.rotacion, child: recortada),
    );
  }

  /// Silueta vertical 2D centrada en el lienzo.
  ///
  /// La columna central apila el cuerpo (blusa/top y short/pantalón, o el
  /// vestido) y los zapatos al final, con un solape mínimo para que se vean
  /// unidos y sin huecos grandes. La chaqueta acompaña por la derecha, el
  /// accesorio arriba a la izquierda y la cartera abajo a la izquierda. Las
  /// piezas ausentes no reservan espacio: la columna se re-centra y se
  /// re-escala sola, y nunca desborda el lienzo.
  Map<AssistantFlatLayPieza, _Zona> _distribuir(
    List<AssistantFlatLayPieza> piezas,
  ) {
    final zonas = <AssistantFlatLayPieza, _Zona>{};
    final porRol = <RolPrenda, List<AssistantFlatLayPieza>>{};
    for (final pieza in piezas) {
      porRol.putIfAbsent(pieza.rol, () => <AssistantFlatLayPieza>[]).add(pieza);
    }
    List<AssistantFlatLayPieza> de(RolPrenda rol) =>
        porRol[rol] ?? const <AssistantFlatLayPieza>[];

    // TASK-145: las prendas principales crecen un poco; chaqueta, accesorios y
    // cartera conservan su proporción para no tapar la silueta.
    double altoDe(RolPrenda rol) => switch (rol) {
      RolPrenda.vestido => 0.68,
      RolPrenda.superior => 0.34,
      RolPrenda.inferior => 0.34,
      RolPrenda.calzado => 0.17,
      _ => 0.22,
    };
    double anchoDe(RolPrenda rol) => switch (rol) {
      RolPrenda.vestido => 0.60,
      RolPrenda.superior => 0.50,
      RolPrenda.inferior => 0.44,
      RolPrenda.calzado => 0.34,
      _ => 0.30,
    };

    // 1) Columna central: cuerpo y zapatos en el orden natural de la silueta.
    final centrales = <AssistantFlatLayPieza>[
      ...de(RolPrenda.superior),
      ...de(RolPrenda.inferior),
      ...de(RolPrenda.vestido),
      ...de(RolPrenda.calzado),
    ];
    const solape = 0.025;
    var total = 0.0;
    for (var i = 0; i < centrales.length; i++) {
      total += altoDe(centrales[i].rol);
      if (i > 0) {
        total -= solape;
      }
    }
    // Margen de seguridad: con datos inesperados la columna se encoge antes
    // que desbordar, sin recortar ninguna pieza.
    final escala = total > 0.92 ? 0.92 / total : 1.0;
    total *= escala;
    // TASK-145: la silueta sube un poco para dejar aire a accesorios y botones.
    var cursor = (1 - total) / 2 - 0.04;
    if (cursor < 0) {
      cursor = 0;
    }
    for (final pieza in centrales) {
      final ancho = anchoDe(pieza.rol);
      final alto = altoDe(pieza.rol) * escala;
      zonas[pieza] = _Zona((1 - ancho) / 2, cursor, ancho, alto);
      cursor += alto - solape * escala;
    }
    final primerTop = centrales.isEmpty ? 0.5 : zonas[centrales.first]!.top;
    final columnaBottom = (1 + total) / 2;

    // 2) Lateral derecho: chaqueta a la altura de la blusa/short, levemente
    //    rotada para que se apoye de forma natural sobre el conjunto.
    const anchoChaqueta = 0.26;
    const altoChaqueta = 0.34;
    for (final chaqueta in de(RolPrenda.chaqueta)) {
      zonas[chaqueta] = _Zona(
        1 - anchoChaqueta - 0.02,
        (primerTop + 0.01).clamp(0.02, 1 - altoChaqueta - 0.02),
        anchoChaqueta,
        altoChaqueta,
        rotacion: 0.06,
      );
    }

    // 3) Lateral izquierdo superior: accesorios pequeños a la altura de la
    //    blusa; si hay varios se apilan en dos columnas suaves.
    final accesorios = de(RolPrenda.accesorio);
    for (var i = 0; i < accesorios.length; i++) {
      final ancho = i == 0 ? 0.20 : 0.17;
      final alto = i == 0 ? 0.13 : 0.11;
      zonas[accesorios[i]] = _Zona(
        0.015 + (i.isEven ? 0.0 : 0.02),
        // TASK-145: los accesorios bajan para no competir con la prenda
        // principal, que ahora ocupa más espacio.
        (primerTop + 0.07 + i * 0.115).clamp(0.01, 0.80),
        ancho,
        alto,
        rotacion: i.isEven ? -0.08 : 0.08,
      );
    }

    // 4) Lateral izquierdo inferior: cartera/bolso a la altura del short o de
    //    los zapatos, alineada con el final de la columna.
    final carteras = de(RolPrenda.cartera);
    for (var i = 0; i < carteras.length; i++) {
      zonas[carteras[i]] = _Zona(
        0.02,
        (columnaBottom - 0.26 + i * 0.05).clamp(0.26, 0.72),
        0.24,
        0.24,
        rotacion: -0.05,
      );
    }
    return zonas;
  }
}

/// Recorta el cuadrado de la foto para que no parezca un recuadro encima de
/// las demás prendas: óvalo en complementos y calzado, rectángulo redondeado
/// con la forma general de la prenda en el resto.
class _RecorteClipper extends CustomClipper<Path> {
  const _RecorteClipper(this.rol);

  final RolPrenda rol;

  @override
  Path getClip(Size size) {
    final rect = Offset.zero & size;
    switch (rol) {
      case RolPrenda.accesorio:
      case RolPrenda.cartera:
      case RolPrenda.calzado:
        return Path()..addOval(rect);
      default:
        // Margen interior: las fotos suelen traer fondo alrededor de la prenda
        // y así no se ve el recuadro sobre el lienzo blanco.
        final inset = size.shortestSide * 0.08;
        final ajustado = Rect.fromLTRB(
          rect.left + inset,
          rect.top + inset,
          rect.right - inset,
          rect.bottom - inset,
        );
        return Path()..addRRect(
          RRect.fromRectAndRadius(
            ajustado,
            Radius.circular(ajustado.shortestSide * 0.24),
          ),
        );
    }
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) =>
      oldClipper is! _RecorteClipper || oldClipper.rol != rol;
}
