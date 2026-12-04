import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Longitud máxima permitida para un nombre de color escrito a mano.
const int maxCustomColorLength = 40;

/// Los diacríticos del español se pliegan a su letra base antes de slugificar.
const Map<String, String> _diacriticos = <String, String>{
  'á': 'a',
  'é': 'e',
  'í': 'i',
  'ó': 'o',
  'ú': 'u',
  'ñ': 'n',
  'à': 'a',
  'è': 'e',
  'ì': 'i',
  'ò': 'o',
  'ù': 'u',
  'ä': 'a',
  'ë': 'e',
  'ï': 'i',
  'ö': 'o',
  'ü': 'u',
  'â': 'a',
  'ê': 'e',
  'î': 'i',
  'ô': 'o',
  'û': 'u',
  'ã': 'a',
  'õ': 'o',
  'ç': 'c',
  'ý': 'y',
};

String _sinDiacriticos(String value) {
  final buffer = StringBuffer();
  for (final rune in value.runes) {
    final char = String.fromCharCode(rune);
    buffer.write(_diacriticos[char] ?? char);
  }
  return buffer.toString();
}

/// Convierte un nombre de color en un slug estable y determinista.
///
/// Minúsculas, sin tildes, secuencias no alfanuméricas → `-`, guiones
/// colapsados y recortados. La misma entrada produce siempre el mismo slug:
/// `Rosa pastel` → `rosa-pastel`, `Azul marino` → `azul-marino`.
String slugColor(String value) {
  final base = _sinDiacriticos(value.trim().toLowerCase());
  final dashed = base.replaceAll(RegExp(r'[^a-z0-9]+'), '-');
  return dashed
      .replaceAll(RegExp(r'-+'), '-')
      .replaceAll(RegExp(r'^-+'), '')
      .replaceAll(RegExp(r'-+$'), '');
}

/// Valida el color personalizado. Devuelve `null` cuando es aceptable.
///
/// No muta nada: recorta, exige longitud prudente y al menos dos letras para
/// rechazar entradas vacías, excesivas o compuestas solo por dígitos/símbolos.
String? validarColorPersonalizado(String value) {
  final text = value.trim();
  if (text.isEmpty) {
    return WardrobeMessages.customColorEmpty;
  }
  if (text.length > maxCustomColorLength) {
    return WardrobeMessages.customColorTooLong;
  }
  final letters = _sinDiacriticos(text.toLowerCase())
      .replaceAll(RegExp(r'[^a-z]'), '');
  if (letters.isEmpty) {
    return WardrobeMessages.customColorInvalid;
  }
  if (letters.length < 2) {
    return WardrobeMessages.customColorTooShort;
  }
  return null;
}
