import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute, immutable;
import 'package:image/image.dart' as img;

/// Resultado de una eliminación de fondo **real** sobre una foto propia.
///
/// Los píxeles del fondo se vuelven transparentes (PNG con canal alfa); nunca
/// se pinta un fondo blanco falso ni se envía la imagen a un servicio de pago.
@immutable
class BackgroundRemovalResult {
  const BackgroundRemovalResult({
    required this.bytes,
    required this.removedFraction,
  });

  /// Bytes PNG ya recortados/redimensionados, con alfa real.
  final Uint8List bytes;

  /// Fracción de píxeles declarados fondo; sirve para decidir el fallback.
  final double removedFraction;

  /// Fuera de este rango la segmentación no es fiable: se mantiene el recorte.
  bool get esConfiable => removedFraction >= 0.08 && removedFraction <= 0.85;
}

/// Puerto inyectable: la interfaz no depende de la implementación ni de red.
abstract class BackgroundRemovalPort {
  Future<BackgroundRemovalResult?> remove(Uint8List bytes);
}

/// Implementación local y gratuita basada en el paquete `image`
/// (BSD-3-Clause, ya declarado en `pubspec.yaml`; sin modelos que descargar).
///
/// TASK-044 verificó que `google_ml_kit 1.0.3` ya no expone `ImageSegmenter`
/// (solo `SelfieSegmenter`, pensado para personas y con muchas dependencias).
/// Por eso se usa segmentación determinista por contigüidad desde los bordes:
/// funciona especialmente bien sobre fondos lisos y deja transparencia real.
/// El procesamiento se hace en 512–1024 px y, por defecto, en un Isolate para
/// no bloquear el hilo de la interfaz en equipos como Infinix.
class LocalBackgroundRemoval implements BackgroundRemovalPort {
  const LocalBackgroundRemoval({this.useIsolate = true});

  final bool useIsolate;

  static const int ladoMenor = 512;
  static const int ladoMayor = 1024;
  static const int ladoProcesamiento = 768;

  @override
  Future<BackgroundRemovalResult?> remove(Uint8List bytes) async {
    if (bytes.isEmpty) {
      return null;
    }
    try {
      return useIsolate ? await compute(_segmentar, bytes) : _segmentar(bytes);
    } catch (_) {
      return null;
    }
  }
}

/// Función de nivel superior: `compute` solo serializa tipos primitivos.
BackgroundRemovalResult? _segmentar(Uint8List bytes) {
  img.Image? original;
  try {
    original = img.decodeImage(bytes);
  } catch (_) {
    return null;
  }
  if (original == null || original.width < 2 || original.height < 2) {
    return null;
  }

  final orientada = img.bakeOrientation(original);
  final lado = math.max(orientada.width, orientada.height);
  // Redimensionado acotado: nunca se procesa la foto completa en el UI.
  final objetivo = lado < LocalBackgroundRemoval.ladoMenor
      ? LocalBackgroundRemoval.ladoMenor
      : (lado > LocalBackgroundRemoval.ladoMayor
            ? LocalBackgroundRemoval.ladoMayor
            : lado);
  final escala = objetivo / lado;
  final ancho = math.max(2, (orientada.width * escala).round());
  final alto = math.max(2, (orientada.height * escala).round());
  final pequena = img.copyResize(
    orientada,
    width: ancho,
    height: alto,
    interpolation: img.Interpolation.linear,
  );

  final total = ancho * alto;
  final visitado = Uint8List(total);
  final cola = Int32List(total);
  var cabeza = 0;
  var colaFin = 0;

  // Semilla: media de las cuatro esquinas. Fondos lisos o de poco contraste
  // convergen al mismo color; si no, el resultado se descarta por fiabilidad.
  final esquinas = <int>[0, ancho - 1, (alto - 1) * ancho, total - 1];
  var sr = 0;
  var sg = 0;
  var sb = 0;
  for (final indice in esquinas) {
    final pixel = pequena.getPixel(indice % ancho, indice ~/ ancho);
    sr += pixel.r.round();
    sg += pixel.g.round();
    sb += pixel.b.round();
  }
  const n = 4;
  final semillaR = sr ~/ n;
  final semillaG = sg ~/ n;
  final semillaB = sb ~/ n;

  void visitar(int x, int y) {
    final indice = y * ancho + x;
    if (visitado[indice] != 0) {
      return;
    }
    final pixel = pequena.getPixel(x, y);
    final dr = pixel.r.round() - semillaR;
    const tolerancia = 56;
    if (dr.abs() > tolerancia ||
        (pixel.g.round() - semillaG).abs() > tolerancia ||
        (pixel.b.round() - semillaB).abs() > tolerancia ||
        dr * dr +
                (pixel.g.round() - semillaG) * (pixel.g.round() - semillaG) +
                (pixel.b.round() - semillaB) * (pixel.b.round() - semillaB) >
            110 * 110) {
      return;
    }
    visitado[indice] = 1;
    cola[colaFin++] = indice;
  }

  for (var x = 0; x < ancho; x++) {
    visitar(x, 0);
    visitar(x, alto - 1);
  }
  for (var y = 1; y < alto - 1; y++) {
    visitar(0, y);
    visitar(ancho - 1, y);
  }

  while (cabeza < colaFin) {
    final indice = cola[cabeza++];
    final x = indice % ancho;
    final y = indice ~/ ancho;
    if (x > 0) {
      visitar(x - 1, y);
    }
    if (x + 1 < ancho) {
      visitar(x + 1, y);
    }
    if (y > 0) {
      visitar(x, y - 1);
    }
    if (y + 1 < alto) {
      visitar(x, y + 1);
    }
  }

  var eliminados = 0;
  for (var i = 0; i < total; i++) {
    if (visitado[i] == 1) {
      eliminados++;
    }
  }
  final fraccion = eliminados / total;
  if (fraccion < 0.08 || fraccion > 0.85) {
    // Fondo no separable con el criterio local: se conserva el recorte.
    return null;
  }

  final transparente = img.Image(width: ancho, height: alto, numChannels: 4);
  for (var y = 0; y < alto; y++) {
    for (var x = 0; x < ancho; x++) {
      final pixel = pequena.getPixel(x, y);
      final alpha = visitado[y * ancho + x] == 1 ? 0 : 255;
      transparente.setPixelRgba(
        x,
        y,
        pixel.r.round(),
        pixel.g.round(),
        pixel.b.round(),
        alpha,
      );
    }
  }
  return BackgroundRemovalResult(
    bytes: Uint8List.fromList(img.encodePng(transparente)),
    removedFraction: fraccion,
  );
}
