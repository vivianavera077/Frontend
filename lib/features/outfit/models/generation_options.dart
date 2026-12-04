import 'package:flutter/foundation.dart';

/// Opción cerrada del asistente «Generar outfit» (RF-301/302/303).
///
/// El ID es estable y viaja en el payload; la etiqueta es la única forma
/// visible para la usuaria. No hay texto libre: solo se puede elegir entre
/// estas opciones, definidas en el contrato TASK-014 / Fase 1.
@immutable
class GenerationOption {
  const GenerationOption({required this.id, required this.etiqueta});

  final String id;
  final String etiqueta;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GenerationOption && other.id == id && other.etiqueta == etiqueta;

  @override
  int get hashCode => Object.hash(id, etiqueta);
}

/// Catálogo canónico del asistente (contrato TASK-014 / Fase 1).
///
/// Los IDs son del asistente y no reescriben los metadatos ya guardados en las
/// prendas. La compatibilidad con esos metadatos se resuelve en memoria en
/// `outfit_context.dart`, sin migración ni reglas de recomendación.
abstract final class GenerationOptions {
  // Constantes privadas: una sola definición por ID, sin literales duplicados.
  static const String _universidad = 'universidad';
  static const String _trabajo = 'trabajo';
  static const String _cita = 'cita';
  static const String _fiesta = 'fiesta';
  static const String _eventoFormal = 'evento_formal';
  static const String _salidaCasual = 'salida_casual';

  static const String _calido = 'calido';
  static const String _templado = 'templado';
  static const String _frio = 'frio';
  static const String _lluvioso = 'lluvioso';

  static const GenerationOption universidad = GenerationOption(
    id: _universidad,
    etiqueta: 'Universidad',
  );
  static const GenerationOption trabajo = GenerationOption(
    id: _trabajo,
    etiqueta: 'Trabajo',
  );
  static const GenerationOption cita = GenerationOption(
    id: _cita,
    etiqueta: 'Cita',
  );
  static const GenerationOption fiesta = GenerationOption(
    id: _fiesta,
    etiqueta: 'Fiesta',
  );
  static const GenerationOption eventoFormal = GenerationOption(
    id: _eventoFormal,
    etiqueta: 'Evento formal',
  );
  static const GenerationOption salidaCasual = GenerationOption(
    id: _salidaCasual,
    etiqueta: 'Salida casual',
  );

  static const GenerationOption calido = GenerationOption(
    id: _calido,
    etiqueta: 'Cálido',
  );
  static const GenerationOption templado = GenerationOption(
    id: _templado,
    etiqueta: 'Templado',
  );
  static const GenerationOption frio = GenerationOption(
    id: _frio,
    etiqueta: 'Frío',
  );
  static const GenerationOption lluvioso = GenerationOption(
    id: _lluvioso,
    etiqueta: 'Lluvioso',
  );

  static const List<GenerationOption> ocasiones = <GenerationOption>[
    universidad,
    trabajo,
    cita,
    fiesta,
    eventoFormal,
    salidaCasual,
  ];

  /// El clima siempre se elige manualmente: sin geolocalización ni clima
  /// automático que pueda contradecir esta selección.
  static const List<GenerationOption> climas = <GenerationOption>[
    calido,
    templado,
    frio,
    lluvioso,
  ];

  static const List<String> ocasionIds = <String>[
    _universidad,
    _trabajo,
    _cita,
    _fiesta,
    _eventoFormal,
    _salidaCasual,
  ];

  static const List<String> climaIds = <String>[
    _calido,
    _templado,
    _frio,
    _lluvioso,
  ];

  static bool esOcasionValida(String id) => ocasionIds.contains(id);

  static bool esClimaValido(String id) => climaIds.contains(id);

  static String etiquetaOcasion(String id) {
    for (final opcion in ocasiones) {
      if (opcion.id == id) {
        return opcion.etiqueta;
      }
    }
    return '';
  }

  static String etiquetaClima(String id) {
    for (final opcion in climas) {
      if (opcion.id == id) {
        return opcion.etiqueta;
      }
    }
    return '';
  }
}
