import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Argumentos de la ruta P19. Viaja en memoria: no se persiste ni se envía a
/// ningún servicio. La semilla es opcional; si no se da, se deriva de la
/// selección para que «Reproducir» pueda repetir el resultado exacto.
class OutfitResultadosArgumentos {
  const OutfitResultadosArgumentos({
    required this.contexto,
    this.semilla,
    this.ancla,
  });

  final OutfitContext contexto;
  final int? semilla;

  /// RF-317/318: prenda principal elegida en P15, usada para resolver su foto
  /// y permitir volver a la ficha si dejó de estar disponible.
  final Garment? ancla;
}
