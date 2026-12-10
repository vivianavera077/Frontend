import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:stylemate/features/wardrobe/widgets/garment_color_view.dart';

import 'garment_labeler_stub.dart'
    if (dart.library.io) 'garment_labeler_io.dart'
    as labeler;

/// Detección heurística de la foto de una prenda (TASK-168).
///
/// Es una ayuda: cualquier valor puede fijarse a mano con el lápiz y la
/// detección nunca bloquea el guardado.
class GarmentAnalysis {
  const GarmentAnalysis({this.categoria, this.color});

  /// ID del catálogo [GarmentFormState.categorias] o `null`.
  final String? categoria;

  /// Nombre legible del color dominante (sin HEX) o `null`.
  final String? color;

  bool get vacio => categoria == null && color == null;
}

/// Puerto inyectable: en pruebas se usa un fake sin ML Kit ni red.
abstract class GarmentAnalysisPort {
  Future<GarmentAnalysis> analyze({
    required String imagePath,
    required Uint8List bytes,
  });
}

/// Análisis on-device: etiquetas de ML Kit mapeadas al español y color
/// dominante con `palette_generator` nombrado con el diccionario existente.
class GarmentAnalyzer implements GarmentAnalysisPort {
  const GarmentAnalyzer();

  @override
  Future<GarmentAnalysis> analyze({
    required String imagePath,
    required Uint8List bytes,
  }) async {
    final categoria = await labeler.etiquetarCategoria(imagePath);
    final color = await colorDominante(bytes);
    return GarmentAnalysis(categoria: categoria, color: color);
  }
}

/// Color dominante de la foto como nombre legible. Nunca devuelve HEX.
Future<String?> colorDominante(Uint8List bytes) async {
  if (bytes.isEmpty) {
    return null;
  }
  try {
    final palette = await PaletteGenerator.fromImageProvider(
      MemoryImage(bytes),
      maximumColorCount: 8,
    );
    final color =
        palette.dominantColor?.color ??
        (palette.colors.isEmpty ? null : palette.colors.first);
    return color == null ? null : nombreColorAproximado(color);
  } catch (_) {
    return null;
  }
}

/// Etiquetas de ML Kit (inglés) → ID del catálogo de categorías StyleMate.
///
/// Función pura y sin ML Kit: se prueba sin dispositivo.
///
/// Las claves están normalizadas: minúsculas, sin puntuación y con un espacio
/// entre palabras (`'t shirt'`, `'flip flop'`). [categoriaDesdeEtiquetas]
/// resuelve además plurales y variantes morfológicas, pero las formas
/// frecuentes se listan también para que el diccionario sea legible.
///
/// No se incluyen etiquetas genéricas como `clothing`, `fashion`, `pattern`,
/// `sleeve`, `collar`, `button`, `fabric`, `activewear` o `sportswear`:
/// describen una parte, un estampado o un uso, no una prenda, y no deben forzar
/// una categoría. `denim` tampoco se mapea porque es una tela (podría ser
/// pantalón, falda o chaqueta); las etiquetas concretas deciden.
const Map<String, String> categoriasPorEtiqueta = <String, String>{
  // Prendas superiores.
  'top': 'blusas-tops',
  'shirt': 'blusas-tops',
  't shirt': 'blusas-tops',
  'tshirt': 'blusas-tops',
  'blouse': 'blusas-tops',
  'tee': 'blusas-tops',
  'tank': 'blusas-tops',
  'tank top': 'blusas-tops',
  'crop top': 'blusas-tops',
  'camisole': 'blusas-tops',
  'cardigan': 'blusas-tops',
  'sweater': 'blusas-tops',
  'sweatshirt': 'blusas-tops',
  'hoodie': 'blusas-tops',
  'jersey': 'blusas-tops',
  'pullover': 'blusas-tops',
  'jumper': 'blusas-tops',
  'vest': 'blusas-tops',
  'undershirt': 'blusas-tops',
  'tunic': 'blusas-tops',
  'bodysuit': 'blusas-tops',
  'turtleneck': 'blusas-tops',
  'henley': 'blusas-tops',
  'polo': 'blusas-tops',
  'polo shirt': 'blusas-tops',
  'button down': 'blusas-tops',
  'dress shirt': 'blusas-tops',

  // Pantalones.
  'trousers': 'pantalones',
  'pants': 'pantalones',
  'jeans': 'pantalones',
  'leggings': 'pantalones',
  'joggers': 'pantalones',
  'sweatpants': 'pantalones',
  'chinos': 'pantalones',
  'tights': 'pantalones',
  'cargo pants': 'pantalones',
  'yoga pants': 'pantalones',
  'palazzo pants': 'pantalones',
  'culottes': 'pantalones',
  'dress pants': 'pantalones',

  // Faldas.
  'skirt': 'faldas',
  'mini skirt': 'faldas',
  'maxi skirt': 'faldas',
  'pleated skirt': 'faldas',
  'pencil skirt': 'faldas',

  // Shorts.
  'shorts': 'shorts',
  'bermuda': 'shorts',
  'bermudas': 'shorts',
  'trunks': 'shorts',
  'swim trunks': 'shorts',
  'board shorts': 'shorts',
  'hot pants': 'shorts',
  'jean shorts': 'shorts',
  'denim shorts': 'shorts',

  // Vestidos y prendas de una pieza.
  'dress': 'vestidos',
  'gown': 'vestidos',
  'robe': 'vestidos',
  'swimsuit': 'vestidos',
  'bathing suit': 'vestidos',
  'swimming suit': 'vestidos',
  'jumpsuit': 'vestidos',
  'romper': 'vestidos',
  'sundress': 'vestidos',
  'maxi dress': 'vestidos',
  'wedding dress': 'vestidos',
  'cocktail dress': 'vestidos',
  'evening gown': 'vestidos',

  // Chaquetas y abrigos.
  'jacket': 'chaquetas',
  'coat': 'chaquetas',
  'blazer': 'chaquetas',
  'suit': 'chaquetas',
  'outerwear': 'chaquetas',
  'parka': 'chaquetas',
  'windbreaker': 'chaquetas',
  'trench coat': 'chaquetas',
  'puffer': 'chaquetas',
  'peacoat': 'chaquetas',
  'overcoat': 'chaquetas',
  'raincoat': 'chaquetas',
  'sport coat': 'chaquetas',
  'tuxedo': 'chaquetas',

  // Calzado.
  'shoe': 'calzado',
  'shoes': 'calzado',
  'sneaker': 'calzado',
  'sneakers': 'calzado',
  'boot': 'calzado',
  'boots': 'calzado',
  'sandal': 'calzado',
  'sandals': 'calzado',
  'heel': 'calzado',
  'heels': 'calzado',
  'high heel': 'calzado',
  'high heels': 'calzado',
  'slipper': 'calzado',
  'slippers': 'calzado',
  'flip flop': 'calzado',
  'flip flops': 'calzado',
  'loafer': 'calzado',
  'loafers': 'calzado',
  'oxford': 'calzado',
  'oxfords': 'calzado',
  'pump': 'calzado',
  'pumps': 'calzado',
  'wedge': 'calzado',
  'wedges': 'calzado',
  'stiletto': 'calzado',
  'stilettos': 'calzado',
  'footwear': 'calzado',
  'clog': 'calzado',
  'clogs': 'calzado',
  'moccasin': 'calzado',
  'moccasins': 'calzado',
  'mule': 'calzado',
  'mules': 'calzado',
  'ballet flat': 'calzado',
  'tennis shoe': 'calzado',
  'tennis shoes': 'calzado',
  'running shoe': 'calzado',
  'running shoes': 'calzado',
  'dress shoes': 'calzado',

  // Carteras y bolsos.
  'handbag': 'carteras',
  'purse': 'carteras',
  'bag': 'carteras',
  'backpack': 'carteras',
  'tote': 'carteras',
  'tote bag': 'carteras',
  'clutch': 'carteras',
  'satchel': 'carteras',
  'luggage': 'carteras',
  'duffel bag': 'carteras',
  'duffle bag': 'carteras',
  'shoulder bag': 'carteras',
  'crossbody': 'carteras',
  'wallet': 'carteras',

  // Accesorios.
  'jewelry': 'accesorios',
  'jewellery': 'accesorios',
  'watch': 'accesorios',
  'glasses': 'accesorios',
  'sunglasses': 'accesorios',
  'eyewear': 'accesorios',
  'hat': 'accesorios',
  'cap': 'accesorios',
  'headwear': 'accesorios',
  'beanie': 'accesorios',
  'scarf': 'accesorios',
  'scarves': 'accesorios',
  'belt': 'accesorios',
  'glove': 'accesorios',
  'gloves': 'accesorios',
  'necklace': 'accesorios',
  'earring': 'accesorios',
  'earrings': 'accesorios',
  'bracelet': 'accesorios',
  'ring': 'accesorios',
  'tie': 'accesorios',
  'bow tie': 'accesorios',
  'sock': 'accesorios',
  'socks': 'accesorios',
  'brooch': 'accesorios',
  'headband': 'accesorios',
  'bandana': 'accesorios',
  'visor': 'accesorios',
  'pendant': 'accesorios',
  'anklet': 'accesorios',
  'cufflinks': 'accesorios',
  'suspenders': 'accesorios',
};

/// Prioridad de cada categoría cuando una foto produce varias candidatas.
///
/// Mayor valor = categoría más específica. Regla acordada: vestido/calzado >
/// falda/short/pantalón > chaqueta > cartera > accesorio > top. Las etiquetas
/// genéricas no están en [categoriasPorEtiqueta] y, por tanto, nunca son
/// candidatas. En caso de empate gana la primera etiqueta de ML Kit, que llega
/// ordenada por confianza.
const Map<String, int> _prioridadCategoria = <String, int>{
  'vestidos': 90,
  'calzado': 90,
  'faldas': 80,
  'shorts': 80,
  'pantalones': 80,
  'chaquetas': 70,
  'carteras': 60,
  'accesorios': 50,
  'blusas-tops': 40,
};

/// Categoría StyleMate más específica reconocida entre [etiquetas].
///
/// Acepta las etiquetas en cualquier orden y devuelve `null` cuando ninguna
/// aporta evidencia de una prenda. Cada etiqueta se resuelve primero completa
/// (frases como `'tank top'`) y luego por palabras, admitiendo plurales.
String? categoriaDesdeEtiquetas(Iterable<String> etiquetas) {
  String? mejor;
  var mejorPrioridad = -1;
  for (final etiqueta in etiquetas) {
    final candidata = _categoriaDeEtiqueta(etiqueta);
    if (candidata == null) {
      continue;
    }
    final prioridad = _prioridadCategoria[candidata] ?? 0;
    if (prioridad > mejorPrioridad) {
      mejor = candidata;
      mejorPrioridad = prioridad;
    }
  }
  return mejor;
}

String? _categoriaDeEtiqueta(String etiqueta) {
  final normalizada = _normalizarEtiqueta(etiqueta);
  if (normalizada.isEmpty) {
    return null;
  }
  final directa = categoriasPorEtiqueta[normalizada];
  if (directa != null) {
    return directa;
  }
  String? encontrada;
  var prioridadEncontrada = -1;
  for (final palabra in normalizada.split(' ')) {
    for (final variante in _variantes(palabra)) {
      final categoria = categoriasPorEtiqueta[variante];
      if (categoria == null) {
        continue;
      }
      final prioridad = _prioridadCategoria[categoria] ?? 0;
      if (prioridad > prioridadEncontrada) {
        encontrada = categoria;
        prioridadEncontrada = prioridad;
      }
      break;
    }
  }
  return encontrada;
}

String _normalizarEtiqueta(String etiqueta) =>
    etiqueta.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

/// Formas de una palabra: la original y sus singulares habituales.
Iterable<String> _variantes(String palabra) sync* {
  yield palabra;
  if (palabra.length > 3 && palabra.endsWith('ies')) {
    yield '${palabra.substring(0, palabra.length - 3)}y';
  }
  if (palabra.length > 2 && palabra.endsWith('es')) {
    yield palabra.substring(0, palabra.length - 2);
  }
  if (palabra.length > 1 && palabra.endsWith('s')) {
    yield palabra.substring(0, palabra.length - 1);
  }
}
