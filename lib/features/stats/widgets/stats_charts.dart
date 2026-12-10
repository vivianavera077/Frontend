// Gráficos propios de Flutter (TASK-059 §4): CustomPainter para el anillo y
// filas de barras con etiqueta y valor visibles. Sin Power BI, sin navegador,
// sin dependencias nuevas y sin depender del color para leer el dato.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/features/stats/models/stats_models.dart';

// Paleta Old Money de la pestaña Estadísticas (TASK-185). Son los mismos
// tokens de «Mi armario»: no se redefinen colores de otras pantallas.
const Color _oro = StyleMateColors.oldMoneyGold;
const Color _texto = StyleMateColors.oldMoneyText;
const Color _linea = StyleMateColors.oldMoneyLine;
const Color _apagado = StyleMateColors.oldMoneyMuted;
const Color _oroSuave = StyleMateColors.oldMoneyGoldSoft;

/// Anillo de rotación grande (TASK-187, ≈220–240 px): el arco oscuro son los
/// outfits usados distintos y el fondo dorado suave son los guardados sin usar
/// en el periodo. El porcentaje va dentro, en Playfair, y debajo la leyenda.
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

  /// Diámetro máximo del anillo según el contrato visual.
  static const double diametroMaximo = 232;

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
          LayoutBuilder(
            builder: (context, constraints) {
              final disponible = constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : diametroMaximo;
              final diametro = math.min(diametroMaximo, disponible);
              return Center(
                child: SizedBox(
                  key: const ValueKey<String>('stats-rotacion-anillo'),
                  width: diametro,
                  height: diametro,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        painter: _PintorAnillo(
                          fraccion: fraccion,
                          dibujarArco: !incoherente && fraccion > 0,
                        ),
                        size: Size.square(diametro),
                      ),
                      Padding(
                        padding: EdgeInsets.all(diametro * 0.2),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            porcentaje,
                            key: const ValueKey<String>('stats-rotacion-valor'),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            style: const TextStyle(
                              fontFamily: StyleMateTypography.fontDisplay,
                              fontFamilyFallback:
                                  StyleMateTypography.fontFamilyFallback,
                              fontSize: 46,
                              fontWeight: FontWeight.w600,
                              color: _texto,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            '$usados de $guardados outfits guardados usados',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: StyleMateTypography.fontDisplay,
              fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _texto,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 4,
            children: const <Widget>[
              _Muestra(texto: 'Usados', color: _texto),
              _Muestra(texto: 'Sin usar', color: _oroSuave),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'De cada 100 outfits guardados, cuántos distintos se usaron '
            'en el periodo.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: _apagado, height: 1.4),
          ),
          if (incoherente)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Revisa tus outfits guardados.',
                key: const ValueKey<String>('stats-rotacion-incoherente'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _texto,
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
          border: Border.all(color: _oro, width: 1),
        ),
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          texto,
          style: const TextStyle(fontSize: 11, color: _texto, height: 1.3),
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
    final centro = size.center(Offset.zero);
    // El grosor acompaña al diámetro para que el anillo grande no se vea como
    // una línea fina, sin llegar a estrechar el porcentaje central.
    final grosor = math.max(8.0, math.min(16.0, size.width * 0.055));
    final radio = size.width / 2 - grosor / 2 - 4;
    if (radio <= 0) {
      return;
    }
    // Aro exterior fino dorado: un marco, no un dato.
    canvas.drawCircle(
      centro,
      radio + grosor / 2 + 2,
      Paint()
        ..color = _oro
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.drawCircle(
      centro,
      radio,
      Paint()
        ..color = _oroSuave
        ..style = PaintingStyle.stroke
        ..strokeWidth = grosor,
    );
    if (dibujarArco) {
      canvas.drawArc(
        Rect.fromCircle(center: centro, radius: radio),
        -math.pi / 2,
        2 * math.pi * fraccion,
        false,
        Paint()
          ..color = _texto
          ..style = PaintingStyle.stroke
          ..strokeWidth = grosor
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

/// Etiquetas del eje horizontal de [GraficoUsoPeriodo].
///
/// Hasta 7 días se rotula cada día; con periodos mayores se agrupa en tramos
/// de 7 días («1-7», «8-14», …). Función pura para probarla sin pintar.
List<String> etiquetasDelEje(int dias) {
  if (dias <= 0) {
    return const <String>[];
  }
  if (dias <= 7) {
    return <String>[for (var i = 1; i <= dias; i++) '$i'];
  }
  return <String>[
    for (var inicio = 0; inicio < dias; inicio += 7)
      '${inicio + 1}-${inicio + 7 > dias ? dias : inicio + 7}',
  ];
}

/// Gráfico «Uso del periodo» (TASK-185): dos series suaves de [serieDiaria],
/// usos en oscuro y planificados en dorado con área suave bajo la dorada.
///
/// Sin serie no se inventa una línea: se informa. Con todos los valores a cero
/// se pinta la línea base plana y se declara «sin usos en el periodo».
class GraficoUsoPeriodo extends StatelessWidget {
  const GraficoUsoPeriodo({
    super.key,
    required this.serie,
    this.titulo = 'Uso del periodo',
    this.detalle,
  });

  final List<PuntoSerieDiaria> serie;
  final String titulo;
  final String? detalle;

  @override
  Widget build(BuildContext context) {
    final totalUsos = serie.fold<int>(0, (suma, punto) => suma + punto.usos);
    final totalPlanificados = serie.fold<int>(
      0,
      (suma, punto) => suma + punto.planificados,
    );
    final sinDatos = serie.isEmpty;
    final sinActividad = !sinDatos && totalUsos == 0 && totalPlanificados == 0;
    final descripcion = sinDatos
        ? '$titulo. Aún no hay datos diarios para este periodo.'
        : sinActividad
        ? '$titulo. Sin usos en el periodo.'
        : '$titulo. $totalUsos usos y $totalPlanificados planificados en '
              '${serie.length} días.';

    return Semantics(
      container: true,
      label: descripcion,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            titulo,
            style: const TextStyle(
              fontFamily: StyleMateTypography.fontDisplay,
              fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: _texto,
              height: 1.3,
            ),
          ),
          if (detalle != null && detalle!.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              detalle!,
              style: const TextStyle(
                fontSize: 11,
                color: _apagado,
                height: 1.3,
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (sinDatos)
            const Padding(
              key: ValueKey<String>('stats-grafico-uso-sin-datos'),
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'Aún no hay datos diarios para este periodo.',
                style: TextStyle(fontSize: 12, color: _apagado, height: 1.4),
              ),
            )
          else ...[
            _LeyendaUso(usos: totalUsos, planificados: totalPlanificados),
            const SizedBox(height: 6),
            SizedBox(
              height: 150,
              child: LayoutBuilder(
                builder: (context, constraints) => CustomPaint(
                  size: Size(constraints.maxWidth, 150),
                  painter: _PintorUsoPeriodo(
                    serie: serie,
                    textScaler: MediaQuery.textScalerOf(context),
                  ),
                ),
              ),
            ),
            if (sinActividad) ...[
              const SizedBox(height: 4),
              const Text(
                'Sin usos en el periodo.',
                key: ValueKey<String>('stats-grafico-uso-ceros'),
                style: TextStyle(fontSize: 11, color: _apagado, height: 1.3),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _LeyendaUso extends StatelessWidget {
  const _LeyendaUso({required this.usos, required this.planificados});

  final int usos;
  final int planificados;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      children: [
        _MuestraSerie(color: _texto, texto: 'Usos · $usos'),
        _MuestraSerie(color: _oro, texto: 'Planificados · $planificados'),
      ],
    );
  }
}

class _MuestraSerie extends StatelessWidget {
  const _MuestraSerie({required this.color, required this.texto});

  final Color color;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 4,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            texto,
            style: const TextStyle(fontSize: 11, color: _texto, height: 1.3),
          ),
        ),
      ],
    );
  }
}

class _PintorUsoPeriodo extends CustomPainter {
  const _PintorUsoPeriodo({required this.serie, required this.textScaler});

  final List<PuntoSerieDiaria> serie;
  final TextScaler textScaler;

  static const double _superior = 8;
  static const double _inferior = 22;
  static const double _lateral = 2;

  @override
  void paint(Canvas canvas, Size size) {
    if (serie.isEmpty || size.width <= 0 || size.height <= 0) {
      return;
    }
    final anchoUtil = size.width - _lateral * 2;
    final altoUtil = size.height - _superior - _inferior;
    if (anchoUtil <= 0 || altoUtil <= 0) {
      return;
    }
    final baseY = _superior + altoUtil;
    final maximo = serie.fold<int>(
      1,
      (valor, punto) =>
          math.max(valor, math.max(punto.usos, punto.planificados)),
    );

    double xEn(int indice) => serie.length == 1
        ? _lateral + anchoUtil / 2
        : _lateral + anchoUtil * indice / (serie.length - 1);
    double yEn(int valor) => baseY - altoUtil * valor / maximo;

    final puntosUsos = <Offset>[
      for (var i = 0; i < serie.length; i++) Offset(xEn(i), yEn(serie[i].usos)),
    ];
    final puntosPlan = <Offset>[
      for (var i = 0; i < serie.length; i++)
        Offset(xEn(i), yEn(serie[i].planificados)),
    ];

    // Base y guía tenue: el cero siempre es visible aunque no haya actividad.
    canvas.drawLine(
      Offset(_lateral, baseY),
      Offset(size.width - _lateral, baseY),
      Paint()
        ..color = _linea
        ..strokeWidth = 1,
    );
    canvas.drawLine(
      Offset(_lateral, _superior + altoUtil / 2),
      Offset(size.width - _lateral, _superior + altoUtil / 2),
      Paint()
        ..color = _linea.withValues(alpha: 0.5)
        ..strokeWidth = 1,
    );

    final caminoPlan = _caminoSuave(puntosPlan);
    if (puntosPlan.isNotEmpty) {
      final area = Path.from(caminoPlan)
        ..lineTo(puntosPlan.last.dx, baseY)
        ..lineTo(puntosPlan.first.dx, baseY)
        ..close();
      canvas.drawPath(area, Paint()..color = _oro.withValues(alpha: 0.20));
      canvas.drawPath(
        caminoPlan,
        Paint()
          ..color = _oro
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeJoin = StrokeJoin.round,
      );
    }

    canvas.drawPath(
      _caminoSuave(puntosUsos),
      Paint()
        ..color = _texto
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );

    if (serie.length == 1) {
      canvas.drawCircle(puntosPlan.first, 3, Paint()..color = _oro);
      canvas.drawCircle(puntosUsos.first, 3, Paint()..color = _texto);
    }

    _pintarEtiquetas(canvas, size, anchoUtil, xEn);
  }

  void _pintarEtiquetas(
    Canvas canvas,
    Size size,
    double anchoUtil,
    double Function(int) xEn,
  ) {
    final etiquetas = etiquetasDelEje(serie.length);
    const estilo = TextStyle(
      fontSize: 9,
      fontWeight: FontWeight.w500,
      color: _apagado,
      fontFamily: StyleMateTheme.kFontFamily,
      fontFamilyFallback: StyleMateTheme.fontFamilyFallback,
    );
    var derechaPrevia = double.negativeInfinity;
    for (var tramo = 0; tramo < etiquetas.length; tramo++) {
      final diario = serie.length <= 7;
      final inicio = diario ? tramo : tramo * 7;
      final fin = diario ? tramo : math.min(tramo * 7 + 6, serie.length - 1);
      final centro = xEn((inicio + fin) ~/ 2);
      final pintor = TextPainter(
        text: TextSpan(text: etiquetas[tramo], style: estilo),
        maxLines: 1,
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();
      if (pintor.width > anchoUtil) {
        continue;
      }
      final izquierda = (centro - pintor.width / 2)
          .clamp(_lateral, size.width - _lateral - pintor.width)
          .toDouble();
      // Sin solapes: a 320 dp se omiten las etiquetas que no caben.
      if (izquierda < derechaPrevia + 6) {
        continue;
      }
      pintor.paint(canvas, Offset(izquierda, size.height - _inferior + 6));
      derechaPrevia = izquierda + pintor.width;
    }
  }

  /// Suavizado por puntos medios: la curva nunca sobrepasa los valores reales
  /// de dos puntos consecutivos, así una serie en cero queda en la base.
  Path _caminoSuave(List<Offset> puntos) {
    final camino = Path();
    if (puntos.isEmpty) {
      return camino;
    }
    camino.moveTo(puntos.first.dx, puntos.first.dy);
    if (puntos.length == 1) {
      return camino;
    }
    for (var i = 0; i < puntos.length - 1; i++) {
      final actual = puntos[i];
      final siguiente = puntos[i + 1];
      final medio = Offset(
        (actual.dx + siguiente.dx) / 2,
        (actual.dy + siguiente.dy) / 2,
      );
      camino.quadraticBezierTo(actual.dx, actual.dy, medio.dx, medio.dy);
    }
    camino.lineTo(puntos.last.dx, puntos.last.dy);
    return camino;
  }

  @override
  bool shouldRepaint(covariant _PintorUsoPeriodo oldDelegate) {
    if (oldDelegate.textScaler != textScaler) {
      return true;
    }
    if (oldDelegate.serie.length != serie.length) {
      return true;
    }
    for (var i = 0; i < serie.length; i++) {
      final anterior = oldDelegate.serie[i];
      final actual = serie[i];
      if (anterior.fecha != actual.fecha ||
          anterior.usos != actual.usos ||
          anterior.planificados != actual.planificados) {
        return true;
      }
    }
    return false;
  }
}
