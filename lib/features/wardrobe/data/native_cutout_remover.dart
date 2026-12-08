import 'dart:typed_data';

import 'package:native_cutout/native_cutout.dart';

/// Puerto inyectable del recorte de fondo: recibe la ruta local de la foto y
/// devuelve los bytes PNG recortados, o `null` para conservar el original.
abstract class BackgroundRemover {
  Future<Uint8List?> remove(String imagePath);
}

/// Extensión final del archivo: un recorte siempre sale como PNG.
String extensionTrasRecorte(String original, Uint8List? recortada) =>
    recortada == null ? original : 'png';

/// Eliminación de fondo on-device con `native_cutout` (ML Kit Subject
/// Segmentation en Android y Vision en iOS): gratuita, sin internet tras la
/// primera descarga del modelo y sin subir la foto a ningún servidor.
///
/// Nunca lanza: si el modelo aún se está descargando, si no hay sujeto
/// detectable o si el dispositivo no lo soporta, devuelve `null` y el flujo
/// conserva la foto original.
class NativeCutoutRemover implements BackgroundRemover {
  const NativeCutoutRemover();

  @override
  Future<Uint8List?> remove(String imagePath) async {
    if (imagePath.trim().isEmpty) {
      return null;
    }
    try {
      // En Android el modelo de ML Kit puede no estar instalado la primera
      // vez. Se comprueba y, si falta, se descarga antes de recortar; la
      // pantalla mantiene «Quitando fondo…» mientras dura la espera.
      final disponible = await NativeCutout.isModelAvailable();
      if (!disponible) {
        final descargado = await NativeCutout.downloadModel();
        if (!descargado) {
          return null;
        }
      }
      final resultado = await NativeCutout.removeBackground(
        imagePath,
        options: const CutoutOptions(cropToSubject: true, writeToCache: false),
      );
      if (resultado is CutoutBytesSuccess) {
        return resultado.pngBytes;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
