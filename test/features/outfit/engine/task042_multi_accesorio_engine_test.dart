import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

List<Garment> _base() => <Garment>[
  prendaMotor('top', categoria: 'blusas-tops', clima: 'frio', estilo: 'casual'),
  prendaMotor(
    'pantalon',
    categoria: 'pantalones',
    clima: 'frio',
    estilo: 'casual',
  ),
  prendaMotor(
    'zapatos',
    categoria: 'calzado',
    subcategoria: 'botas',
    clima: 'frio',
    estilo: 'casual',
  ),
];

List<Garment> _accesorios() => <Garment>[
  for (final par in <(String, String)>[
    ('reloj-1', 'reloj'),
    ('cadena-1', 'cadena'),
    ('aretes-1', 'aretes'),
    ('reloj-2', 'reloj'),
  ])
    prendaMotor(
      par.$1,
      categoria: 'accesorios',
      subcategoria: par.$2,
      clima: 'frio',
      estilo: 'casual',
    ),
];

OutfitContext _contexto({
  required List<Garment> accesorios,
  int? maxAccesorios,
  bool? incluirChaqueta,
  List<Garment> chaquetas = const <Garment>[],
  String? anclaId,
  bool incluirCartera = false,
}) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 27),
  ocasion: 'universidad',
  clima: 'frio',
  // P18 envía todas las elegibles aquí y además copia las de cada rol opcional.
  prendasElegibles: <Garment>[..._base(), ...chaquetas, ...accesorios],
  anclaId: anclaId,
  incluirAccesorios: true,
  incluirCartera: incluirCartera,
  accesoriosElegibles: accesorios,
  carterasElegibles: incluirCartera
      ? <Garment>[
          prendaMotor(
            'cartera-1',
            categoria: 'carteras',
            subcategoria: 'bolso',
            clima: 'frio',
          ),
          prendaMotor(
            'cartera-2',
            categoria: 'carteras',
            subcategoria: 'bolso',
            clima: 'frio',
          ),
        ]
      : const <Garment>[],
  maxAccesorios: maxAccesorios ?? 1,
  incluirChaqueta: incluirChaqueta,
);

void main() {
  const engine = OutfitEngine();

  test('RF-404: default conservador de un accesorio y sin duplicados', () {
    final resultado = engine.generate(_contexto(accesorios: _accesorios()));
    expect(resultado.estado, EstadoGeneracion.listo);
    for (final propuesta in resultado.outfits) {
      final items = propuesta.itemsDeRol(RolPrenda.accesorio);
      expect(items.length, 1);
      expect(propuesta.roles[RolPrenda.accesorio], items.first.garmentId);
      expect(
        propuesta.todosLosIds.toSet().length,
        propuesta.todosLosIds.length,
        reason: 'ningún ID se repite en dos huecos',
      );
    }
  });

  test(
    'RF-404: hasta tres accesorios de subcategorías distintas, sin saturar',
    () {
      final resultado = engine.generate(
        _contexto(accesorios: _accesorios(), maxAccesorios: 3),
      );
      expect(resultado.outfits, isNotEmpty);
      for (final propuesta in resultado.outfits) {
        final items = propuesta.itemsDeRol(RolPrenda.accesorio);
        expect(items.length, 3);
        expect(items.map((item) => item.subtipo).toSet().length, 3);
        expect(items.map((item) => item.posicion).toList(), <int>[0, 1, 2]);
        expect(items.map((item) => item.garmentId).toSet().length, 3);
        expect(
          propuesta.roles.values.toSet().length,
          propuesta.roles.length,
          reason: 'la vista v1 sigue teniendo un ID por rol',
        );
        // Principales intactos.
        expect(propuesta.roles[RolPrenda.superior], 'top');
        expect(propuesta.roles[RolPrenda.inferior], 'pantalon');
        expect(propuesta.roles[RolPrenda.calzado], 'zapatos');
      }
    },
  );

  test('RF-404: cartera máximo uno con independencia de los accesorios', () {
    final resultado = engine.generate(
      _contexto(
        accesorios: _accesorios(),
        maxAccesorios: 3,
        incluirCartera: true,
      ),
    );
    for (final propuesta in resultado.outfits) {
      expect(propuesta.itemsDeRol(RolPrenda.cartera).length, 1);
      expect(propuesta.itemsDeRol(RolPrenda.accesorio).length, 3);
    }
  });

  test('RF-404: el ancla accesorio se conserva y no se duplica', () {
    final resultado = engine.generate(
      _contexto(
        accesorios: _accesorios(),
        maxAccesorios: 3,
        anclaId: 'cadena-1',
      ),
    );
    expect(resultado.estado, EstadoGeneracion.listo);
    for (final propuesta in resultado.outfits) {
      final accesorios = propuesta.itemsDeRol(RolPrenda.accesorio);
      expect(accesorios.map((item) => item.garmentId), contains('cadena-1'));
      expect(accesorios.first.garmentId, 'cadena-1');
      // Compatibilidad v1: con ancla accesorio no se añaden más del mismo rol.
      expect(accesorios.length, 1);
    }
  });

  test('TASK-040: incluirChaqueta=false excluye, true exige compatible', () {
    final chaquetas = <Garment>[
      prendaMotor(
        'chaqueta-frio',
        categoria: 'chaquetas',
        clima: 'frio',
        estilo: 'casual',
      ),
    ];
    final sin = engine.generate(
      _contexto(
        accesorios: _accesorios(),
        incluirChaqueta: false,
        chaquetas: chaquetas,
      ),
    );
    for (final propuesta in sin.outfits) {
      expect(propuesta.itemsDeRol(RolPrenda.chaqueta), isEmpty);
    }
    final si = engine.generate(
      _contexto(
        accesorios: _accesorios(),
        incluirChaqueta: true,
        chaquetas: chaquetas,
      ),
    );
    for (final propuesta in si.outfits) {
      expect(
        propuesta.itemsDeRol(RolPrenda.chaqueta).single.garmentId,
        'chaqueta-frio',
      );
    }
    // null conserva el comportamiento anterior (RF-308).
    final automatico = engine.generate(
      _contexto(accesorios: _accesorios(), chaquetas: chaquetas),
    );
    for (final propuesta in automatico.outfits) {
      expect(propuesta.roles[RolPrenda.chaqueta], 'chaqueta-frio');
    }
  });

  test(
    'TASK-040: un ancla chaqueta se respeta aunque la compuerta seja false',
    () {
      final chaqueta = prendaMotor(
        'chaqueta-ancla',
        categoria: 'chaquetas',
        clima: 'frio',
        estilo: 'casual',
      );
      final resultado = engine.generate(
        _contexto(
          accesorios: _accesorios(),
          incluirChaqueta: false,
          chaquetas: <Garment>[chaqueta],
          anclaId: 'chaqueta-ancla',
        ),
      );
      expect(resultado.estado, EstadoGeneracion.listo);
      for (final propuesta in resultado.outfits) {
        expect(
          propuesta.itemsDeRol(RolPrenda.chaqueta).single.garmentId,
          'chaqueta-ancla',
        );
      }
    },
  );

  test('TASK-040: true sin chaqueta compatible no inventa capa', () {
    final resultado = engine.generate(
      _contexto(
        accesorios: _accesorios(),
        incluirChaqueta: true,
        chaquetas: <Garment>[
          prendaMotor(
            'chaqueta-calida',
            categoria: 'chaquetas',
            clima: 'calido',
          ),
        ],
      ),
    );
    for (final propuesta in resultado.outfits) {
      expect(propuesta.itemsDeRol(RolPrenda.chaqueta), isEmpty);
    }
  });

  test('TASK-042: sustituir un accesorio por posición conserva los demás', () {
    const criterios = CriteriosOutfit(ocasion: 'universidad', clima: 'frio');
    final propuesta = OutfitProposal(
      id: 'p-1',
      roles: const <RolPrenda, String>{
        RolPrenda.superior: 'top',
        RolPrenda.inferior: 'pantalon',
        RolPrenda.calzado: 'zapatos',
        RolPrenda.accesorio: 'reloj-1',
      },
      items: const <ItemPropuesta>[
        ItemPropuesta(rol: RolPrenda.superior, garmentId: 'top'),
        ItemPropuesta(rol: RolPrenda.inferior, garmentId: 'pantalon'),
        ItemPropuesta(rol: RolPrenda.calzado, garmentId: 'zapatos'),
        ItemPropuesta(
          rol: RolPrenda.accesorio,
          garmentId: 'reloj-1',
          subtipo: 'reloj',
          posicion: 0,
        ),
        ItemPropuesta(
          rol: RolPrenda.accesorio,
          garmentId: 'cadena-1',
          subtipo: 'cadena',
          posicion: 1,
        ),
      ],
      fechaCivil: '2026-11-27',
      criterios: criterios,
      versionReglas: 1,
      semilla: 1,
      puntaje: 10,
      explicacion: 'Conjunto de prueba',
      compatibilidadClima: CompatibilidadClima.compatible,
    );
    final inventario = <Garment>[..._base(), ..._accesorios()];
    final alternativas = alternativasParaItem(
      propuesta,
      RolPrenda.accesorio,
      1,
      inventario,
      criterios,
      null,
    );
    expect(
      alternativas.map((prenda) => prenda.id),
      isNot(contains('cadena-1')),
    );
    expect(alternativas.map((prenda) => prenda.id), isNot(contains('reloj-1')));

    final elegida = alternativas.first.id;
    final cambio = cambiarItem(
      propuesta,
      RolPrenda.accesorio,
      1,
      inventario,
      criterios,
      null,
      prendaIdForzada: elegida,
    );
    expect(cambio.sustituido, isTrue);
    final items = cambio.propuesta.itemsDeRol(RolPrenda.accesorio);
    expect(items.first.garmentId, 'reloj-1');
    expect(items.last.garmentId, elegida);
    expect(cambio.propuesta.roles[RolPrenda.accesorio], 'reloj-1');
    expect(cambio.propuesta.explicacion, 'Conjunto de prueba');
    expect(cambio.propuesta.semilla, 1);
  });
}
