import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';
import '../support/fakes_outfit_engine.dart';

List<Garment> _inventario() => <Garment>[
  prendaMotor(
    'top',
    categoria: 'blusas-tops',
    clima: 'templado',
    color: 'blanco',
    ocasiones: const <String>['universidad'],
  ),
  prendaMotor(
    'pantalon',
    categoria: 'pantalones',
    clima: 'templado',
    color: 'azul',
    ocasiones: const <String>['universidad'],
  ),
  // Repuestos: al dar de baja una prenda usada aún existe outfit completo.
  prendaMotor(
    'top-repuesto',
    categoria: 'blusas-tops',
    clima: 'templado',
    color: 'blanco',
    ocasiones: const <String>['universidad'],
  ),
  prendaMotor(
    'pantalon-repuesto',
    categoria: 'pantalones',
    clima: 'templado',
    color: 'azul',
    ocasiones: const <String>['universidad'],
  ),
  prendaMotor(
    'z-tenis',
    categoria: 'calzado',
    subcategoria: 'tenis',
    clima: 'templado',
    color: 'gris',
    ocasiones: const <String>['universidad'],
  ),
  prendaMotor(
    'z-botas',
    categoria: 'calzado',
    subcategoria: 'botas',
    clima: 'templado',
    color: 'cafe',
    ocasiones: const <String>['universidad'],
  ),
];

OutfitContext _contexto(List<Garment> prendas) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: prendas,
);

List<String> _ids(Iterable<Garment> prendas) =>
    prendas.map((prenda) => prenda.id).toList();

void main() {
  test(
    'P18 ve altas y bajas del armario compartido sin crear otro ViewModel',
    () async {
      final service = FakeOutfitGarmentService(<Garment>[
        prendaDePrueba('a'),
        prendaDePrueba('b', disponibilidad: Disponibilidad.lavanderia),
      ]);
      final wardrobe = WardrobeViewModel(garmentService: service, uid: 'u-1');
      await wardrobe.load();
      final outfit = OutfitGenerationViewModel(uid: 'u-1', wardrobe: wardrobe);
      expect(_ids(outfit.prendasElegibles), <String>['a']);

      // Alta en el armario compartido: P18 se entera por el listener.
      service.rows.add(prendaDePrueba('c'));
      await wardrobe.load();
      expect(_ids(outfit.prendasElegibles), <String>['a', 'c']);

      // Baja del inventario: desaparece de los elegibles sin otra instancia.
      service.rows.removeWhere((prenda) => prenda.id == 'a');
      await wardrobe.load();
      expect(_ids(outfit.prendasElegibles), <String>['c']);
      expect(outfit.contexto.prendasElegibles, hasLength(1));
      expect(service.listCalls, 3);
    },
  );

  test(
    'P18 recarga al volver solo tras una mutación real del inventario',
    () async {
      final service = FakeOutfitGarmentService(<Garment>[prendaDePrueba('a')]);
      final wardrobe = WardrobeViewModel(garmentService: service, uid: 'u-1');
      await wardrobe.load();
      final outfit = OutfitGenerationViewModel(uid: 'u-1', wardrobe: wardrobe);
      final llamadas = service.listCalls;

      expect(await wardrobe.reloadIfInvalid(), isFalse);
      expect(service.listCalls, llamadas);
      expect(_ids(outfit.prendasElegibles), <String>['a']);

      service.rows.add(prendaDePrueba('b'));
      wardrobe.markInvalido();
      expect(await wardrobe.reloadIfInvalid(), isTrue);
      expect(service.listCalls, llamadas + 1);
      expect(_ids(outfit.prendasElegibles), <String>['a', 'b']);
    },
  );

  test('P19 marca propuestas obsoletas tras una baja y regenera sin borrar la selección', () async {
    final prendas = _inventario();
    final service = FakeOutfitGarmentService(prendas);
    final wardrobe = WardrobeViewModel(garmentService: service, uid: 'u-1');
    await wardrobe.load();
    final contexto = _contexto(wardrobe.garments);
    final vm = OutfitResultsViewModel(contexto: contexto, wardrobe: wardrobe);
    await vm.generar();

    expect(vm.estado, EstadoResultados.listo);
    expect(vm.propuestas, isNotEmpty);
    final victima = vm.propuestas.first.roles.values.first;
    expect(vm.inventarioCambio, isFalse);

    service.rows.removeWhere((prenda) => prenda.id == victima);
    await wardrobe.load();
    expect(vm.inventarioCambio, isTrue);

    await vm.regenerar();
    expect(vm.inventarioCambio, isFalse);
    expect(vm.estado, EstadoResultados.listo);
    expect(vm.propuestas.first.roles.values, isNot(contains(victima)));
    expect(vm.contexto.ocasion, 'universidad');
    expect(vm.contexto.clima, 'templado');
    expect(vm.contexto.fecha, DateTime(2026, 11, 22));
  });

  test('P19 no cruza cuentas: ignora un armario con otro UID', () async {
    final service = FakeOutfitGarmentService(_inventario());
    final otro = WardrobeViewModel(garmentService: service, uid: 'otra');
    await otro.load();
    final vm = OutfitResultsViewModel(
      contexto: _contexto(const <Garment>[]),
      wardrobe: otro,
    );
    await vm.generar();

    await otro.load();
    expect(vm.inventarioCambio, isFalse);
    expect(vm.fotoDe('top'), isNull);
  });
}
