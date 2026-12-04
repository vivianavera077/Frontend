import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:stylemate/features/wardrobe/data/background_removal.dart';

Uint8List _escena({required bool conFondo}) {
  final image = img.Image(width: 64, height: 64, numChannels: 3);
  final fondo = conFondo ? 255 : 60;
  for (var y = 0; y < 64; y++) {
    for (var x = 0; x < 64; x++) {
      final centro = x >= 16 && x < 48 && y >= 16 && y < 48;
      if (centro) {
        image.setPixelRgb(x, y, 60, 40, 200);
      } else {
        image.setPixelRgb(x, y, fondo, fondo, fondo);
      }
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

class _PuertoFallido implements BackgroundRemovalPort {
  @override
  Future<BackgroundRemovalResult?> remove(Uint8List bytes) async => null;
}

void main() {
  group('TASK-044 — eliminación real y opcional de fondo', () {
    test(
      'la implementación local deja transparencia real, no fondo blanco',
      () async {
        const removal = LocalBackgroundRemoval(useIsolate: false);
        final resultado = await removal.remove(_escena(conFondo: true));

        expect(resultado, isNotNull);
        expect(resultado!.esConfiable, isTrue);
        final decodificado = img.decodeImage(resultado.bytes);
        expect(decodificado, isNotNull);
        expect(decodificado!.width, inInclusiveRange(2, 1024));
        expect(decodificado.height, inInclusiveRange(2, 1024));
        // Esquina = fondo → alfa 0; centro = prenda → alfa 255.
        expect(decodificado.getPixel(0, 0).a, 0);
        expect(
          decodificado
              .getPixel(decodificado.width ~/ 2, decodificado.height ~/ 2)
              .a,
          255,
        );
      },
    );

    test('sin fondo separable se conserva el recorte (fallback)', () async {
      const removal = LocalBackgroundRemoval(useIsolate: false);
      // Imagen totalmente uniforme: toda la foto se declararía fondo y el
      // criterio de fiabilidad descarta el resultado.
      final image = img.Image(width: 64, height: 64, numChannels: 3);
      for (var y = 0; y < 64; y++) {
        for (var x = 0; x < 64; x++) {
          image.setPixelRgb(x, y, 60, 60, 60);
        }
      }
      final resultado = await removal.remove(
        Uint8List.fromList(img.encodePng(image)),
      );
      expect(resultado, isNull);
    });

    test('el puerto es inyectable y puede fallar sin lanzar', () async {
      final resultado = await _PuertoFallido().remove(Uint8List(3));
      expect(resultado, isNull);
    });
  });
}
