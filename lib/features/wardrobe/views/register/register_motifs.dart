// TASK-101-FE — Motivos locales del flujo «Registrar prenda».
//
// Ornamentos y glifos dibujados con CustomPainter/Iconos del propio Flutter.
// No descargan imágenes, no crean assets nuevos, no reciben foco ni semántica
// y no codifican estado: la selección real siempre la comunican etiquetas,
// chips y semántica de los controles existentes.

import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Lienzo pastel continuo: lavanda → marfil → rosa, con dos curvas suaves.
class RegisterBackdropPainter extends CustomPainter {
  const RegisterBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            StyleMateColors.smLavender.withValues(alpha: 0.62),
            StyleMateColors.surfaceEditorial.withValues(alpha: 0),
            StyleMateColors.smPink.withValues(alpha: 0.14),
          ],
          stops: const <double>[0, 0.52, 1],
        ).createShader(rect),
    );

    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.85, -0.72),
          radius: 0.9,
          colors: <Color>[
            StyleMateColors.smPink.withValues(alpha: 0.16),
            StyleMateColors.smPink.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );

    final curve = Paint()
      ..color = StyleMateColors.smPrimary.withValues(alpha: 0.09)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawPath(
      Path()
        ..moveTo(-size.width * 0.05, size.height * 0.22)
        ..cubicTo(
          size.width * 0.26,
          size.height * 0.04,
          size.width * 0.54,
          size.height * 0.34,
          size.width * 1.05,
          size.height * 0.10,
        ),
      curve,
    );
    canvas.drawPath(
      Path()
        ..moveTo(-size.width * 0.08, size.height * 0.88)
        ..cubicTo(
          size.width * 0.30,
          size.height * 0.74,
          size.width * 0.60,
          size.height * 1.00,
          size.width * 1.08,
          size.height * 0.80,
        ),
      curve,
    );

    canvas.drawPath(
      Path()
        ..moveTo(0, size.height)
        ..lineTo(0, size.height * 0.92)
        ..quadraticBezierTo(
          size.width * 0.30,
          size.height * 0.88,
          size.width * 0.44,
          size.height,
        )
        ..close(),
      Paint()
        ..color = StyleMateColors.smLavender.withValues(alpha: 0.22)
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant RegisterBackdropPainter oldDelegate) => false;
}

/// Percha, flor y lazo en los márgenes. No informan ni se enfocan.
class RegisterOrnamentPainter extends CustomPainter {
  const RegisterOrnamentPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final ink = Paint()
      ..color = StyleMateColors.smDeepPurple.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final faint = Paint()
      ..color = StyleMateColors.smPrimary.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..isAntiAlias = true;
    final dot = Paint()
      ..color = StyleMateColors.smPink.withValues(alpha: 0.24)
      ..isAntiAlias = true;

    // Percha, arriba a la derecha.
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.80, size.height * 0.07)
        ..cubicTo(
          size.width * 0.82,
          size.height * 0.035,
          size.width * 0.86,
          size.height * 0.035,
          size.width * 0.88,
          size.height * 0.07,
        )
        ..moveTo(size.width * 0.84, size.height * 0.065)
        ..lineTo(size.width * 0.72, size.height * 0.14)
        ..lineTo(size.width * 0.96, size.height * 0.14)
        ..close(),
      ink,
    );

    // Flor de línea, abajo a la izquierda.
    final flower = Offset(size.width * 0.10, size.height * 0.86);
    for (var i = 0; i < 5; i++) {
      final angle = i * (math.pi / 2.5);
      canvas.drawOval(
        Rect.fromCenter(
          center: flower + Offset(math.cos(angle) * 9, math.sin(angle) * 9),
          width: 12,
          height: 7,
        ),
        faint,
      );
    }
    canvas.drawCircle(flower, 2.5, dot);

    canvas.drawCircle(Offset(size.width * 0.92, size.height * 0.34), 3, dot);
    canvas.drawCircle(Offset(size.width * 0.95, size.height * 0.38), 2, dot);
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.05, size.height * 0.40)
        ..lineTo(size.width * 0.13, size.height * 0.40),
      faint,
    );
  }

  @override
  bool shouldRepaint(covariant RegisterOrnamentPainter oldDelegate) => false;
}

/// Borde redondeado con curva dorada puntual sobre la foto real.
class RegisterPhotoFramePainter extends CustomPainter {
  const RegisterPhotoFramePainter({this.gold = false});

  final bool gold;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final radius = Radius.circular(20);
    final rect = RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: radius,
      topRight: radius,
      bottomLeft: radius,
      bottomRight: radius,
    );
    canvas.drawRRect(
      rect,
      Paint()
        ..color = (gold ? StyleMateColors.smGold : StyleMateColors.smLavender)
            .withValues(alpha: gold ? 0.85 : 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = gold ? 2.4 : 1.4
        ..isAntiAlias = true,
    );
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.66, size.height)
        ..quadraticBezierTo(
          size.width * 0.90,
          size.height * 0.92,
          size.width,
          size.height * 0.72,
        ),
      Paint()
        ..color = StyleMateColors.smGold.withValues(alpha: gold ? 0.9 : 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = gold ? 2 : 1.3
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant RegisterPhotoFramePainter oldDelegate) =>
      oldDelegate.gold != gold;
}

/// Sello local de confirmación: anillo dorado, centro lavanda y check.
class RegisterSealPainter extends CustomPainter {
  const RegisterSealPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    canvas.drawCircle(
      center,
      radius - 1,
      Paint()
        ..color = StyleMateColors.smGold.withValues(alpha: 0.22)
        ..isAntiAlias = true,
    );
    canvas.drawCircle(
      center,
      radius - 1,
      Paint()
        ..color = StyleMateColors.smGold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..isAntiAlias = true,
    );
    canvas.drawCircle(
      center,
      radius - 6,
      Paint()
        ..color = StyleMateColors.smLavender
        ..isAntiAlias = true,
    );
    final check = Path()
      ..moveTo(center.dx - radius * 0.34, center.dy)
      ..lineTo(center.dx - radius * 0.08, center.dy + radius * 0.26)
      ..lineTo(center.dx + radius * 0.38, center.dy - radius * 0.28);
    canvas.drawPath(
      check,
      Paint()
        ..color = StyleMateColors.smPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant RegisterSealPainter oldDelegate) => false;
}

/// Ilustración lineal de las 9 categorías reales, sin emojis ni assets nuevos.
class RegisterCategoryGlyphPainter extends CustomPainter {
  const RegisterCategoryGlyphPainter({required this.id});

  final String id;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final stroke = Paint()
      ..color = StyleMateColors.smPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final fill = Paint()
      ..color = StyleMateColors.smLavender.withValues(alpha: 0.55)
      ..isAntiAlias = true;

    final w = size.width;
    final h = size.height;
    final path = Path();

    switch (id) {
      case 'blusas-tops':
        path
          ..moveTo(w * 0.34, h * 0.22)
          ..lineTo(w * 0.20, h * 0.34)
          ..lineTo(w * 0.28, h * 0.48)
          ..lineTo(w * 0.30, h * 0.40)
          ..lineTo(w * 0.30, h * 0.80)
          ..lineTo(w * 0.70, h * 0.80)
          ..lineTo(w * 0.70, h * 0.40)
          ..lineTo(w * 0.72, h * 0.48)
          ..lineTo(w * 0.80, h * 0.34)
          ..lineTo(w * 0.66, h * 0.22)
          ..quadraticBezierTo(w * 0.50, h * 0.40, w * 0.34, h * 0.22)
          ..close();
        break;
      case 'pantalones':
        path
          ..moveTo(w * 0.28, h * 0.18)
          ..lineTo(w * 0.72, h * 0.18)
          ..lineTo(w * 0.66, h * 0.82)
          ..lineTo(w * 0.53, h * 0.82)
          ..lineTo(w * 0.50, h * 0.46)
          ..lineTo(w * 0.47, h * 0.82)
          ..lineTo(w * 0.34, h * 0.82)
          ..close();
        break;
      case 'faldas':
        path
          ..moveTo(w * 0.34, h * 0.20)
          ..lineTo(w * 0.66, h * 0.20)
          ..lineTo(w * 0.84, h * 0.80)
          ..quadraticBezierTo(w * 0.50, h * 0.92, w * 0.16, h * 0.80)
          ..close();
        break;
      case 'shorts':
        path
          ..moveTo(w * 0.28, h * 0.24)
          ..lineTo(w * 0.72, h * 0.24)
          ..lineTo(w * 0.68, h * 0.66)
          ..lineTo(w * 0.53, h * 0.66)
          ..lineTo(w * 0.50, h * 0.44)
          ..lineTo(w * 0.47, h * 0.66)
          ..lineTo(w * 0.32, h * 0.66)
          ..close();
        break;
      case 'vestidos':
        path
          ..moveTo(w * 0.36, h * 0.18)
          ..lineTo(w * 0.24, h * 0.30)
          ..lineTo(w * 0.32, h * 0.42)
          ..lineTo(w * 0.26, h * 0.82)
          ..quadraticBezierTo(w * 0.50, h * 0.92, w * 0.74, h * 0.82)
          ..lineTo(w * 0.68, h * 0.42)
          ..lineTo(w * 0.76, h * 0.30)
          ..lineTo(w * 0.64, h * 0.18)
          ..quadraticBezierTo(w * 0.50, h * 0.34, w * 0.36, h * 0.18)
          ..close();
        break;
      case 'chaquetas':
        path
          ..moveTo(w * 0.34, h * 0.18)
          ..lineTo(w * 0.20, h * 0.32)
          ..lineTo(w * 0.28, h * 0.44)
          ..lineTo(w * 0.28, h * 0.82)
          ..lineTo(w * 0.72, h * 0.82)
          ..lineTo(w * 0.72, h * 0.44)
          ..lineTo(w * 0.80, h * 0.32)
          ..lineTo(w * 0.66, h * 0.18)
          ..lineTo(w * 0.50, h * 0.42)
          ..close();
        break;
      case 'calzado':
        path
          ..moveTo(w * 0.18, h * 0.36)
          ..lineTo(w * 0.40, h * 0.36)
          ..quadraticBezierTo(w * 0.52, h * 0.58, w * 0.82, h * 0.66)
          ..quadraticBezierTo(w * 0.88, h * 0.78, w * 0.72, h * 0.78)
          ..lineTo(w * 0.18, h * 0.78)
          ..close();
        canvas.drawPath(path, fill);
        canvas.drawPath(path, stroke);
        return;
      case 'carteras':
        path
          ..moveTo(w * 0.22, h * 0.40)
          ..lineTo(w * 0.78, h * 0.40)
          ..lineTo(w * 0.72, h * 0.80)
          ..lineTo(w * 0.28, h * 0.80)
          ..close();
        canvas.drawPath(path, fill);
        canvas.drawPath(path, stroke);
        canvas.drawPath(
          Path()
            ..moveTo(w * 0.36, h * 0.40)
            ..quadraticBezierTo(w * 0.50, h * 0.12, w * 0.64, h * 0.40),
          stroke,
        );
        return;
      case 'accesorios':
        path
          ..moveTo(w * 0.50, h * 0.26)
          ..cubicTo(w * 0.52, h * 0.18, w * 0.62, h * 0.18, w * 0.64, h * 0.26)
          ..moveTo(w * 0.57, h * 0.25)
          ..lineTo(w * 0.26, h * 0.56)
          ..lineTo(w * 0.74, h * 0.56)
          ..close();
        canvas.drawPath(path, stroke);
        canvas.drawCircle(Offset(w * 0.50, h * 0.72), h * 0.08, stroke);
        return;
      default:
        canvas.drawCircle(size.center(Offset.zero), h * 0.24, stroke);
        return;
    }
    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(covariant RegisterCategoryGlyphPainter oldDelegate) =>
      oldDelegate.id != id;
}

/// Glifo local para estilo, clima y ocasiones; la etiqueta acompaña siempre.
class RegisterGlyph extends StatelessWidget {
  const RegisterGlyph({
    super.key,
    required this.id,
    this.category = false,
    this.size = 28,
  });

  final String id;
  final bool category;
  final double size;

  static IconData _iconFor(String id) => switch (id) {
    'casual' => flutter.Icons.checkroom_outlined,
    'formal' => flutter.Icons.business_center_outlined,
    'deportivo' => flutter.Icons.sports_soccer_outlined,
    'calido' => flutter.Icons.wb_sunny_outlined,
    'templado' => flutter.Icons.cloud_outlined,
    'frio' => flutter.Icons.ac_unit,
    'lluvioso' => flutter.Icons.umbrella_outlined,
    'universidad' => flutter.Icons.school_outlined,
    'trabajo' => flutter.Icons.work_outline,
    'cita' => flutter.Icons.favorite_border,
    'fiesta' => flutter.Icons.celebration_outlined,
    'evento_formal' => flutter.Icons.event_outlined,
    'salida_casual' => flutter.Icons.weekend_outlined,
    _ => flutter.Icons.check_circle_outline,
  };

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: size,
      height: size,
      child: category
          ? CustomPaint(painter: RegisterCategoryGlyphPainter(id: id))
          : Icon(
              _iconFor(id),
              size: size * 0.72,
              color: StyleMateTheme.primary,
            ),
    ),
  );
}
