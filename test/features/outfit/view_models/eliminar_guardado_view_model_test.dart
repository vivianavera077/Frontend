import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/outfit/view_models/saved_outfits_view_model.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fake_saved_outfit_service.dart';
import '../support/fakes_outfit_engine.dart';

/// TASK-025/Fase C: borrado confirmado sin red, sin BD real y sin datos de
/// otra cuenta. El servicio falso registra cada llamada.

SavedOutfit _outfit(String id) => SavedOutfit(
  id: id,
  fechaSeleccionada: '2026-11-22',
  criterios: const <String, Object?>{'ocasion': 'universidad'},
  sugerencias: const <String, Object?>{},
  createdAt: DateTime(2026),
  items: <ItemGuardado>[
    ItemGuardado(id: 'item-$id', garmentId: 'g-top', rol: 'superior'),
    const ItemGuardado(
      id: 'item-pantalon',
      garmentId: 'g-pantalon',
      rol: 'inferior',
    ),
  ],
);

Map<String, Garment> _inventario() => <String, Garment>{
  'g-top': prendaMotor('g-top', categoria: 'blusas-tops'),
  'g-pantalon': prendaMotor('g-pantalon', categoria: 'pantalones'),
};

SavedOutfitsViewModel _vm(
  FakeSavedOutfitService service, {
  String uid = 'u-1',
}) => SavedOutfitsViewModel(
  service: service,
  uid: uid,
  inventario: _inventario(),
);

void main() {
  group('TASK-025/Fase C — P20 en SavedOutfitsViewModel', () {
    test(
      'elimina solo el outfit confirmado con su ID real y el UID de sesión',
      () async {
        final servicio = FakeSavedOutfitService(
          filas: <SavedOutfit>[_outfit('o-1'), _outfit('o-2'), _outfit('o-3')],
        );
        final vm = _vm(servicio);
        await vm.cargar();

        await vm.eliminarOutfit('o-2');

        expect(servicio.removeCalls, 1);
        expect(servicio.idEliminado, 'o-2');
        expect(servicio.ultimoUid, 'u-1');
        expect(vm.outfits.map((o) => o.id), <String>['o-1', 'o-3']);
        expect(vm.estado, EstadoGuardados.listo);
        expect(vm.avisoEliminar, 'Outfit eliminado de tu lista.');
        // Prendas, fotos y los demás outfits no cambian.
        expect(vm.fotoDe('g-top'), 'https://fotos.stylemate.test/g-top.jpg');
        expect(vm.etiquetaDe('g-top'), 'Blusas y tops');
        expect(vm.hayPrendasBajas, isFalse);
        expect(servicio.saveCalls, 0);
      },
    );

    test('eliminar el último outfit deja el estado vacío con aviso', () async {
      final servicio = FakeSavedOutfitService(
        filas: <SavedOutfit>[_outfit('o-1')],
      );
      final vm = _vm(servicio);
      await vm.cargar();

      await vm.eliminarOutfit('o-1');

      expect(vm.estado, EstadoGuardados.vacio);
      expect(vm.outfits, isEmpty);
      expect(vm.avisoEliminar, 'Outfit eliminado de tu lista.');
      expect(servicio.removeCalls, 1);
    });

    test('error sin conexión conserva la tarjeta y permite reintentar', () async {
      final servicio = FakeSavedOutfitService(
        filas: <SavedOutfit>[_outfit('o-1'), _outfit('o-2')],
        falloRemove: const SavedOutfitServiceException(
          'Sin conexión: no pudimos quitar el outfit.',
        ),
      );
      final vm = _vm(servicio);
      await vm.cargar();

      await vm.eliminarOutfit('o-1');

      expect(servicio.removeCalls, 1);
      expect(vm.outfits.map((o) => o.id), <String>['o-1', 'o-2']);
      expect(vm.estado, EstadoGuardados.listo);
      expect(vm.idConErrorEliminar, 'o-1');
      expect(
        vm.mensajeErrorEliminar,
        'No pudimos eliminar el outfit porque no hay conexión. Tu lista sigue '
        'igual.',
      );
      expect(vm.avisoEliminar, isNull);

      servicio.falloRemove = null;
      await vm.eliminarOutfit('o-1');

      expect(servicio.removeCalls, 2);
      expect(vm.outfits.map((o) => o.id), <String>['o-2']);
      expect(vm.idConErrorEliminar, isNull);
      expect(vm.avisoEliminar, 'Outfit eliminado de tu lista.');
    });

    test('otro error real conserva la tarjeta con mensaje genérico', () async {
      final servicio = FakeSavedOutfitService(
        filas: <SavedOutfit>[_outfit('o-1')],
        falloRemove: const SavedOutfitServiceException('Fallo inesperado'),
      );
      final vm = _vm(servicio);
      await vm.cargar();

      await vm.eliminarOutfit('o-1');

      expect(vm.outfits, hasLength(1));
      expect(
        vm.mensajeErrorEliminar,
        'No pudimos eliminar el outfit. Tu lista sigue igual.',
      );
      expect(vm.avisoEliminar, isNull);
    });

    test('un ID ajeno a la lista no llama al servicio', () async {
      final servicio = FakeSavedOutfitService(
        filas: <SavedOutfit>[_outfit('o-1')],
      );
      final vm = _vm(servicio);
      await vm.cargar();

      await vm.eliminarOutfit('outfit-de-otra-cuenta');

      expect(servicio.removeCalls, 0);
      expect(vm.outfits.map((o) => o.id), <String>['o-1']);
    });

    test('sin sesión no se intenta borrar', () async {
      final servicio = FakeSavedOutfitService(
        filas: <SavedOutfit>[_outfit('o-1')],
      );
      final vm = _vm(servicio, uid: '');
      await vm.cargar();

      await vm.eliminarOutfit('o-1');

      expect(servicio.removeCalls, 0);
      expect(vm.outfits, hasLength(1));
    });

    test('el UID nunca se sustituye por el de otra cuenta', () async {
      final servicio = FakeSavedOutfitService(
        filas: <SavedOutfit>[_outfit('o-1')],
      );
      final vm = _vm(servicio, uid: 'u-1');
      await vm.cargar();

      await vm.eliminarOutfit('o-1');

      expect(servicio.ultimoUid, 'u-1');
      expect(servicio.ultimoUid, isNot('u-otra'));
      expect(servicio.removeCalls, 1);
    });
  });
}
