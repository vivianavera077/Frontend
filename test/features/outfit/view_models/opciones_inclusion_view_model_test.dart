import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';
import '../support/fakes_clima.dart';

Future<OutfitGenerationViewModel> _vm(List<Garment> prendas) async {
  final armario = WardrobeViewModel(
    garmentService: FakeOutfitGarmentService(prendas),
    uid: 'u-1',
  );
  await armario.load();
  return OutfitGenerationViewModel(uid: 'u-1', wardrobe: armario);
}

void main() {
  test('ambos switches nacen apagados y se conservan en el payload', () async {
    final vm = await _vm(const []);
    final payload = vm.contexto.toPayload();

    expect(vm.incluirAccesorios, isFalse);
    expect(vm.incluirCartera, isFalse);
    expect(vm.tipoCartera, isNull);
    expect(payload['incluirAccesorios'], isFalse);
    expect(payload['incluirCartera'], isFalse);
    expect(payload['tipoCartera'], isNull);
    expect(payload['accesoriosElegibles'], isEmpty);
    expect(payload['carterasElegibles'], isEmpty);
  });

  test(
    'elegibles son propias, activas y disponibles por categoría real',
    () async {
      final vm = await _vm([
        prendaCategoria('ac-1', categoria: 'accesorios'),
        prendaCategoria('ca-1', categoria: 'carteras', subcategoria: 'Bolso'),
        prendaCategoria('ca-baja', categoria: 'carteras', activa: false),
        prendaCategoria(
          'ca-lavanderia',
          categoria: 'carteras',
          disponibilidad: Disponibilidad.lavanderia,
        ),
      ]);

      expect(vm.accesoriosElegibles.map((p) => p.id).toList(), <String>[
        'ac-1',
      ]);
      expect(vm.carterasElegibles.map((p) => p.id).toList(), <String>['ca-1']);
      expect(vm.contexto.accesoriosElegibles, hasLength(1));
      expect(vm.contexto.carterasElegibles, hasLength(1));
    },
  );

  test(
    'los switches son independientes y apagar cartera limpia el tipo',
    () async {
      final vm = await _vm([
        prendaCategoria('ac-1', categoria: 'accesorios'),
        prendaCategoria('ca-1', categoria: 'carteras', subcategoria: 'Bolso'),
        prendaCategoria('ca-2', categoria: 'carteras', subcategoria: 'Mochila'),
      ]);

      vm.setIncluirAccesorios(true);
      expect(vm.incluirAccesorios, isTrue);
      expect(vm.incluirCartera, isFalse);

      vm.setIncluirCartera(true);
      expect(vm.incluirAccesorios, isTrue);
      expect(vm.incluirCartera, isTrue);

      expect(vm.tiposCartera.map((o) => o.etiqueta).toList(), <String>[
        'Bolso',
        'Mochila',
      ]);
      vm.setTipoCartera('bolso');
      expect(vm.tipoCartera, 'bolso');
      expect(vm.etiquetaTipoCartera, 'Bolso');
      expect(vm.contexto.toPayload()['tipoCartera'], 'bolso');

      vm.setTipoCartera('cartera_inexistente');
      expect(vm.tipoCartera, 'bolso', reason: 'no se acepta texto inventado');

      vm.setIncluirAccesorios(false);
      expect(vm.incluirCartera, isTrue);
      vm.setIncluirCartera(false);
      expect(vm.incluirAccesorios, isFalse);
      expect(vm.tipoCartera, isNull);
    },
  );

  test('sin carteras no se inventa tipo ni se bloquea la selección', () async {
    final vm = await _vm([prendaCategoria('ac-1', categoria: 'accesorios')]);

    expect(vm.carterasElegibles, isEmpty);
    expect(vm.tiposCartera, isEmpty);
    vm.setIncluirCartera(true);
    vm.setTipoCartera('bolso');
    expect(vm.tipoCartera, isNull);

    vm.setOcasion('cita');
    vm.setClima('templado');
    expect(vm.puedeContinuar, isTrue);
  });
}
