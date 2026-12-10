// TASK-160: el panel de filtros de ocasión de capturas anteriores
// (`wardrobe-filters-tile`) ya no existe en la pantalla. Se conserva la
// intención original en la capa vigente: el estado de filtros del armario,
// que es lo que consumía aquel panel y sigue consumiendo la pantalla.

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/models/wardrobe_filter_state.dart';

/// Aplica el grupo completo de una ocasión, como hacía el chip del panel.
WardrobeFilterState _conGrupo(String ocasion) {
  var filtros = const WardrobeFilterState();
  for (final id in GarmentFormState.grupoOcasion(ocasion)) {
    filtros = filtros.toggle(WardrobeFilterState.dimensionOcasion, id);
  }
  return filtros;
}

void main() {
  group('TASK-040/160 — filtros de ocasión en el estado vigente', () {
    test('«Salida casual» alcanza una prenda con alias diario', () {
      final original = <String>['diario'];
      final filtros = _conGrupo('salida_casual');

      // El grupo incluye el ID canónico y el alias histórico.
      expect(
        filtros.ocasiones,
        containsAll(<String>['salida_casual', 'diario']),
      );
      // La prenda guardada como «diario» entra por intersección.
      expect(
        filtros.matches(categoria: 'blusas-tops', ocasiones: original),
        isTrue,
      );
      expect(
        filtros.matches(
          categoria: 'blusas-tops',
          ocasiones: const <String>['trabajo'],
        ),
        isFalse,
      );
      // El dato guardado no se reescribe.
      expect(original, <String>['diario']);
    });

    test('alternar el grupo dos veces deja la dimensión inactiva', () {
      var filtros = const WardrobeFilterState();
      final grupo = GarmentFormState.grupoOcasion('salida_casual');

      for (final id in grupo) {
        filtros = filtros.toggle(WardrobeFilterState.dimensionOcasion, id);
      }
      expect(filtros.ocasiones, isNotEmpty);

      for (final id in grupo) {
        filtros = filtros.toggle(WardrobeFilterState.dimensionOcasion, id);
      }
      expect(filtros.ocasiones, isEmpty);
    });
  });
}
