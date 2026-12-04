import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

List<Garment> _accesorios() => <Garment>[
  prendaMotor('ac-1', categoria: 'accesorios', subcategoria: 'reloj'),
  prendaMotor('ac-2', categoria: 'accesorios', subcategoria: 'cadena'),
  prendaMotor('ac-3', categoria: 'accesorios', subcategoria: 'aretes'),
  prendaMotor('ac-4', categoria: 'accesorios', subcategoria: 'pulsera'),
];

List<Garment> _base() => <Garment>[
  prendaMotor('top', categoria: 'blusas-tops', clima: 'frio', color: 'blanco'),
  prendaMotor(
    'pantalon',
    categoria: 'pantalones',
    clima: 'frio',
    color: 'azul',
  ),
  prendaMotor(
    'zapatos',
    categoria: 'calzado',
    subcategoria: 'botas',
    clima: 'frio',
    color: 'cafe',
  ),
];

OutfitContext _contexto() => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 27),
  ocasion: 'universidad',
  clima: 'frio',
  prendasElegibles: <Garment>[..._base(), ..._accesorios()],
  accesoriosElegibles: _accesorios(),
  incluirAccesorios: true,
  maxAccesorios: 3,
);

void main() {
  test(
    'TASK-046: Quitar retira solo la tarjeta elegida y conserva el ancla',
    () async {
      final vm = OutfitResultsViewModel(contexto: _contexto());
      addTearDown(vm.dispose);
      await vm.generar();

      final antes = vm.propuestaActual!;
      final accesoriosAntes = antes.itemsDeRol(RolPrenda.accesorio);
      expect(accesoriosAntes.length, 3);
      final idQuitado = accesoriosAntes.last.garmentId;
      final principalesAntes = antes.roles.entries
          .where((entrada) => entrada.key != RolPrenda.accesorio)
          .toList();

      expect(vm.quitarItem(RolPrenda.accesorio, 2), isTrue);

      final despues = vm.propuestaActual!;
      expect(despues.itemsDeRol(RolPrenda.accesorio).length, 2);
      expect(despues.todosLosIds, isNot(contains(idQuitado)));
      expect(despues.todosLosIds, contains(accesoriosAntes.first.garmentId));
      expect(
        despues.roles.entries
            .where((entrada) => entrada.key != RolPrenda.accesorio)
            .map((entrada) => '${entrada.key.name}:${entrada.value}')
            .toList(),
        principalesAntes
            .map((entrada) => '${entrada.key.name}:${entrada.value}')
            .toList(),
      );
      expect(vm.avisoCambio, contains('Accesorio quitado'));
    },
  );

  test(
    'TASK-046: Quitar no elimina la prenda del inventario ni registra uso',
    () async {
      final vm = OutfitResultsViewModel(contexto: _contexto());
      addTearDown(vm.dispose);
      await vm.generar();
      final inventarioAntes = vm.etiquetaDe(_accesorios().first.id);

      final quitado = vm.quitarItem(RolPrenda.accesorio, 0);
      expect(quitado, isTrue);
      expect(vm.etiquetaDe(_accesorios().first.id), inventarioAntes);
      expect(vm.propuestaActual!.itemsDeRol(RolPrenda.accesorio), isNotEmpty);
      expect(
        vm.propuestaActual!.todosLosIds,
        isNot(contains(_accesorios().first.id)),
      );
    },
  );
}
