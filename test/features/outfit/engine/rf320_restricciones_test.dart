import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

OutfitContext _contexto(
  List<Garment> prendas, {
  String? anclaId,
  String ocasion = 'universidad',
  String clima = 'templado',
  String? tipoCalzado,
}) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  ocasion: ocasion,
  clima: clima,
  prendasElegibles: prendas,
  anclaId: anclaId,
  tipoCalzado: tipoCalzado,
);

List<Garment> _base({List<Garment> calzadoExtra = const <Garment>[]}) =>
    <Garment>[
      prendaMotor('top', categoria: 'blusas-tops'),
      prendaMotor('pantalon', categoria: 'pantalones'),
      prendaMotor('z-tenis', categoria: 'calzado', subcategoria: 'tenis'),
      ...calzadoExtra,
    ];

OutfitProposal _propuesta(
  List<Garment> inventario, {
  String? anclaId,
  String ocasion = 'universidad',
  String clima = 'templado',
  String? tipoCalzado,
}) {
  final resultado = const OutfitEngine().generate(
    _contexto(
      inventario,
      anclaId: anclaId,
      ocasion: ocasion,
      clima: clima,
      tipoCalzado: tipoCalzado,
    ),
    semilla: 7,
  );
  expect(resultado.estado, EstadoGeneracion.listo);
  return resultado.outfits.first;
}

void main() {
  group('RF-320 — cambiarPieza revalúa las restricciones obligatorias', () {
    test('éxito: solo cambia la pieza elegida, conserva ancla y da motivo', () {
      final inventario = _base(
        calzadoExtra: <Garment>[
          prendaMotor('z-tenis-2', categoria: 'calzado', subcategoria: 'tenis'),
        ],
      );
      final propuesta = _propuesta(inventario, anclaId: 'top');
      final originales = Map<RolPrenda, String>.from(propuesta.roles);

      final cambio = cambiarPieza(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        'top',
      );

      expect(cambio.sustituido, isTrue);
      expect(cambio.motivo, motivoCambioCorrecto);
      expect(cambio.motivo, contains('Ancla conservada'));
      for (final entrada in originales.entries) {
        if (entrada.key == RolPrenda.calzado) {
          expect(cambio.propuesta.roles[entrada.key], isNot(entrada.value));
        } else {
          expect(cambio.propuesta.roles[entrada.key], entrada.value);
        }
      }
      expect(cambio.propuesta.roles[RolPrenda.superior], 'top');
      expect(cambio.propuesta.id, propuesta.id);
      expect(cambio.propuesta.semilla, propuesta.semilla);
    });

    test('sin sustituto: propuesta original, aviso y motivo en español', () {
      final inventario = _base();
      final propuesta = _propuesta(inventario);

      final cambio = cambiarPieza(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        null,
      );

      expect(cambio.sustituido, isFalse);
      expect(cambio.propuesta, same(propuesta));
      expect(cambio.aviso, mensajeSinSustituto);
      expect(cambio.motivo, motivoSinSustituto);
    });

    test('rechaza alternativa con clima incompatible con la selección', () {
      final inventario = _base(
        calzadoExtra: <Garment>[
          prendaMotor(
            'z-frio',
            categoria: 'calzado',
            subcategoria: 'tenis',
            clima: 'frio',
          ),
        ],
      );
      final propuesta = _propuesta(inventario);

      final cambio = cambiarPieza(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        null,
      );

      expect(cambio.sustituido, isFalse);
      expect(cambio.propuesta, same(propuesta));
      expect(cambio.motivo, motivoSinSustituto);
    });

    test('rechaza alternativa con ocasión incompatible', () {
      final inventario = _base(
        calzadoExtra: <Garment>[
          prendaMotor(
            'z-trabajo',
            categoria: 'calzado',
            subcategoria: 'tenis',
            ocasiones: const <String>['trabajo'],
          ),
        ],
      );
      final propuesta = _propuesta(inventario);

      final cambio = cambiarPieza(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        null,
      );

      expect(cambio.sustituido, isFalse);
      expect(cambio.motivo, motivoSinSustituto);
    });

    test('rechaza alternativa con estilo que choca con la ocasión', () {
      final inventario = _base(
        calzadoExtra: <Garment>[
          prendaMotor(
            'z-deportivo',
            categoria: 'calzado',
            subcategoria: 'tenis',
            estilo: 'deportivo',
          ),
        ],
      );
      final propuesta = _propuesta(inventario, ocasion: 'evento_formal');

      final cambio = cambiarPieza(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        null,
      );

      expect(cambio.sustituido, isFalse);
      expect(cambio.motivo, motivoSinSustituto);
    });

    test('rechaza alternativa con color que choca con otra pieza', () {
      final inventario = <Garment>[
        prendaMotor(
          'top-rosa',
          categoria: 'blusas-tops',
          colorDominante: 'rosa',
        ),
        ..._base().skip(1),
        prendaMotor(
          'z-rojo',
          categoria: 'calzado',
          subcategoria: 'tenis',
          colorDominante: 'rojo',
        ),
      ];
      final propuesta = _propuesta(inventario);

      final cambio = cambiarPieza(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        null,
      );

      expect(cambio.sustituido, isFalse);
      expect(cambio.motivo, motivoSinSustituto);
    });

    test('respeta la preferencia obligatoria de calzado', () {
      final inventario = _base(
        calzadoExtra: <Garment>[
          prendaMotor('z-botas', categoria: 'calzado', subcategoria: 'botas'),
        ],
      );
      final propuesta = _propuesta(inventario, tipoCalzado: 'tenis');
      expect(propuesta.criterios.calzadoSolicitado, 'tenis');

      final cambio = cambiarPieza(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        null,
      );

      expect(cambio.sustituido, isFalse);
      expect(cambio.motivo, motivoSinSustituto);
    });

    test(
      'ancla no disponible bloquea la sustitución sin tocar la propuesta',
      () {
        final inventario = _base();
        final propuesta = _propuesta(inventario, anclaId: 'top');
        final conAnclaInutilizable = <Garment>[
          for (final prenda in inventario)
            prenda.id == 'top'
                ? prenda.copyWith(disponibilidad: Disponibilidad.lavanderia)
                : prenda,
        ];

        final cambio = cambiarPieza(
          propuesta,
          RolPrenda.calzado,
          conAnclaInutilizable,
          propuesta.criterios,
          'top',
        );

        expect(cambio.sustituido, isFalse);
        expect(cambio.propuesta, same(propuesta));
        expect(cambio.motivo, motivoAnclaNoDisponible);
      },
    );

    test('el ancla sigue sin poder sustituirse', () {
      final inventario = _base(
        calzadoExtra: <Garment>[prendaMotor('top-2', categoria: 'blusas-tops')],
      );
      final propuesta = _propuesta(inventario, anclaId: 'top');

      final cambio = cambiarPieza(
        propuesta,
        RolPrenda.superior,
        inventario,
        propuesta.criterios,
        'top',
      );

      expect(cambio.sustituido, isFalse);
      expect(cambio.propuesta, same(propuesta));
      expect(cambio.aviso, mensajeAnclaNoSustituible);
    });
  });
}
