import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:stylemate/features/wardrobe/data/garment_analysis.dart';

/// Etiqueta la foto con ML Kit y la traduce a una categoría de StyleMate.
///
/// Cualquier fallo (modelo no descargado, sin sujeto, plugin ausente) devuelve
/// `null`: el lápiz permite fijar la categoría a mano.
Future<String?> etiquetarCategoria(String imagePath) async {
  if (imagePath.trim().isEmpty) {
    return null;
  }
  ImageLabeler? etiquetador;
  try {
    etiquetador = ImageLabeler(
      options: ImageLabelerOptions(confidenceThreshold: 0.3),
    );
    final etiquetas = await etiquetador.processImage(
      InputImage.fromFilePath(imagePath),
    );
    return categoriaDesdeEtiquetas(etiquetas.map((etiqueta) => etiqueta.label));
  } catch (_) {
    return null;
  } finally {
    await etiquetador?.close();
  }
}
