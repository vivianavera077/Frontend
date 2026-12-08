import 'package:material_ui/material_ui.dart';

/// Catálogo cerrado de preferencias (RF-107/108/109, TASK-005).
///
/// Los IDs son los acordados en `docs/contratos/TASK-005-FASE3-CONTRATO-PREFERENCIAS.md`
/// y validados por CHECK en `public.profiles`. Las etiquetas son legibles y
/// acompañan siempre al color: la tonalidad nunca es el único indicador.
/// No se inventan valores: si un ID no está aquí, el cliente no lo envía.
class ProfilePreferenceCatalog {
  ProfilePreferenceCatalog._();

  // Estilos (selección múltiple).
  static const List<String> estiloIds = <String>[
    'casual',
    'formal',
    'deportivo',
  ];
  static const Map<String, String> estiloLabels = <String, String>{
    'casual': 'Casual',
    'formal': 'Formal',
    'deportivo': 'Deportivo',
  };

  // Colores (selección múltiple, siempre con nombre visible).
  static const List<String> colorIds = <String>[
    'negro',
    'blanco',
    'gris',
    'azul',
    'rojo',
    'verde',
    'amarillo',
    'rosa',
    'morado',
    'beige',
    'cafe',
    'dorado',
    'plateado',
    'vino',
  ];
  static const Map<String, String> colorLabels = <String, String>{
    'negro': 'Negro',
    'blanco': 'Blanco',
    'gris': 'Gris',
    'azul': 'Azul',
    'rojo': 'Rojo',
    'verde': 'Verde',
    'amarillo': 'Amarillo',
    'rosa': 'Rosa',
    'morado': 'Morado',
    'beige': 'Beige',
    'cafe': 'Café',
    'dorado': 'Dorado',
    'plateado': 'Plateado',
    'vino': 'Vino',
  };

  /// Muestras visuales. Los colores claros llevan borde en la interfaz para
  /// que no dependan del contraste contra el fondo blanco.
  static const Map<String, Color> colorSwatches = <String, Color>{
    'negro': Color(0xFF212121),
    'blanco': Color(0xFFFFFFFF),
    'gris': Color(0xFF9E9E9E),
    'azul': Color(0xFF1976D2),
    'rojo': Color(0xFFC62828),
    'verde': Color(0xFF2E7D32),
    'amarillo': Color(0xFFF9A825),
    'rosa': Color(0xFFEC407A),
    'morado': Color(0xFF8B5CF6),
    'beige': Color(0xFFD7C4A3),
    'cafe': Color(0xFF6D4C41),
    'dorado': Color(0xFFD4AF37),
    'plateado': Color(0xFFC0C0C0),
    'vino': Color(0xFF722F37),
  };

  // Tono de piel (una opción, opcional; selección manual, sin cámara).
  static const List<String> tonoIds = <String>[
    'claro',
    'medio-claro',
    'medio',
    'medio-oscuro',
    'oscuro',
    'prefiero-no-indicarlo',
  ];
  static const Map<String, String> tonoLabels = <String, String>{
    'claro': 'Claro',
    'medio-claro': 'Medio-claro',
    'medio': 'Medio',
    'medio-oscuro': 'Medio-oscuro',
    'oscuro': 'Oscuro',
    'prefiero-no-indicarlo': 'Prefiero no indicarlo',
  };

  /// Filtra IDs desconocidos y duplicados conservando el orden del catálogo.
  /// Evita enviar al servidor un valor que el CHECK de la BD rechazaría.
  static List<String> normalize(
    Iterable<String> values,
    List<String> allowedIds,
  ) {
    final allowed = allowedIds.toSet();
    final seen = values.where(allowed.contains).toSet();
    return allowedIds.where(seen.contains).toList(growable: false);
  }

  static List<String> normalizeEstilos(Iterable<String> values) =>
      normalize(values, estiloIds);

  static List<String> normalizeColores(Iterable<String> values) =>
      normalize(values, colorIds);

  /// Etiqueta legible de un ID, o el propio ID si no está en el catálogo.
  static String label(String id, Map<String, String> labels) =>
      labels[id] ?? id;

  /// Texto resumido para la pantalla de perfil (vacío cuando no hay selección).
  static String summary(Iterable<String> ids, Map<String, String> labels) {
    final values = ids.map((id) => label(id, labels)).toList();
    return values.isEmpty ? 'Ninguno' : values.join(', ');
  }
}
