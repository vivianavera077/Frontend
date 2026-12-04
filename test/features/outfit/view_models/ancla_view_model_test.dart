import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';
import '../support/fakes_outfit_engine.dart';

Future<OutfitGenerationViewModel> _vm(List<Garment> filas) async {
  final wardrobe = WardrobeViewModel(
    garmentService: FakeOutfitGarmentService(filas),
    uid: 'u-1',
  );
  await wardrobe.load();
  return OutfitGenerationViewModel(uid: 'u-1', wardrobe: wardrobe);
}

void main() {
  test(
    'ancla disponible viaja por ID en el contexto y en el payload',
    () async {
      final ancla = prendaMotor(
        'ancla-1',
        categoria: 'blusas-tops',
      ).copyWith(nombreEtiqueta: 'Mi blusa');
      final vm = await _vm([ancla]);

      vm.setAncla(ancla);
      expect(vm.ancla?.id, 'ancla-1');
      expect(vm.anclaNoDisponible, isFalse);
      expect(vm.contexto.anclaId, 'ancla-1');
      expect(vm.contexto.toPayload()['anclaId'], 'ancla-1');
      expect(vm.contexto.copyWith().anclaId, 'ancla-1');
    },
  );

  test(
    'ancla no disponible bloquea la búsqueda sin generar ni cambiar estado',
    () async {
      final ancla = prendaMotor(
        'ancla-lav',
        categoria: 'blusas-tops',
        disponibilidad: Disponibilidad.lavanderia,
      );
      final vm = await _vm([ancla]);
      vm.setAncla(ancla);
      vm.setOcasion('universidad');
      vm.setClima('templado');

      expect(vm.anclaNoDisponible, isTrue);
      expect(vm.puedeGenerarConAncla, isFalse);
      expect(vm.contexto.anclaId, 'ancla-lav');
      vm.buscarOpciones();
      expect(vm.mostrarEstadoMotor, isFalse);
      // La prenda conserva su estado: nadie la pone disponible automáticamente.
      expect(vm.ancla!.disponibilidad, Disponibilidad.lavanderia);
    },
  );

  test('un cambio de disponibilidad del inventario conmuta a aviso', () async {
    final ancla = prendaMotor('ancla-1', categoria: 'blusas-tops');
    final servicio = FakeOutfitGarmentService([ancla]);
    final wardrobe = WardrobeViewModel(garmentService: servicio, uid: 'u-1');
    await wardrobe.load();
    final vm = OutfitGenerationViewModel(uid: 'u-1', wardrobe: wardrobe);
    vm.setAncla(ancla);
    expect(vm.anclaNoDisponible, isFalse);

    servicio.rows[0] = ancla.copyWith(
      disponibilidad: Disponibilidad.guardadaTemporada,
    );
    await wardrobe.load();
    await vm.sincronizarInventario();

    expect(vm.anclaNoDisponible, isTrue);
    expect(vm.contexto.anclaId, 'ancla-1');
    expect(vm.puedeGenerarConAncla, isFalse);
  });
}
