/// RF-217 — catálogo cerrado de estados de disponibilidad de una prenda.
///
/// Los IDs son estables y coinciden con el `CHECK` migrado en
/// `public.garments`: `disponible|lavanderia|prestada|guardada_temporada`.
/// Las etiquetas son legibles en español y se muestran en P11/P15. Una prenda
/// no disponible sigue en el inventario; solo queda fuera del cálculo de
/// esenciales (RF-216) y de recomendaciones futuras.
abstract final class Disponibilidad {
  static const String disponible = 'disponible';
  static const String lavanderia = 'lavanderia';
  static const String prestada = 'prestada';
  static const String guardadaTemporada = 'guardada_temporada';

  static const List<String> valores = <String>[
    disponible,
    lavanderia,
    prestada,
    guardadaTemporada,
  ];

  static const Map<String, String> etiquetas = <String, String>{
    disponible: 'Disponible',
    lavanderia: 'En lavandería',
    prestada: 'Prestada',
    guardadaTemporada: 'Guardada por temporada',
  };

  /// Formas toleradas al normalizar entradas del servicio o filas antiguas.
  /// El valor guardado siempre es uno de [valores].
  static const Map<String, String> _alias = <String, String>{
    'disponible': disponible,
    'lavanderia': lavanderia,
    'lavandería': lavanderia,
    'en lavanderia': lavanderia,
    'en lavandería': lavanderia,
    'prestada': prestada,
    'guardada_temporada': guardadaTemporada,
    'guardada por temporada': guardadaTemporada,
    'guardada-temporada': guardadaTemporada,
  };

  /// Devuelve el ID canónico o `null` si el valor no pertenece al catálogo.
  static String? normalizar(Object? value) {
    if (value is! String) {
      return null;
    }
    final key = value.trim().toLowerCase();
    if (key.isEmpty) {
      return null;
    }
    final alias = _alias[key];
    if (alias != null) {
      return alias;
    }
    return valores.contains(key) ? key : null;
  }

  /// Valor seguro para una fila que aún no trae la columna migrada.
  static String desdeMapa(Object? value) => normalizar(value) ?? disponible;

  static bool esValido(String valor) => valores.contains(valor);

  static bool esDisponible(String valor) => normalizar(valor) == disponible;

  static String etiqueta(String valor) =>
      etiquetas[valor] ?? etiquetas[disponible]!;
}
