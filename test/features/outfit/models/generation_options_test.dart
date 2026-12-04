import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';

void main() {
  test('seis ocasiones con IDs estables y etiquetas del contrato', () {
    expect(GenerationOptions.ocasiones, hasLength(6));
    expect(GenerationOptions.ocasionIds, <String>[
      'universidad',
      'trabajo',
      'cita',
      'fiesta',
      'evento_formal',
      'salida_casual',
    ]);
    expect(
      GenerationOptions.ocasiones.map((opcion) => opcion.etiqueta).toList(),
      <String>[
        'Universidad',
        'Trabajo',
        'Cita',
        'Fiesta',
        'Evento formal',
        'Salida casual',
      ],
    );
  });

  test('cuatro climas manuales con IDs estables', () {
    expect(GenerationOptions.climas, hasLength(4));
    expect(GenerationOptions.climaIds, <String>[
      'calido',
      'templado',
      'frio',
      'lluvioso',
    ]);
    expect(
      GenerationOptions.climas.map((opcion) => opcion.etiqueta).toList(),
      <String>['Cálido', 'Templado', 'Frío', 'Lluvioso'],
    );
  });

  test('catálogo cerrado: rechaza texto libre e IDs desconocidos', () {
    expect(GenerationOptions.esOcasionValida('trabajo'), isTrue);
    expect(GenerationOptions.esOcasionValida('Trabajo'), isFalse);
    expect(GenerationOptions.esOcasionValida('mi ocasión'), isFalse);
    expect(GenerationOptions.esClimaValido('frio'), isTrue);
    expect(GenerationOptions.esClimaValido('frío'), isFalse);
    expect(GenerationOptions.esClimaValido('lluvia'), isFalse);
  });

  test('etiquetas legibles para el resumen', () {
    expect(GenerationOptions.etiquetaOcasion('evento_formal'), 'Evento formal');
    expect(GenerationOptions.etiquetaClima('frio'), 'Frío');
    expect(GenerationOptions.etiquetaOcasion('desconocido'), isEmpty);
    expect(GenerationOptions.etiquetaClima('desconocido'), isEmpty);
  });
}
