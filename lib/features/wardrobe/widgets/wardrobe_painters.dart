// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Motivos florales/satinados pintados localmente para el header de Mi
/// armario. Solo formas geométricas suaves; sin imágenes ni recursos remotos.
class WardrobeFloralPainter extends CustomPainter {
  const WardrobeFloralPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final petal = Paint()
      ..style = PaintingStyle.fill
      ..color = StyleMateTheme.primary.withValues(alpha: 0.10);
    final satin = Paint()
      ..style = PaintingStyle.fill
      ..color = StyleMateTheme.primary.withValues(alpha: 0.06);
    final gold = Paint()
      ..style = PaintingStyle.fill
      ..color = StyleMateTheme.tertiary.withValues(alpha: 0.16);

    final cx = size.width * 0.5;
    final cy = size.height * 0.52;

    // Pétalos laterales (efecto satinado suave).
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx - 46, cy - 8), width: 62, height: 38),
      petal,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx + 46, cy - 8), width: 62, height: 38),
      petal,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx - 30, cy + 26), width: 52, height: 34),
      satin,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx + 30, cy + 26), width: 52, height: 34),
      satin,
    );

    // Detalle dorado central.
    canvas.drawCircle(Offset(cx, cy), 9, gold);
    canvas.drawCircle(
      Offset(cx, cy),
      5,
      Paint()
        ..color = StyleMateTheme.complementary.withValues(alpha: 0.92),
    );
  }

  @override
  bool shouldRepaint(covariant WardrobeFloralPainter old) => false;
}

/// Acento floral/dorado discreto para el panel de filtros (BottomSheet).
class WardrobeSheetAccentPainter extends CustomPainter {
  const WardrobeSheetAccentPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final gold = Paint()
      ..style = PaintingStyle.fill
      ..color = StyleMateTheme.tertiary.withValues(alpha: 0.18);
    final cx = size.width * 0.5;
    final cy = size.height * 0.5;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: 10),
      3.6,
      -2.0,
      false,
      gold,
    );
    canvas.drawCircle(Offset(cx - 9, cy - 2), 3, gold);
    canvas.drawCircle(Offset(cx + 9, cy - 2), 3, gold);
  }

  @override
  bool shouldRepaint(covariant WardrobeSheetAccentPainter old) => false;
}

/// Ilustración local (CustomPainter) de una categoría del guardarropa.
/// Sin emojis; solo formas geométricas del catálogo real de prendas.
class WardrobeCategoryIconPainter extends CustomPainter {
  final String categoryId;
  final Color color;

  const WardrobeCategoryIconPainter(this.categoryId, {required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..color = color;
    final cx = size.width / 2;
    final cy = size.height / 2;

    if (categoryId == 'blusas-tops') {
      _drawTops(canvas, cx, cy, paint);
    } else if (categoryId == 'pantalones') {
      _drawPants(canvas, cx, cy, paint);
    } else if (categoryId == 'faldas') {
      _drawSkirt(canvas, cx, cy, paint);
    } else if (categoryId == 'shorts') {
      _drawShorts(canvas, cx, cy, paint);
    } else if (categoryId == 'vestidos') {
      _drawDress(canvas, cx, cy, paint);
    } else if (categoryId == 'chaquetas') {
      _drawJacket(canvas, cx, cy, paint);
    } else if (categoryId == 'calzado') {
      _drawShoe(canvas, cx, cy, paint);
    } else if (categoryId == 'carteras') {
      _drawBag(canvas, cx, cy, paint);
    } else if (categoryId == 'accesorios') {
      _drawAccessory(canvas, cx, cy, paint);
    } else {
      _drawTops(canvas, cx, cy, paint);
    }
  }

  static void _drawTops(Canvas c, double cx, double cy, Paint p) {
    c.drawCircle(Offset(cx, cy - 5), 5, p);
    c.drawRect(Rect.fromLTWH(cx - 10, cy + 1, 20, 11), p);
    c.drawRect(Rect.fromLTWH(cx - 13, cy + 2, 4, 6), p);
    c.drawRect(Rect.fromLTWH(cx + 9, cy + 2, 4, 6), p);
  }

  static void _drawPants(Canvas c, double cx, double cy, Paint p) {
    c.drawRect(Rect.fromLTWH(cx - 11, cy - 7, 16, 4), p);
    c.drawRect(Rect.fromLTWH(cx - 11, cy - 3, 5, 10), p);
    c.drawRect(Rect.fromLTWH(cx + 6, cy - 3, 5, 10), p);
  }

  static void _drawSkirt(Canvas c, double cx, double cy, Paint p) {
    final skirt = Path()
      ..moveTo(cx - 10, cy + 10)
      ..lineTo(cx - 6, cy - 5)
      ..lineTo(cx + 6, cy - 5)
      ..lineTo(cx + 10, cy + 10)
      ..close();
    c.drawPath(skirt, p);
    c.drawRect(Rect.fromLTWH(cx - 9, cy - 7, 10, 3), p);
  }

  static void _drawShorts(Canvas c, double cx, double cy, Paint p) {
    c.drawRect(Rect.fromLTWH(cx - 10, cy - 5, 14, 4), p);
    c.drawRect(Rect.fromLTWH(cx - 10, cy - 1, 5, 7), p);
    c.drawRect(Rect.fromLTWH(cx + 5, cy - 1, 5, 7), p);
  }

  static void _drawDress(Canvas c, double cx, double cy, Paint p) {
    final dress = Path()
      ..moveTo(cx - 10, cy + 11)
      ..lineTo(cx, cy - 6)
      ..lineTo(cx + 10, cy + 11)
      ..close();
    c.drawPath(dress, p);
    c.drawCircle(Offset(cx, cy - 9), 4, p);
  }

  static void _drawJacket(Canvas c, double cx, double cy, Paint p) {
    c.drawRect(Rect.fromLTWH(cx - 10, cy - 2, 20, 12), p);
    final collar = Path()
      ..moveTo(cx - 6, cy - 2)
      ..lineTo(cx, cy - 7)
      ..lineTo(cx + 6, cy - 2)
      ..close();
    c.drawPath(collar, p);
  }

  static void _drawShoe(Canvas c, double cx, double cy, Paint p) {
    c.drawRect(Rect.fromLTWH(cx - 9, cy - 1, 12, 9), p);
    c.drawOval(Rect.fromLTWH(cx + 2, cy + 5, 8, 5), p);
  }

  static void _drawBag(Canvas c, double cx, double cy, Paint p) {
    final bag = Path()
      ..moveTo(cx - 8, cy + 10)
      ..lineTo(cx - 5, cy - 4)
      ..lineTo(cx + 5, cy - 4)
      ..lineTo(cx + 8, cy + 10)
      ..close();
    c.drawPath(bag, p);
    c.drawArc(
      Rect.fromCircle(center: Offset(cx, cy - 5), radius: 6),
      3.14,
      -3.14,
      false,
      p,
    );
  }

  static void _drawAccessory(Canvas c, double cx, double cy, Paint p) {
    c.drawCircle(Offset(cx, cy), 6, p);
    c.drawArc(
      Rect.fromCircle(center: Offset(cx, cy - 2), radius: 7),
      3.4,
      -2.5,
      false,
      p,
    );
  }

  @override
  bool shouldRepaint(covariant WardrobeCategoryIconPainter old) =>
      old.categoryId != categoryId || old.color != color;
}
