import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

/// TASK-025/Fase C: cobertura de la función PURA de validación de P19.
/// Ninguna prueba consulta red, BD, Storage ni reloj.

const _criterios = CriteriosOutfit(
  ocasion: 'universidad',
  clima: 'templado',
  calzadoSolicitado: 'tenis',
  estilo: 'casual',
);

List<Garment> _inventario() => <Garment>[
  prendaMotor('top', categoria: 'blusas-tops', estilo: 'casual'),
  prendaMotor('pantalon', categoria: 'pantalones', estilo: 'casual'),
  prendaMotor(
    'z-tenis',
    categoria: 'calzado',
    subcategoria: 'tenis',
    estilo: 'casual',
  ),
  prendaMotor(
    'z-tenis-2',
    categoria: 'calzado',
    subcategoria: 'tenis',
    estilo: 'casual',
  ),
  prendaMotor(
    'z-tacones',
    categoria: 'calzado',
    subcategoria: 'tacones',
    estilo: 'casual',
  ),
  prendaMotor('top-2', categoria: 'blusas-tops', estilo: 'casual'),
];

Map<RolPrenda, String> _rolesActuales() => const <RolPrenda, String>{
  RolPrenda.superior: 'top',
  RolPrenda.inferior: 'pantalon',
  RolPrenda.calzado: 'z-tenis',
};

ValidacionRecomendacion _validar(
  List<String> ids, {
  List<Garment>? inventario,
}) => validarRecomendacionParaUsar(
  idsRecomendados: ids,
  inventario: inventario ?? _inventario(),
  criterios: _criterios,
  anclaId: 'top',
  rolesActuales: _rolesActuales(),
);

void main() {
  group('TASK-025/Fase C — validación pura de «Usar este outfit»', () {
    test('propuesta completa y válida devuelve los roles aplicables', () {
      final resultado = _validar(<String>['top', 'pantalon', 'z-tenis-2']);

      expect(resultado.resultado, ResultadoUsarRecomendacion.aplicable);
      expect(resultado.esAplicable, isTrue);
      expect(resultado.roles[RolPrenda.superior], 'top');
      expect(resultado.roles[RolPrenda.inferior], 'pantalon');
      expect(resultado.roles[RolPrenda.calzado], 'z-tenis-2');
      expect(resultado.roles.length, 3);
    });

    test('IDs idénticos a los del outfit principal no aplican nada', () {
      final resultado = _validar(<String>['z-tenis', 'top', 'pantalon']);

      expect(resultado.resultado, ResultadoUsarRecomendacion.yaAplicada);
      expect(resultado.roles, isEmpty);
      expect(resultado.esAplicable, isFalse);
    });

    test(
      'ancla ausente de la sugerencia se rechaza sin aplicación parcial',
      () {
        final resultado = _validar(<String>['top-2', 'pantalon', 'z-tenis-2']);

        expect(
          resultado.resultado,
          ResultadoUsarRecomendacion.anclaIncompatible,
        );
        expect(resultado.roles, isEmpty);
      },
    );

    test('prenda dada de baja se rechaza y no se aplica nada', () {
      final inventario = _inventario()
          .map(
            (prenda) => prenda.id == 'pantalon'
                ? prenda.copyWith(disponibilidad: Disponibilidad.lavanderia)
                : prenda,
          )
          .toList(growable: false);

      final resultado = _validar(<String>[
        'top',
        'pantalon',
        'z-tenis-2',
      ], inventario: inventario);

      expect(
        resultado.resultado,
        ResultadoUsarRecomendacion.prendaNoDisponible,
      );
      expect(resultado.roles, isEmpty);
    });

    test('ancla inactiva se rechaza antes de aplicar cualquier pieza', () {
      final inventario = _inventario()
          .map(
            (prenda) =>
                prenda.id == 'top' ? prenda.copyWith(activa: false) : prenda,
          )
          .toList(growable: false);

      final resultado = _validar(<String>[
        'top',
        'pantalon',
        'z-tenis-2',
      ], inventario: inventario);

      expect(
        resultado.resultado,
        ResultadoUsarRecomendacion.prendaNoDisponible,
      );
    });

    test('propuesta incompleta (sin calzado) se rechaza', () {
      final resultado = _validar(<String>['top', 'pantalon']);

      expect(resultado.resultado, ResultadoUsarRecomendacion.incompleta);
      expect(resultado.roles, isEmpty);
    });

    test('ID ajeno al inventario de la sesión se rechaza', () {
      final resultado = _validar(<String>[
        'top',
        'pantalon',
        'z-tenis-2',
        'prenda-de-otra-cuenta',
      ]);

      expect(resultado.resultado, ResultadoUsarRecomendacion.incompleta);
    });

    test('IDs repetidos no ocupan dos roles', () {
      final resultado = _validar(<String>['top', 'pantalon', 'pantalon']);

      expect(resultado.resultado, ResultadoUsarRecomendacion.incompleta);
    });

    test('calzado que contradice la preferencia se rechaza con regla dura', () {
      final resultado = _validar(<String>['top', 'pantalon', 'z-tacones']);

      expect(resultado.resultado, ResultadoUsarRecomendacion.incompleta);
    });

    test('no muta el inventario ni los roles de entrada', () {
      final inventario = _inventario();
      final roles = _rolesActuales();
      final ids = <String>['top', 'pantalon', 'z-tenis-2'];
      final antes = inventario.map((p) => p.id).toList();

      final primero = validarRecomendacionParaUsar(
        idsRecomendados: ids,
        inventario: inventario,
        criterios: _criterios,
        anclaId: 'top',
        rolesActuales: roles,
      );
      final segundo = validarRecomendacionParaUsar(
        idsRecomendados: ids,
        inventario: inventario,
        criterios: _criterios,
        anclaId: 'top',
        rolesActuales: roles,
      );

      expect(primero.roles, segundo.roles);
      expect(inventario.map((p) => p.id), antes);
      expect(roles, _rolesActuales());
      expect(ids, <String>['top', 'pantalon', 'z-tenis-2']);
    });

    test('funciona sin ancla cuando la selección no la define', () {
      final resultado = validarRecomendacionParaUsar(
        idsRecomendados: <String>['top', 'pantalon', 'z-tenis-2'],
        inventario: _inventario(),
        criterios: _criterios,
        anclaId: null,
        rolesActuales: const <RolPrenda, String>{},
      );

      expect(resultado.resultado, ResultadoUsarRecomendacion.aplicable);
      expect(resultado.roles[RolPrenda.superior], 'top');
    });

    test('no depende del contexto de generación ni de OutfitProposal', () {
      final contexto = OutfitContext(
        uid: 'u-1',
        fecha: DateTime(2026, 11, 24),
        prendasElegibles: _inventario(),
        anclaId: 'top',
      );
      expect(contexto.uid, 'u-1');
      final resultado = _validar(<String>['top', 'pantalon', 'z-tenis-2']);
      expect(resultado.resultado, ResultadoUsarRecomendacion.aplicable);
    });
  });
}
