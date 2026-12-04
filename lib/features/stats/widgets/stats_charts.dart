// Gráficos propios de Flutter (TASK-059 §4): CustomPainter para el anillo y
// filas de barras con etiqueta y valor visibles. Sin Power BI, sin navegador,
// sin dependencias nuevas y sin depender del color para leer el dato.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/stats/models/stats_models.dart';

/// Anillo de rotación de 88 px. El arco violeta son los outfits usados
/// distintos; el arco lavanda con borde son los guardados sin usar en el periodo.
/// Si los datos son incoherentes NO se dibuja un arco recortado.
class AnilloRotacion extends StatelessWidget {
  const AnilloRotacion({
    super.key,
    required this.porcentaje,
    required this.usados,
    required this.guardados,
    this.incoherente = false,
  });

  final String porcentaje;
  final int usados;
  final int guardados;
  final bool incoherente;

  @override
  Widget build(BuildContext context) {
    final fraccion = guardados <= 0
        ? 0.0
        : (usados / guardados).clamp(0.0, 1.0);
    final etiqueta =
        'Rotación $porcentaje. $usados de $guardados outfits guardados '
        'se usaron en el periodo';
    return Semantics(
      container: true,
      label: incoherente
          ? '$etiqueta. Revisa tus outfits guardados.'
          : etiqueta,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 88,
                height: 88,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      painter: _PintorAnillo(
                        fraccion: fraccion,
                        dibujarArco: !incoherente && fraccion > 0,
                      ),
                      size: const Size.square(88),
                    ),
                    Text(
                      porcentaje,
                      key: const ValueKey<String>('stats-rotacion-valor'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: StyleMateTheme.contrast,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$usados de $guardados outfits guardados',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: StyleMateTheme.contrast,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const _Muestra(
                      texto: 'Usados',
                      color: StyleMateTheme.primary,
                    ),
                    const SizedBox(height: 4),
                    const _Muestra(
                      texto: 'Sin usar',
                      color: StyleMateTheme.secondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'De cada 100 outfits guardados, cuántos distintos se usaron '
            'en el periodo.',
            style: const TextStyle(
              fontSize: 11,
              color: StyleMateTheme.muted,
              height: 1.4,
            ),
          ),
          if (incoherente)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Revisa tus outfits guardados.',
                key: ValueKey<String>('stats-rotacion-incoherente'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: StyleMateTheme.contrast,
                  height: 1.3,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Muestra extends StatelessWidget {
  const _Muestra({required this.texto, required this.color});

  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: StyleMateTheme.primary, width: 1),
        ),
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          texto,
          style: const TextStyle(
            fontSize: 11,
            color: StyleMateTheme.contrast,
            height: 1.3,
          ),
        ),
      ),
    ],
  );
}

class _PintorAnillo extends CustomPainter {
  const _PintorAnillo({required this.fraccion, required this.dibujarArco});

  final double fraccion;
  final bool dibujarArco;

  @override
  void paint(Canvas canvas, Size size) {
    final centro = Offset(size.width / 2, size.height / 2);
    final radio = size.width / 2 - 8;
    canvas.drawCircle(
      centro,
      radio + 5,
      Paint()
        ..color = StyleMateTheme.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.drawCircle(
      centro,
      radio,
      Paint()
        ..color = StyleMateTheme.secondary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10,
    );
    if (dibujarArco) {
      canvas.drawArc(
        Rect.fromCircle(center: centro, radius: radio),
        -math.pi / 2,
        2 * math.pi * fraccion,
        false,
        Paint()
          ..color = StyleMateTheme.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PintorAnillo old) =>
      old.fraccion != fraccion || old.dibujarArco != dibujarArco;
}

/// Barras horizontales con rótulo y valor siempre visibles. Nunca se pintan
/// barras con cero supuesto: la lista ya viene filtrada y limitada a 6 filas.
class GraficoBarras extends StatelessWidget {
  const GraficoBarras({
    super.key,
    required this.titulo,
    required this.barras,
    this.sufijo = 'usos',
    this.leyenda,
    this.nota,
    this.mostrarColores = false,
  });

  final String titulo;
  final List<BarraResumen> barras;
  final String sufijo;
  final String? leyenda;
  final String? nota;
  final bool mostrarColores;

  @override
  Widget build(BuildContext context) {
    final mayor = barras.fold<int>(
      0,
      (maximo, barra) => barra.valor > maximo ? barra.valor : maximo,
    );
    final descripcion = <String>[
      titulo,
      for (final barra in barras)
        '${barra.etiqueta}, ${barra.valor} $sufijo${barra.detalle == null ? '' : ', ${barra.detalle}'}',
      ?leyenda,
      ?nota,
    ].join('. ');
    return Semantics(
      container: true,
      label: descripcion,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            titulo,
            key: ValueKey<String>('grafico-$titulo'),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: StyleMateTheme.contrast,
              height: 1.3,
            ),
          ),
          if (leyenda != null) ...[
            const SizedBox(height: 4),
            Text(
              leyenda!,
              style: const TextStyle(
                fontSize: 11,
                color: StyleMateTheme.muted,
                height: 1.3,
              ),
            ),
          ],
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final barra in barras)
                  _FilaBarra(
                    barra: barra,
                    mayor: mayor,
                    ancho: constraints.maxWidth,
                    sufijo: sufijo,
                    mostrarColor: mostrarColores,
                  ),
              ],
            ),
          ),
          if (nota != null) ...[
            const SizedBox(height: 6),
            Text(
              nota!,
              style: const TextStyle(
                fontSize: 11,
                color: StyleMateTheme.muted,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilaBarra extends StatelessWidget {
  const _FilaBarra({
    required this.barra,
    required this.mayor,
    required this.ancho,
    required this.sufijo,
    required this.mostrarColor,
  });

  final BarraResumen barra;
  final int mayor;
  final double ancho;
  final String sufijo;
  final bool mostrarColor;

  @override
  Widget build(BuildContext context) {
    final fraccion = mayor <= 0 ? 0.0 : barra.valor / mayor;
    final valor = '${barra.valor} $sufijo';
    return Semantics(
      container: true,
      label:
          '${barra.etiqueta}, $valor'
          '${barra.detalle == null ? '' : ', ${barra.detalle}'}',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (mostrarColor) ...[
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: _colorDe(barra.detalle),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: StyleMateTheme.primary,
                          width: 1,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      barra.etiqueta,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: StyleMateTheme.contrast,
                        height: 1.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    valor,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.contrast,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
              if (barra.detalle != null) ...[
                const SizedBox(height: 2),
                Text(
                  barra.detalle!,
                  style: const TextStyle(
                    fontSize: 11,
                    color: StyleMateTheme.muted,
                    height: 1.3,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  height: 8,
                  width: ancho,
                  color: StyleMateTheme.line,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      height: 8,
                      width: (ancho * fraccion).clamp(0.0, ancho),
                      color: StyleMateTheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Las muestras son orientativas: el nombre y el valor se leen siempre.
  /// Un hex ausente nunca se inventa; se pinta lavanda sin fingir un color.
  Color _colorDe(String? hex) {
    if (hex == null) {
      return StyleMateTheme.secondary;
    }
    final texto = hex.replaceFirst('#', '');
    if (texto.length != 6) {
      return StyleMateTheme.secondary;
    }
    final valor = int.tryParse(texto, radix: 16);
    if (valor == null) {
      return StyleMateTheme.secondary;
    }
    return Color(0xFF000000 | valor);
  }
}
