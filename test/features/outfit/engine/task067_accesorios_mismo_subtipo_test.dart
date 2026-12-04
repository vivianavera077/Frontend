import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

List<Garment> _base() => <Garment>[
  prendaMotor('top', categoria: 'blusas-tops', clima: 'templado'),
  prendaMotor('pantalon', categoria: 'pantalones', clima: 'templado'),
  prendaMotor(
    'zapatos',
    categoria: 'calzado',
    subcategoria: 'tenis',
    clima: 'templado',
  ),
];

/// Tres accesorios reales: dos comparten subtipo y uno no lo declara.
List<Garment> _accesorios() => <Garment>[
  prendaMotor('acc-reloj-1', categoria: 'accesorios', subcategoria: 'reloj'),
  prendaMotor('acc-reloj-2', categoria: 'accesorios', subcategoria: 'reloj'),
  prendaMotor('acc-sin-subtipo', categoria: 'accesorios', subcategoria: null),
];

OutfitContext _contexto(int max) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 29),
  ocasion: 'salida_casual',
  clima: 'templado',
  prendasElegibles: <Garment>[..._base(), ..._accesorios()],
  incluirAccesorios: true,
  accesoriosElegibles: _accesorios(),
  maxAccesorios: max,
);

void main() {
  const engine = OutfitEngine();

  for (final tope in <int>[2, 3]) {
    test(
      'TASK-067: $tope accesorios con el mismo subtipo y posiciones 0..N',
      () {
        final resultado = engine.generate(_contexto(tope));
        expect(resultado.estado, EstadoGeneracion.listo);
        expect(resultado.outfits, isNotEmpty);
        for (final propuesta in resultado.outfits) {
          final items = propuesta.itemsDeRol(RolPrenda.accesorio);
          expect(items, hasLength(tope));
          expect(items.map((item) => item.garmentId).toSet().length, tope);
          expect(
            items.map((item) => item.posicion),
            List<int>.generate(tope, (i) => i),
          );
          expect(
            propuesta.roles[RolPrenda.accesorio],
            isNotNull,
            reason: 'la vista v1 sigue apuntando a un accesorio real',
          );
          expect(propuesta.explicacion, isNot(contains('Para Templado:')));
          expect(propuesta.explicacion, isNot(contains('Para Salida casual:')));
          final guardados = OutfitSaveController.itemsDe(propuesta);
          expect(
            guardados
                .where((item) => item.rol == RolPrenda.accesorio.name)
                .map((item) => item.posicion),
            List<int>.generate(tope, (i) => i),
            reason: 'el guardado conserva TODAS las posiciones',
          );
        }
      },
    );
  }

  test('TASK-067: el validador acepta dos accesorios del mismo subtipo', () {
    const criterios = CriteriosOutfit();
    const actuales = <RolPrenda, String>{
      RolPrenda.superior: 'top',
      RolPrenda.inferior: 'pantalon',
      RolPrenda.calzado: 'zapatos',
    };
    final inventario = <Garment>[..._base(), ..._accesorios()];
    final validacion = validarRecomendacionParaUsar(
      idsRecomendados: <String>[
        'top',
        'pantalon',
        'zapatos',
        'acc-reloj-1',
        'acc-reloj-2',
      ],
      inventario: inventario,
      criterios: criterios,
      anclaId: null,
      rolesActuales: actuales,
      maxAccesorios: 2,
    );
    expect(validacion.resultado, ResultadoUsarRecomendacion.aplicable);
    final accesorios = validacion.items
        .where((item) => item.rol == RolPrenda.accesorio)
        .toList();
    expect(accesorios, hasLength(2));
    expect(accesorios.map((item) => item.posicion), <int>[0, 1]);
    expect(accesorios.map((item) => item.garmentId), <String>[
      'acc-reloj-1',
      'acc-reloj-2',
    ]);
  });

  test('TASK-067: el validador rechaza más accesorios que el tope', () {
    const criterios = CriteriosOutfit();
    final inventario = <Garment>[..._base(), ..._accesorios()];
    final validacion = validarRecomendacionParaUsar(
      idsRecomendados: <String>[
        'top',
        'pantalon',
        'zapatos',
        'acc-reloj-1',
        'acc-reloj-2',
        'acc-sin-subtipo',
      ],
      inventario: inventario,
      criterios: criterios,
      anclaId: null,
      rolesActuales: const <RolPrenda, String>{RolPrenda.superior: 'otro-top'},
      maxAccesorios: 2,
    );
    expect(validacion.resultado, ResultadoUsarRecomendacion.incompleta);
  });
}
