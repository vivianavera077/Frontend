import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

/// Inventario mínimo sin metadatos restrictivos: las reglas tratan los
/// metadatos vacíos como neutros, igual que en Fase B/C.
List<Garment> _base() => <Garment>[
  prendaMotor('top', categoria: 'blusas-tops'),
  prendaMotor('pantalon', categoria: 'pantalones'),
];

Garment _zapato(
  String id, {
  String subcategoria = 'tenis',
  String? clima,
  List<String> ocasiones = const <String>[],
  String disponibilidad = Disponibilidad.disponible,
  String? colorDominante,
}) => prendaMotor(
  id,
  categoria: 'calzado',
  subcategoria: subcategoria,
  clima: clima,
  ocasiones: ocasiones,
  disponibilidad: disponibilidad,
  colorDominante: colorDominante,
);

GenerationResult _generar(
  List<Garment> inventario, {
  required String ocasion,
  required String clima,
}) => const OutfitEngine().generate(
  OutfitContext(
    uid: 'u-1',
    fecha: DateTime(2026, 11, 24),
    ocasion: ocasion,
    clima: clima,
    prendasElegibles: inventario,
  ),
  semilla: 7,
);

/// Propuesta explícita para fijar la pieza actual y no depender del desempate
/// interno del generador.
OutfitProposal _propuestaExplicita({
  required String calzadoActual,
  required String ocasion,
  required String clima,
}) => OutfitProposal(
  id: 'p-task028-$ocasion-$clima',
  roles: <RolPrenda, String>{
    RolPrenda.superior: 'top',
    RolPrenda.inferior: 'pantalon',
    RolPrenda.calzado: calzadoActual,
  },
  fechaCivil: null,
  criterios: CriteriosOutfit(ocasion: ocasion, clima: clima),
  versionReglas: 1,
  semilla: 7,
  puntaje: 0,
  explicacion: '',
  compatibilidadClima: CompatibilidadClima.neutra,
);

List<String> _alternativas(
  List<Garment> inventario, {
  required String calzadoActual,
  required String ocasion,
  required String clima,
}) {
  final propuesta = _propuestaExplicita(
    calzadoActual: calzadoActual,
    ocasion: ocasion,
    clima: clima,
  );
  return alternativasCompatibles(
    propuesta,
    RolPrenda.calzado,
    inventario,
    propuesta.criterios,
    null,
  ).map((prenda) => prenda.id).toList();
}

/// Metadatos del diagnóstico TASK-027: tacones y tenis con ocasiones
/// disjuntas, sin solapamiento bajo las ocasiones canónicas.
List<Garment> _inventarioDisjunto() => <Garment>[
  ..._base(),
  _zapato('z-actual', clima: 'cálido', ocasiones: const <String>['trabajo']),
  _zapato(
    'z-tacones',
    subcategoria: 'tacones',
    clima: 'cálido',
    ocasiones: const <String>['fiesta', 'trabajo'],
  ),
  _zapato(
    'z-tenis',
    clima: 'lluvia, templado, frío, cálido',
    ocasiones: const <String>['diario', 'deporte'],
  ),
];

void main() {
  group('TASK-028 — equivalencia climática lluvioso ↔ lluvia', () {
    test('el generador acepta el metadato lluvia con el ID lluvioso', () {
      final inventario = <Garment>[
        ..._base(),
        _zapato(
          'z-lluvia',
          clima: 'Lluvia',
          ocasiones: const <String>['trabajo'],
        ),
      ];

      final resultado = _generar(
        inventario,
        ocasion: 'trabajo',
        clima: 'lluvioso',
      );

      expect(resultado.estado, EstadoGeneracion.listo);
      expect(resultado.outfits.first.roles[RolPrenda.calzado], 'z-lluvia');
    });

    test('la equivalencia no se generaliza a otros climas', () {
      final prenda = _zapato(
        'z-lluvia',
        clima: 'Lluvia',
        ocasiones: const <String>['trabajo'],
      );

      // La equivalencia es solo lluvia ↔ lluvioso: no hace que un metadato
      // de lluvia pase bajo otro clima canónico. El generador usa esta misma
      // función para puntaje/compatibilidad, no como filtro duro.
      expect(MetadataMatcher.coincideClima(prenda, 'lluvioso'), isTrue);
      expect(MetadataMatcher.coincideClima(prenda, 'calido'), isFalse);
      expect(MetadataMatcher.coincideClima(prenda, 'templado'), isFalse);
      expect(MetadataMatcher.coincideClima(prenda, 'frio'), isFalse);
    });

    test('selector y cambiarPieza usan la misma regla del generador', () {
      final inventario = <Garment>[
        ..._base(),
        _zapato(
          'z-actual',
          clima: 'lluvia',
          ocasiones: const <String>['trabajo'],
        ),
        _zapato(
          'z-alt',
          clima: 'Lluvia, Templado',
          ocasiones: const <String>['trabajo'],
        ),
        _zapato('z-frio', clima: 'frio', ocasiones: const <String>['trabajo']),
      ];
      final propuesta = _propuestaExplicita(
        calzadoActual: 'z-actual',
        ocasion: 'trabajo',
        clima: 'lluvioso',
      );

      final alternativas = alternativasCompatibles(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        null,
      );
      expect(alternativas.map((prenda) => prenda.id), <String>['z-alt']);

      final cambio = cambiarPieza(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        null,
      );
      expect(cambio.sustituido, isTrue);
      expect(cambio.propuesta.roles[RolPrenda.calzado], 'z-alt');
      expect(cambio.propuesta.roles[RolPrenda.superior], 'top');
    });
  });

  group(
    'TASK-028 — calzado: criterios cumplidos frente a metadatos disjuntos',
    () {
      test(
        'dos pares que cumplen los criterios aparecen como alternativas',
        () {
          final inventario = <Garment>[
            ..._base(),
            _zapato(
              'z-actual',
              clima: 'lluvia',
              ocasiones: const <String>['trabajo'],
            ),
            _zapato(
              'z-tenis-1',
              clima: 'lluvia',
              ocasiones: const <String>['trabajo'],
            ),
            _zapato(
              'z-tenis-2',
              clima: 'Lluvia, templado',
              ocasiones: const <String>['trabajo'],
            ),
          ];

          final ids = _alternativas(
            inventario,
            calzadoActual: 'z-actual',
            ocasion: 'trabajo',
            clima: 'lluvioso',
          );

          expect(ids, hasLength(2));
          expect(ids.toSet(), <String>{'z-tenis-1', 'z-tenis-2'});
        },
      );

      test('con metadatos reales disjuntos, como máximo un par', () {
        final inventario = _inventarioDisjunto();
        // `diario` y `deporte` son metadatos históricos, no IDs canónicos del
        // asistente: solo `trabajo`/`fiesta` alinean con los tacones. El tenis
        // no entra bajo ninguna ocasión canónica sin cambiar metadatos.
        for (final caso in <List<String>>[
          <String>['trabajo', 'calido'],
          <String>['fiesta', 'calido'],
        ]) {
          final ids = _alternativas(
            inventario,
            calzadoActual: 'z-actual',
            ocasion: caso[0],
            clima: caso[1],
          );
          expect(ids, hasLength(1), reason: caso.join('/'));
        }
      });

      test('ningún par cumple: universidad no se asimila a diario', () {
        final inventario = _inventarioDisjunto();

        for (final caso in <List<String>>[
          <String>['cita', 'calido'],
          <String>['trabajo', 'frio'],
          <String>['universidad', 'lluvioso'],
        ]) {
          final ids = _alternativas(
            inventario,
            calzadoActual: 'z-actual',
            ocasion: caso[0],
            clima: caso[1],
          );
          expect(ids, isEmpty, reason: caso.join('/'));
        }
      });
    },
  );

  group('TASK-028 — reglas duras intactas con la equivalencia activa', () {
    test('disponibilidad y preferencia de calzado no se relajan', () {
      final inventario = <Garment>[
        ..._base(),
        _zapato(
          'z-actual',
          clima: 'lluvia',
          ocasiones: const <String>['trabajo'],
        ),
        _zapato(
          'z-lavanderia',
          clima: 'lluvia',
          ocasiones: const <String>['trabajo'],
          disponibilidad: Disponibilidad.lavanderia,
        ),
        _zapato(
          'z-prestada',
          clima: 'lluvia',
          ocasiones: const <String>['trabajo'],
          disponibilidad: Disponibilidad.prestada,
        ),
        _zapato(
          'z-botas',
          subcategoria: 'botas',
          clima: 'lluvia',
          ocasiones: const <String>['trabajo'],
        ),
      ];

      final ids = _alternativas(
        inventario,
        calzadoActual: 'z-actual',
        ocasion: 'trabajo',
        clima: 'lluvioso',
      );
      expect(ids, contains('z-botas'));
      expect(ids, isNot(contains('z-actual')));
      expect(ids, isNot(contains('z-lavanderia')));
      expect(ids, isNot(contains('z-prestada')));

      final propuesta = _propuestaExplicita(
        calzadoActual: 'z-actual',
        ocasion: 'trabajo',
        clima: 'lluvioso',
      );
      final conPreferencia = CriteriosOutfit(
        ocasion: 'trabajo',
        clima: 'lluvioso',
        calzadoSolicitado: 'tenis',
      );
      expect(
        alternativasCompatibles(
          propuesta,
          RolPrenda.calzado,
          inventario,
          conPreferencia,
          null,
        ),
        isEmpty,
      );
    });

    test('el choque de color sigue rechazando prendas', () {
      final inventario = <Garment>[
        prendaMotor('top', categoria: 'blusas-tops', colorDominante: 'rosa'),
        prendaMotor('pantalon', categoria: 'pantalones'),
        _zapato(
          'z-actual',
          clima: 'lluvia',
          ocasiones: const <String>['trabajo'],
        ),
        _zapato(
          'z-rojo',
          clima: 'lluvia',
          ocasiones: const <String>['trabajo'],
          colorDominante: 'rojo',
        ),
        _zapato(
          'z-neutro',
          clima: 'lluvia',
          ocasiones: const <String>['trabajo'],
        ),
      ];

      final ids = _alternativas(
        inventario,
        calzadoActual: 'z-actual',
        ocasion: 'trabajo',
        clima: 'lluvioso',
      );

      expect(ids, contains('z-neutro'));
      expect(ids, isNot(contains('z-rojo')));
    });

    test('un ID ajeno y el ancla siguen bloqueando la sustitución', () {
      final inventario = <Garment>[
        ..._base(),
        _zapato(
          'z-actual',
          clima: 'lluvia',
          ocasiones: const <String>['trabajo'],
        ),
        _zapato(
          'z-valida',
          clima: 'lluvia',
          ocasiones: const <String>['trabajo'],
        ),
      ];
      final propuesta = _propuestaExplicita(
        calzadoActual: 'z-actual',
        ocasion: 'trabajo',
        clima: 'lluvioso',
      );

      final ajeno = cambiarPieza(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        null,
        prendaIdForzada: 'no-existe',
      );
      expect(ajeno.sustituido, isFalse);
      expect(ajeno.propuesta, same(propuesta));

      final anclada = cambiarPieza(
        propuesta,
        RolPrenda.superior,
        inventario,
        propuesta.criterios,
        'top',
        prendaIdForzada: 'z-valida',
      );
      expect(anclada.sustituido, isFalse);
      expect(anclada.propuesta, same(propuesta));
    });
  });
}
