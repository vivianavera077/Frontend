import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fake_saved_outfit_service.dart';

OutfitProposal _propuesta({int posicion = 0, String segundoId = 'g-ac-2'}) =>
    OutfitProposal(
      id: 'p-1',
      roles: const <RolPrenda, String>{
        RolPrenda.superior: 'g-top',
        RolPrenda.inferior: 'g-pantalon',
        RolPrenda.calzado: 'g-zapato',
        RolPrenda.accesorio: 'g-ac-1',
      },
      items: <ItemPropuesta>[
        const ItemPropuesta(rol: RolPrenda.superior, garmentId: 'g-top'),
        const ItemPropuesta(rol: RolPrenda.inferior, garmentId: 'g-pantalon'),
        const ItemPropuesta(rol: RolPrenda.calzado, garmentId: 'g-zapato'),
        const ItemPropuesta(
          rol: RolPrenda.accesorio,
          garmentId: 'g-ac-1',
          subtipo: 'reloj',
          posicion: 0,
        ),
        ItemPropuesta(
          rol: RolPrenda.accesorio,
          garmentId: segundoId,
          subtipo: posicion == 1 ? 'cadena' : 'reloj',
          posicion: posicion == 1 ? 1 : 0,
        ),
      ],
      fechaCivil: '2026-11-27',
      criterios: const CriteriosOutfit(ocasion: 'universidad', clima: 'frio'),
      versionReglas: 1,
      semilla: 1,
      puntaje: 10,
      explicacion: 'Conjunto de prueba',
      compatibilidadClima: CompatibilidadClima.compatible,
    );

OutfitContext _contexto() => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 27),
  ocasion: 'universidad',
  clima: 'frio',
  prendasElegibles: const <Garment>[],
);

void main() {
  test('itemsDe incluye TODOS los IDs, roles, subtipos y posiciones', () {
    final items = OutfitSaveController.itemsDe(_propuesta(posicion: 1));
    expect(items.map((item) => item.garmentId), <String>[
      'g-top',
      'g-pantalon',
      'g-zapato',
      'g-ac-1',
      'g-ac-2',
    ]);
    expect(items.last.subtipo, 'cadena');
    expect(items.last.posicion, 1);
    final payload = items.last.toInsertMap('o-1');
    expect(payload['posicion'], 1);
    expect(payload.containsKey('subtipo'), isFalse);
    expect(items.toString(), isNot(contains('http')));
  });

  test('firmaDe distingue conjuntos que solo difieren en posición o ID', () {
    final contexto = _contexto();
    final primero = OutfitSaveController.firmaDe(
      _propuesta(posicion: 1),
      contexto,
    );
    final otroId = OutfitSaveController.firmaDe(
      _propuesta(posicion: 1, segundoId: 'g-ac-3'),
      contexto,
    );
    final otraPosicion = OutfitSaveController.firmaDe(
      _propuesta(posicion: 0, segundoId: 'g-ac-2'),
      contexto,
    );
    expect(otroId, isNot(primero));
    expect(otraPosicion, isNot(primero));
  });

  test('payload de INSERT incluye posiciones distintas para el mismo rol', () {
    final accesorios = OutfitSaveController.itemsDe(_propuesta(posicion: 1))
        .where((item) => item.rol == 'accesorio')
        .toList();

    expect(accesorios.length, 2);
    final payloads = [for (final item in accesorios) item.toInsertMap('o-1')];
    expect(payloads.map((payload) => payload['posicion']), <int>[0, 1]);
    expect(
      payloads.map((payload) => payload['posicion']).toSet().length,
      2,
      reason: 'unique(outfit_id, rol, posicion) ya aplicado',
    );
    expect(payloads.every((payload) => payload['rol'] == 'accesorio'), isTrue);
  });

  test(
    'fake con compuerta explícita acepta el guardado y el payload',
    () async {
      final servicio = FakeSavedOutfitService();
      final control = OutfitSaveController(
        service: servicio,
        uid: 'u-1',
        permitirMultiplesAccesorios: true,
      );
      await control.guardar(
        propuesta: _propuesta(posicion: 1),
        contexto: _contexto(),
      );

      expect(control.estado, EstadoGuardado.guardado);
      expect(servicio.saveCalls, 1);
      final accesorios = servicio.itemsGuardados!
          .where((item) => item.rol == 'accesorio')
          .toList();
      expect(accesorios.map((item) => item.garmentId), <String>[
        'g-ac-1',
        'g-ac-2',
      ]);
      expect(accesorios.map((item) => item.posicion), <int>[0, 1]);
    },
  );

  test('filas históricas sin posición se leen como 0', () {
    final item = ItemGuardado.fromMap(<String, dynamic>{
      'id': 'i-1',
      'garment_id': 'g-ac-1',
      'rol': 'accesorio',
    });
    expect(item.posicion, 0);
    expect(item.subtipo, isNull);
  });

  test('fromMap conserva posición y subtipo al consultar guardados', () {
    final posicionLeida = ItemGuardado.fromMap(<String, dynamic>{
      'id': 'i-2',
      'garment_id': 'g-ac-2',
      'rol': 'accesorio',
      'posicion': 2,
      'subtipo': 'cadena',
    });
    expect(posicionLeida.posicion, 2);
    expect(posicionLeida.subtipo, 'cadena');

    final guardado = SavedOutfit.fromMap(<String, dynamic>{
      'id': 'o-1',
      'fecha_seleccionada': '2026-11-27',
      'criterios': <String, Object?>{},
      'sugerencias': <String, Object?>{},
      'created_at': '2026-11-27T00:00:00',
      'saved_outfit_items': <Object>[
        <String, Object?>{
          'id': 'i-1',
          'garment_id': 'g-ac-1',
          'rol': 'accesorio',
          'posicion': 1,
          'subtipo': 'reloj',
        },
        <String, Object?>{
          'id': 'i-2',
          'garment_id': 'g-ac-2',
          'rol': 'accesorio',
          'posicion': 0,
          'subtipo': 'cadena',
        },
      ],
    });
    expect(guardado.itemsOrdenados.map((item) => item.garmentId), <String>[
      'g-ac-2',
      'g-ac-1',
    ]);
    expect(guardado.itemsOrdenados.map((item) => item.posicion), <int>[0, 1]);
    expect(guardado.itemsOrdenados.last.subtipo, 'reloj');
  });
}
