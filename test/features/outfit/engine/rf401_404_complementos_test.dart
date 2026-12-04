import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

List<Garment> _base({
  String? clima = 'templado',
  List<String> ocasiones = const <String>['universidad'],
  String? estilo = 'casual',
  String color = 'blanco',
}) => <Garment>[
  prendaMotor(
    'top',
    categoria: 'blusas-tops',
    clima: clima,
    ocasiones: ocasiones,
    estilo: estilo,
    color: color,
  ),
  prendaMotor(
    'pantalon',
    categoria: 'pantalones',
    clima: clima,
    estilo: estilo,
    color: 'negro',
  ),
  prendaMotor(
    'z',
    categoria: 'calzado',
    subcategoria: 'tenis',
    clima: clima,
    estilo: estilo,
    color: 'gris',
  ),
];

OutfitContext _contexto({
  required List<Garment> base,
  List<Garment> accesorios = const <Garment>[],
  List<Garment> carteras = const <Garment>[],
  bool incluirAccesorios = false,
  bool incluirCartera = false,
  String? tipoCartera,
  String? ocasion = 'universidad',
  String? clima = 'templado',
  String? anclaId,
}) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 26),
  ocasion: ocasion,
  clima: clima,
  prendasElegibles: base,
  anclaId: anclaId,
  incluirAccesorios: incluirAccesorios,
  incluirCartera: incluirCartera,
  tipoCartera: tipoCartera,
  accesoriosElegibles: accesorios,
  carterasElegibles: carteras,
);

void main() {
  const engine = OutfitEngine();

  test('RF-401/403: switches apagados no seleccionan complementos', () {
    final resultado = engine.generate(
      _contexto(
        base: _base(),
        accesorios: <Garment>[prendaMotor('ac-1', categoria: 'accesorios')],
        carteras: <Garment>[
          prendaMotor('ca-1', categoria: 'carteras', subcategoria: 'bolso'),
        ],
      ),
    );

    expect(resultado.estado, EstadoGeneracion.listo);
    for (final propuesta in resultado.outfits) {
      expect(propuesta.roles.containsKey(RolPrenda.accesorio), isFalse);
      expect(propuesta.roles.containsKey(RolPrenda.cartera), isFalse);
    }
  });

  test('RF-403: los switches son independientes', () {
    final accesorios = <Garment>[prendaMotor('ac-1', categoria: 'accesorios')];
    final carteras = <Garment>[
      prendaMotor('ca-1', categoria: 'carteras', subcategoria: 'bolso'),
    ];

    final soloAccesorio = engine.generate(
      _contexto(
        base: _base(),
        accesorios: accesorios,
        carteras: carteras,
        incluirAccesorios: true,
      ),
    );
    final solaCartera = engine.generate(
      _contexto(
        base: _base(),
        accesorios: accesorios,
        carteras: carteras,
        incluirCartera: true,
      ),
    );

    for (final propuesta in soloAccesorio.outfits) {
      expect(propuesta.roles[RolPrenda.accesorio], 'ac-1');
      expect(propuesta.roles.containsKey(RolPrenda.cartera), isFalse);
    }
    for (final propuesta in solaCartera.outfits) {
      expect(propuesta.roles[RolPrenda.cartera], 'ca-1');
      expect(propuesta.roles.containsKey(RolPrenda.accesorio), isFalse);
    }
  });

  test('RF-401: solo IDs propios activos y disponibles', () {
    final resultado = engine.generate(
      _contexto(
        base: _base(),
        incluirAccesorios: true,
        incluirCartera: true,
        accesorios: <Garment>[
          prendaMotor('ac-baja', categoria: 'accesorios', activa: false),
          prendaMotor(
            'ac-lavanderia',
            categoria: 'accesorios',
            disponibilidad: Disponibilidad.lavanderia,
          ),
          prendaMotor('ac-ok', categoria: 'accesorios'),
        ],
        carteras: <Garment>[
          prendaMotor('ca-baja', categoria: 'carteras', activa: false),
          prendaMotor('ca-ok', categoria: 'carteras', subcategoria: 'bolso'),
        ],
      ),
    );

    final usados = resultado.outfits.expand((p) => p.roles.values).toSet();
    expect(usados, contains('ac-ok'));
    expect(usados, contains('ca-ok'));
    expect(usados, isNot(contains('ac-baja')));
    expect(usados, isNot(contains('ac-lavanderia')));
    expect(usados, isNot(contains('ca-baja')));
  });

  test('RF-402: clima y ocasión se aplican al accesorio', () {
    final resultado = engine.generate(
      _contexto(
        base: _base(),
        incluirAccesorios: true,
        accesorios: <Garment>[
          prendaMotor('ac-frio', categoria: 'accesorios', clima: 'frio'),
          prendaMotor(
            'ac-otra-ocasion',
            categoria: 'accesorios',
            ocasiones: const <String>['cita'],
          ),
          prendaMotor(
            'ac-ok',
            categoria: 'accesorios',
            clima: 'templado',
            ocasiones: const <String>['universidad'],
          ),
        ],
      ),
    );

    for (final propuesta in resultado.outfits) {
      expect(propuesta.roles[RolPrenda.accesorio], 'ac-ok');
    }
  });

  test('RF-402: formalidad derivada de ocasión/estilo rechaza el choque', () {
    // Sin la regla dura, 'ac-clash' ganaría por coincidir con la ocasión
    // (+3) pese al estilo deportivo en un evento formal (-2).
    final resultado = engine.generate(
      _contexto(
        base: _base(
          ocasiones: const <String>['evento_formal'],
          estilo: 'formal',
        ),
        ocasion: 'evento_formal',
        incluirAccesorios: true,
        accesorios: <Garment>[
          prendaMotor(
            'ac-clash',
            categoria: 'accesorios',
            estilo: 'deportivo',
            ocasiones: const <String>['evento_formal'],
          ),
          prendaMotor('ac-neutro', categoria: 'accesorios'),
        ],
      ),
    );

    expect(resultado.estado, EstadoGeneracion.listo);
    for (final propuesta in resultado.outfits) {
      expect(propuesta.roles[RolPrenda.accesorio], 'ac-neutro');
    }
  });

  test('RF-402: color_dominante rechaza el choque declarado', () {
    final resultado = engine.generate(
      _contexto(
        base: _base(color: 'rojo'),
        incluirAccesorios: true,
        accesorios: <Garment>[
          prendaMotor(
            'ac-choque',
            categoria: 'accesorios',
            colorDominante: 'rosa',
          ),
          prendaMotor('ac-neutro', categoria: 'accesorios', color: 'blanco'),
        ],
      ),
    );

    for (final propuesta in resultado.outfits) {
      expect(propuesta.roles[RolPrenda.accesorio], 'ac-neutro');
    }
  });

  test('RF-402: tipoCartera filtra por subcategoria real', () {
    final resultado = engine.generate(
      _contexto(
        base: _base(),
        incluirCartera: true,
        tipoCartera: 'bolso',
        carteras: <Garment>[
          prendaMotor('ca-bolso', categoria: 'carteras', subcategoria: 'Bolso'),
          prendaMotor(
            'ca-mochila',
            categoria: 'carteras',
            subcategoria: 'Mochila',
          ),
        ],
      ),
    );

    for (final propuesta in resultado.outfits) {
      expect(propuesta.roles[RolPrenda.cartera], 'ca-bolso');
    }
    final sinTipo = engine.generate(
      _contexto(
        base: _base(),
        incluirCartera: true,
        tipoCartera: 'mochila',
        carteras: <Garment>[
          prendaMotor('ca-bolso', categoria: 'carteras', subcategoria: 'Bolso'),
        ],
      ),
    );
    for (final propuesta in sinTipo.outfits) {
      expect(propuesta.roles.containsKey(RolPrenda.cartera), isFalse);
    }
  });

  test('RF-404: tope 1 accesorio + 1 cartera, sin duplicados', () {
    final resultado = engine.generate(
      _contexto(
        base: _base(),
        incluirAccesorios: true,
        incluirCartera: true,
        accesorios: <Garment>[
          for (var i = 1; i <= 3; i++)
            prendaMotor('ac-$i', categoria: 'accesorios'),
        ],
        carteras: <Garment>[
          for (var i = 1; i <= 3; i++)
            prendaMotor('ca-$i', categoria: 'carteras', subcategoria: 'bolso'),
        ],
      ),
    );

    expect(resultado.outfits, isNotEmpty);
    for (final propuesta in resultado.outfits) {
      expect(propuesta.roles[RolPrenda.accesorio], isNotNull);
      expect(propuesta.roles[RolPrenda.cartera], isNotNull);
      expect(propuesta.roles.values.toSet().length, propuesta.roles.length);
    }
  });

  test('RF-404: el ancla complemento se conserva y no se duplica', () {
    // P18 envía TODAS las elegibles en `prendasElegibles` y además copia las
    // de cada rol opcional; el ancla se resuelve en la primera lista.
    final complementos = <Garment>[
      prendaMotor('ac-ancla', categoria: 'accesorios'),
      prendaMotor('ac-otro', categoria: 'accesorios'),
    ];
    final resultado = engine.generate(
      _contexto(
        base: <Garment>[..._base(), ...complementos],
        incluirAccesorios: true,
        anclaId: 'ac-ancla',
        accesorios: complementos,
      ),
    );

    expect(resultado.estado, EstadoGeneracion.listo);
    for (final propuesta in resultado.outfits) {
      expect(propuesta.roles[RolPrenda.accesorio], 'ac-ancla');
      expect(propuesta.roles.values.contains('ac-otro'), isFalse);
    }
  });

  test('RF-402: explicación breve sin nombres ni IDs de complemento', () {
    final resultado = engine.generate(
      _contexto(
        base: _base(),
        incluirAccesorios: true,
        incluirCartera: true,
        accesorios: <Garment>[prendaMotor('ac-unico', categoria: 'accesorios')],
        carteras: <Garment>[
          prendaMotor('ca-unica', categoria: 'carteras', subcategoria: 'bolso'),
        ],
      ),
    );

    for (final propuesta in resultado.outfits) {
      expect(propuesta.explicacion, contains('Complementos de tu armario'));
      expect(propuesta.explicacion, isNot(contains('ac-unico')));
      expect(propuesta.explicacion, isNot(contains('ca-unica')));
    }
  });
}
