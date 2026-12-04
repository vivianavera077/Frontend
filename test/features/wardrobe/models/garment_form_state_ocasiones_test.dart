import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';

void main() {
  group('TASK-040 — ocasiones unificadas (catálogo 6.1)', () {
    test('la única fuente es GenerationOptions.ocasiones', () {
      expect(
        GarmentFormState.ocasionesOpciones,
        same(GenerationOptions.ocasiones),
      );
      expect(
        GarmentFormState.ocasionSugerencias,
        GenerationOptions.ocasionIds.toSet(),
      );
      expect(GarmentFormState.ocasionSugerencias, hasLength(6));
      expect(GarmentFormState.ocasionSugerencias, isNot(contains('diario')));
      expect(GarmentFormState.ocasionSugerencias, isNot(contains('deporte')));
    });

    test('alias históricos se normalizan en memoria sin crear valores', () {
      expect(GarmentFormState.ocasionCanonica('diario'), 'salida_casual');
      expect(GarmentFormState.ocasionCanonica('DEPORTE'), 'salida_casual');
      expect(GarmentFormState.ocasionCanonica('universidad'), 'universidad');
      expect(GarmentFormState.grupoOcasion('salida_casual'), <String>{
        'salida_casual',
        'diario',
        'deporte',
      });
      expect(GarmentFormState.grupoOcasion('trabajo'), <String>{'trabajo'});
    });

    test('ocasionesCanonicas conserva la fila original', () {
      const originales = <String>['diario', 'trabajo'];
      final resultado = GarmentFormState.ocasionesCanonicas(originales);

      expect(resultado, <String>['salida_casual', 'trabajo']);
      expect(originales, <String>['diario', 'trabajo']);
      expect(
        GarmentFormState.ocasionesCanonicas(<String>['diario', 'deporte']),
        <String>['salida_casual'],
      );
    });
  });
}
