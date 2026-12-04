import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';

Future<OutfitGenerationViewModel> _vm(List<Garment> prendas) async {
  final armario = WardrobeViewModel(
    garmentService: FakeOutfitGarmentService(prendas),
    uid: 'u-1',
  );
  await armario.load();
  return OutfitGenerationViewModel(uid: 'u-1', wardrobe: armario);
}

void main() {
  group('TASK-040 — alias de ocasión en el generador', () {
    test('diario equivale a salida_casual sin reescribir la prenda', () async {
      final prenda = prendaDePrueba('a-1', ocasiones: const <String>['diario']);
      final vm = await _vm(<Garment>[prenda]);

      vm.setOcasion('salida_casual');
      expect(vm.contexto.elegibilidadDe('a-1')?.ocasion, isTrue);
      // La fila original conserva su texto histórico.
      expect(prenda.ocasiones, <String>['diario']);
      expect(vm.contexto.prendasElegibles.single.ocasiones, <String>[
        'salida_casual',
      ]);
      vm.dispose();
    });

    test('deporte también equivale a salida_casual', () async {
      final prenda = prendaDePrueba(
        'a-2',
        ocasiones: const <String>['deporte'],
      );
      final vm = await _vm(<Garment>[prenda]);

      vm.setOcasion('salida_casual');
      expect(vm.contexto.elegibilidadDe('a-2')?.ocasion, isTrue);
      expect(prenda.ocasiones, <String>['deporte']);
      vm.dispose();
    });
  });

  group('TASK-040 — compuerta tri-state de chaqueta', () {
    test('nace en null y viaja en el payload del contexto', () async {
      final vm = await _vm(const <Garment>[]);

      expect(vm.incluirChaqueta, isNull);
      expect(vm.payloadConChaqueta['incluirChaqueta'], isNull);

      vm.setIncluirChaqueta(true);
      expect(vm.incluirChaqueta, isTrue);
      expect(vm.payloadConChaqueta['incluirChaqueta'], isTrue);

      vm.setIncluirChaqueta(false);
      expect(vm.payloadConChaqueta['incluirChaqueta'], isFalse);

      vm.setIncluirChaqueta(null);
      expect(vm.incluirChaqueta, isNull);
      vm.dispose();
    });
  });
}
