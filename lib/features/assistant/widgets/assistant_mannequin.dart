import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';

/// Género del maniquí 2D del asistente.
///
/// Es una preferencia de presentación local: se elige en el clóset del chat y
/// vive solo en memoria. No se persiste en la base de datos, no viaja en el
/// contexto del outfit y no se envía a la API.
enum ManiquiGenero {
  mujer('Mujer'),
  hombre('Hombre'),
  neutro('Neutro');

  const ManiquiGenero(this.etiqueta);

  final String etiqueta;
}

/// Pieza real que se superpone a la silueta.
///
/// Solo contiene datos que ya existen en el armario de la sesión: rol,
/// etiqueta y la URL firmada de la foto propia (si está disponible). Nunca
/// crea ni inventa prendas.
@immutable
class ManiquiPieza {
  const ManiquiPieza({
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

/// Zona normalizada (fracciones del lienzo) donde se dibuja una pieza.
@immutable
class _Zona {
  const _Zona(this.left, this.top, this.width, this.height);

  final double left;
  final double top;
  final double width;
  final double height;
}

/// Muñeco 2D simple para previsualizar un outfit real.
///
/// La silueta se dibuja localmente según el género elegido y encima se colocan
/// las fotos reales de las prendas de la propuesta. Si una pieza no existe en
/// la propuesta, la zona simplemente queda vacía: la silueta se muestra sin
/// ella y nunca se rellena con una prenda inventada.
class AssistantMannequin extends StatelessWidget {
  const AssistantMannequin({
    super.key,
    required this.genero,
    required this.piezas,
  });

  final ManiquiGenero genero;
  final List<ManiquiPieza> piezas;

  static int _capa(RolPrenda rol) => switch (rol) {
    RolPrenda.vestido => 0,
    RolPrenda.inferior => 1,
    RolPrenda.superior => 2,
    RolPrenda.chaqueta => 3,
    RolPrenda.calzado => 4,
    RolPrenda.cartera => 5,
    RolPrenda.accesorio => 6,
  };

  static _Zona _zona(ManiquiPieza pieza) => switch (pieza.rol) {
    RolPrenda.vestido => const _Zona(0.25, 0.16, 0.50, 0.44),
    RolPrenda.inferior => const _Zona(0.27, 0.40, 0.46, 0.34),
    RolPrenda.superior => const _Zona(0.28, 0.165, 0.44, 0.24),
    RolPrenda.chaqueta => const _Zona(0.13, 0.155, 0.74, 0.34),
    RolPrenda.calzado => const _Zona(0.25, 0.86, 0.50, 0.12),
    RolPrenda.cartera => const _Zona(0.10, 0.47, 0.19, 0.16),
    RolPrenda.accesorio => _Zona(
      0.70,
      0.43 + pieza.posicion * 0.09,
      0.18,
      0.12,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final ordenadas = piezas.toList()
      ..sort((a, b) {
        final capa = _capa(a.rol).compareTo(_capa(b.rol));
        return capa != 0 ? capa : a.posicion.compareTo(b.posicion);
      });
    final descripcion = piezas.isEmpty
        ? 'sin prendas'
        : piezas
              .map((pieza) => '${pieza.rol.etiqueta}: ${pieza.etiqueta}')
              .join(', ');

    return Semantics(
      container: true,
      label: 'Muñeco ${genero.etiqueta.toLowerCase()} con tu outfit. $descripcion',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final disponible = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 260.0;
          final alto = (disponible / 0.52).clamp(320.0, 440.0).toDouble();
          final ancho = alto * 0.52 > disponible ? disponible : alto * 0.52;
          return Center(
            child: SizedBox(
              key: const ValueKey<String>('asistente-maniqui-lienzo'),
              width: ancho,
              height: alto,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _SiluetaPainter(genero: genero),
                    ),
                  ),
                  for (final pieza in ordenadas) _pieza(pieza, ancho, alto),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _pieza(ManiquiPieza pieza, double ancho, double alto) {
    final zona = _zona(pieza);
    return Positioned(
      left: zona.left * ancho,
      top: zona.top * alto,
      width: zona.width * ancho,
      height: zona.height * alto,
      child: StyleMatePhoto(
        key: ValueKey<String>(
          'asistente-maniqui-${pieza.rol.name}-${pieza.posicion}',
        ),
        imageUrl: pieza.fotoUrl,
        semanticLabel: '${pieza.rol.etiqueta}: ${pieza.etiqueta}',
        fit: BoxFit.contain,
        backgroundColor: Colors.transparent,
        cacheWidth: 256,
        emptyLabel: pieza.etiqueta,
      ),
    );
  }
}

/// Silueta plana de frente, sin 3D ni rasgos faciales.
///
/// El género solo ajusta proporciones (hombros, cintura y cadera) para que la
/// vista sea legible; no representa ni infiere datos de la persona.
class _SiluetaPainter extends CustomPainter {
  const _SiluetaPainter({required this.genero});

  final ManiquiGenero genero;

  @override
  void paint(Canvas canvas, Size size) {
    final ancho = size.width;
    final alto = size.height;
    final centro = ancho / 2;

    final hombros = switch (genero) {
      ManiquiGenero.mujer => 0.36,
      ManiquiGenero.hombre => 0.46,
      ManiquiGenero.neutro => 0.41,
    };
    final cintura = switch (genero) {
      ManiquiGenero.mujer => 0.26,
      ManiquiGenero.hombre => 0.35,
      ManiquiGenero.neutro => 0.30,
    };
    final cadera = switch (genero) {
      ManiquiGenero.mujer => 0.38,
      ManiquiGenero.hombre => 0.32,
      ManiquiGenero.neutro => 0.35,
    };

    final relleno = Paint()..color = StyleMateTheme.secondary;
    final borde = Paint()
      ..color = StyleMateTheme.primary.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // Sombra suave bajo los pies.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(centro, alto * 0.965),
        width: ancho * 0.42,
        height: alto * 0.02,
      ),
      Paint()..color = StyleMateTheme.primary.withValues(alpha: 0.18),
    );

    // Cabeza y cuello.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(centro, alto * 0.075),
        width: ancho * 0.17,
        height: alto * 0.078,
      ),
      relleno,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(centro, alto * 0.145),
          width: ancho * 0.07,
          height: alto * 0.05,
        ),
        const Radius.circular(4),
      ),
      relleno,
    );

    // Torso con hombros, cintura y cadera.
    final torso = Path()
      ..moveTo(centro - ancho * hombros / 2, alto * 0.165)
      ..quadraticBezierTo(
        centro - ancho * cintura / 2,
        alto * 0.31,
        centro - ancho * cadera / 2,
        alto * 0.47,
      )
      ..lineTo(centro + ancho * cadera / 2, alto * 0.47)
      ..quadraticBezierTo(
        centro + ancho * cintura / 2,
        alto * 0.31,
        centro + ancho * hombros / 2,
        alto * 0.165,
      )
      ..close();
    canvas
      ..drawPath(torso, relleno)
      ..drawPath(torso, borde);

    // Brazos largos y simples junto al torso.
    final brazo = Paint()
      ..color = StyleMateTheme.secondary
      ..strokeWidth = ancho * 0.075
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(
        Offset(centro - ancho * hombros / 2, alto * 0.18),
        Offset(centro - ancho * 0.27, alto * 0.49),
        brazo,
      )
      ..drawLine(
        Offset(centro + ancho * hombros / 2, alto * 0.18),
        Offset(centro + ancho * 0.27, alto * 0.49),
        brazo,
      );

    // Piernas y pies.
    final pierna = Paint()
      ..color = StyleMateTheme.secondary
      ..strokeWidth = ancho * 0.095
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(
        Offset(centro - ancho * 0.09, alto * 0.46),
        Offset(centro - ancho * 0.11, alto * 0.92),
        pierna,
      )
      ..drawLine(
        Offset(centro + ancho * 0.09, alto * 0.46),
        Offset(centro + ancho * 0.11, alto * 0.92),
        pierna,
      );
    final pie = Paint()..color = StyleMateTheme.secondary;
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: Offset(centro - ancho * 0.12, alto * 0.945),
          width: ancho * 0.13,
          height: alto * 0.025,
        ),
        pie,
      )
      ..drawOval(
        Rect.fromCenter(
          center: Offset(centro + ancho * 0.12, alto * 0.945),
          width: ancho * 0.13,
          height: alto * 0.025,
        ),
        pie,
      );
  }

  @override
  bool shouldRepaint(covariant _SiluetaPainter oldDelegate) =>
      oldDelegate.genero != genero;
}
