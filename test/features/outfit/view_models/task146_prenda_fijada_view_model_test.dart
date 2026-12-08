import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

OutfitContext _contexto(List<Garment> prendas) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  prendasElegibles: prendas,
);

List<Garment> _inventario() => <Garment>[
  prendaMotor('top-1', categoria: 'blusas-tops'),
  prendaMotor('top-2', categoria: 'blusas-tops'),
  prendaMotor('top-3', categoria: 'blusas-tops'),
  prendaMotor('pantalon-1', categoria: 'pantalones'),
  prendaMotor('pantalon-2', categoria: 'pantalones'),
  prendaMotor('pantalon-3', categoria: 'pantalones'),
  prendaMotor('z-tenis', categoria: 'calzado', subcategoria: 'tenis'),
  prendaMotor('z-botas', categoria: 'calzado', subcategoria: 'botas'),
  prendaMotor('z-tacones', categoria: 'calzado', subcategoria: 'tacones'),
];

void main() {
  test(
    'tras cambiar una prenda, combinar la conserva en todas las propuestas',
    () async {
      final vm = OutfitResultsViewModel(contexto: _contexto(_inventario()));
      await vm.generar();
      expect(vm.estado, EstadoResultados.listo);

      final alternativas = vm.alternativasDelRol(RolPrenda.superior);
      expect(alternativas, isNotEmpty);
      final elegida = alternativas.first.id;
      expect(vm.aplicarAlternativa(RolPrenda.superior, elegida), isTrue);
      expect(vm.prendaFijadaId, elegida);

      await vm.generarConservandoPrendaFijada();
      expect(vm.estado, EstadoResultados.listo);
      expect(vm.propuestas, isNotEmpty);
      for (final propuesta in vm.propuestas) {
        expect(propuesta.roles[RolPrenda.superior], elegida);
      }
    },
  );

  test('restablecer el look suelta la prenda fijada', () async {
    final vm = OutfitResultsViewModel(contexto: _contexto(_inventario()));
    await vm.generar();
    final elegida = vm.alternativasDelRol(RolPrenda.superior).first.id;
    expect(vm.aplicarAlternativa(RolPrenda.superior, elegida), isTrue);
    expect(vm.prendaFijadaId, isNotNull);

    vm.restablecerLook();
    expect(vm.prendaFijadaId, isNull);
  });

  test('combinar conservando se repite con opciones nuevas', () async {
    final vm = OutfitResultsViewModel(contexto: _contexto(_inventario()));
    await vm.generar();
    final elegida = vm.alternativasDelRol(RolPrenda.superior).first.id;
    expect(vm.aplicarAlternativa(RolPrenda.superior, elegida), isTrue);

    final firmas = <String>{};
    for (var uso = 0; uso < 3; uso++) {
      await vm.generarConservandoPrendaFijada();
      final actual = vm.propuestaActual!;
      expect(actual.roles[RolPrenda.superior], elegida, reason: 'uso $uso');
      expect(
        firmas.add(OutfitEngine.firmaCompleta(actual)),
        isTrue,
        reason: 'el uso $uso no debe repetir la misma combinación',
      );
    }
  });

  test(
    'tras conservar, «Otra propuesta» regenera un outfit completo',
    () async {
      final vm = OutfitResultsViewModel(contexto: _contexto(_inventario()));
      await vm.generar();
      final elegida = vm.alternativasDelRol(RolPrenda.superior).first.id;
      expect(vm.aplicarAlternativa(RolPrenda.superior, elegida), isTrue);
      await vm.generarConservandoPrendaFijada();
      final antes = vm.propuestaActual!;

      vm.siguiente();
      final despues = vm.propuestaActual!;
      expect(
        OutfitEngine.firmaCompleta(despues),
        isNot(OutfitEngine.firmaCompleta(antes)),
      );
      expect(despues.roles[RolPrenda.superior], elegida);
      expect(vm.avisoCambio, 'Regenerar outfit');
    },
  );
}
