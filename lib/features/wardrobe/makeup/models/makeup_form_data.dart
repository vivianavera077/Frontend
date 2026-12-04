import 'package:flutter/foundation.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_product.dart';

/// Nombres conocidos y sus muestras. La coincidencia es exacta después de
/// normalizar espacios, caja y acentos; no se usa aproximación que invente.
const Map<String, String> coloresMaquillajeConocidos = <String, String>{
  'blanco': '#FFFFFF',
  'negro': '#000000',
  'rosa': '#FFC0CB',
  'rojo': '#FF0000',
  'naranja': '#FFA500',
  'morado': '#800080',
  'beige': '#F5F5DC',
};

/// Devuelve el hex interno sólo cuando el nombre está en el catálogo cerrado.
String? hexMaquillajeConocido(String? nombre) {
  final clave = normalizarNombreColorMaquillaje(nombre);
  return coloresMaquillajeConocidos[clave];
}

String normalizarNombreColorMaquillaje(String? nombre) {
  final base = (nombre ?? '').trim().toLowerCase().replaceAll(
    RegExp(r'\s+'),
    ' ',
  );
  const acentos = <String, String>{
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n',
  };
  final salida = StringBuffer();
  for (final caracter in base.split('')) {
    salida.write(acentos[caracter] ?? caracter);
  }
  return salida.toString();
}

/// Un `color_hex` explícito válido tiene prioridad; si no, se genera por nombre.
/// Nunca se convierte un nombre desconocido en negro ni blanco.
String? hexEfectivoMaquillaje({
  required String? nombre,
  required String? colorHex,
}) {
  final explicito = colorHex?.trim().toUpperCase() ?? '';
  if (explicito.isNotEmpty) {
    return RegExp(r'^#[0-9A-F]{6}$').hasMatch(explicito) ? explicito : null;
  }
  return hexMaquillajeConocido(nombre);
}

/// Datos escritos por la usuaria en el alta/edición de un producto propio.
///
/// Es un objeto de entrada puro. El hexadecimal es interno y no es obligatorio:
/// un nombre conocido genera la muestra y un color desconocido puede quedar sin
/// resolver. No se infiere color, categoría ni producto desde una fotografía.
@immutable
class MakeupFormData {
  const MakeupFormData({
    required this.nombre,
    required this.categoria,
    this.color,
    this.colorHex,
    this.acabado,
    this.disponibilidad = MakeupProduct.disponible,
    this.tonos = const <String>[],
  });

  final String nombre;
  final String categoria;
  final String? color;
  final String? colorHex;
  final String? acabado;
  final String disponibilidad;
  final List<String> tonos;

  /// Devuelve `null` cuando el formulario es válido. No exige `color_hex`, pero
  /// un hex histórico/editado no vacío debe ser `#RRGGBB`, nunca incoherente.
  String? validar() {
    final nombreLimpio = nombre.trim();
    if (nombreLimpio.isEmpty) {
      return 'Escribe el nombre del producto.';
    }
    if (nombreLimpio.length > MakeupProduct.limiteNombre) {
      return 'El nombre es demasiado largo.';
    }
    if (!MakeupProduct.categorias.contains(categoria.trim().toLowerCase())) {
      return 'Elige una categoría de la lista.';
    }
    final hex = colorHex?.trim() ?? '';
    if (hex.isNotEmpty && !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(hex)) {
      return 'Indica el color con formato #RRGGBB (por ejemplo #B23A48).';
    }
    if (tonos.any((tono) => tono.trim().isEmpty)) {
      return 'Quita los tonos vacíos antes de guardar.';
    }
    if (tonos.length > MakeupProduct.maxTonos) {
      return 'Como máximo puedes guardar ${MakeupProduct.maxTonos} tonos.';
    }
    if (!MakeupProduct.disponibilidades.contains(
      MakeupProduct.canonicalDisponibilidad(disponibilidad),
    )) {
      return 'Selecciona si el producto está disponible o no.';
    }
    return null;
  }

  Map<String, Object?> aCampos() => <String, Object?>{
    'nombre': nombre.trim(),
    'categoria': categoria.trim().toLowerCase(),
    'color': color?.trim().isEmpty ?? true ? null : color!.trim(),
    // Un hex inválido no se emite silenciosamente; `validar` lo rechaza.
    'color_hex': hexEfectivoMaquillaje(nombre: color, colorHex: colorHex),
    'acabado': acabado?.trim().isEmpty ?? true ? null : acabado!.trim(),
    'disponibilidad': MakeupProduct.canonicalDisponibilidad(disponibilidad),
    'tonos': List<String>.unmodifiable(
      tonos.map((tono) => tono.trim()).where((tono) => tono.isNotEmpty),
    ),
    'activa': true,
  };
}
