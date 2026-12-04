import 'package:stylemate/features/outfit/models/generation_options.dart';

/// Normalización pura del pronóstico a los cuatro climas canónicos de P18.
///
/// No consulta red, sesión ni almacenamiento: solo transforma las tres medidas
/// devueltas por Open-Meteo en un ID estable del asistente. Los umbrales están
/// declarados aquí para poder ajustarlos sin tocar la interfaz.
abstract final class WeatherNormalizer {
  static const double limiteFrio = 10;
  static const double limiteCalido = 24;

  static const String _lluvioso = 'lluvioso';
  static const String _frio = 'frio';
  static const String _templado = 'templado';
  static const String _calido = 'calido';

  /// Devuelve `calido`, `templado`, `frio` o `lluvioso`; `null` si no hay
  /// suficientes datos para proponer un clima (nunca inventa uno).
  static String? normalizar({
    double? temperatura,
    double? precipitacion,
    int? codigoWmo,
  }) {
    if (temperatura != null && (temperatura.isNaN || temperatura.isInfinite)) {
      return null;
    }
    if (precipitacion != null &&
        (precipitacion.isNaN || precipitacion.isInfinite)) {
      return null;
    }

    final String? id;
    final llueve =
        (precipitacion != null && precipitacion > 0) ||
        _esCodigoLluvia(codigoWmo);
    if (llueve) {
      id = _lluvioso;
    } else if (temperatura == null) {
      return null;
    } else if (temperatura < limiteFrio) {
      id = _frio;
    } else if (temperatura > limiteCalido) {
      id = _calido;
    } else {
      id = _templado;
    }

    // Solo se devuelven IDs existentes en el catálogo del asistente.
    return GenerationOptions.esClimaValido(id) ? id : null;
  }

  /// WMO: 51-67 llovizna/lluvia, 80-82 chubascos, 95+ tormenta.
  static bool _esCodigoLluvia(int? codigo) {
    if (codigo == null) {
      return false;
    }
    return (codigo >= 51 && codigo <= 67) ||
        (codigo >= 80 && codigo <= 82) ||
        codigo >= 95;
  }
}
