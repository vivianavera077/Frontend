import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

OutfitContext _contexto(
  List<Garment> prendas, {
  bool? incluirChaqueta,
}) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  prendasElegibles: prendas,
  incluirChaqueta: incluirChaqueta,
);

void main() {
  const engine = OutfitEngine();

  group('TASK-146 vestido', () {
    test('el vestido nunca se mezcla con blusa/top ni short/pantalón', () {
      // Inventario mínimo: una combinación por estructura, sin capas que
      // desplacen el vestido fuera del top de propuestas.
      final resultado = engine.generate(
        _contexto(<Garment>[
          prendaMotor('top-1', categoria: 'blusas-tops'),
          prendaMotor('pantalon-1', categoria: 'pantalones'),
          prendaMotor('short-1', categoria: 'shorts'),
          prendaMotor('vestido-1', categoria: 'vestidos'),
          prendaMotor('z-tenis', categoria: 'calzado', subcategoria: 'tenis'),
        ]),
      );
      expect(resultado.estado, EstadoGeneracion.listo);

      final conVestido = resultado.outfits
          .where((propuesta) => propuesta.roles.containsKey(RolPrenda.vestido))
          .toList();
      expect(conVestido, isNotEmpty);
      for (final propuesta in conVestido) {
        expect(propuesta.roles.containsKey(RolPrenda.superior), isFalse);
        expect(propuesta.roles.containsKey(RolPrenda.inferior), isFalse);
      }
    });

    test('genera outfits con vestido aunque no haya blusa/top', () {
      // Antes la comprobación de esenciales del armario exigía «parte
      // superior» y bloqueaba un armario con vestido y calzado.
      final resultado = engine.generate(
        _contexto(<Garment>[
          prendaMotor('vestido-1', categoria: 'vestidos'),
          prendaMotor('z-tenis', categoria: 'calzado', subcategoria: 'tenis'),
        ]),
      );

      expect(resultado.estado, EstadoGeneracion.listo);
      expect(resultado.outfits, isNotEmpty);
      expect(
        resultado.outfits.every(
          (propuesta) => propuesta.roles.containsKey(RolPrenda.vestido),
        ),
        isTrue,
      );
    });

    test('la validación rechaza vestido mezclado con blusa o inferior', () {
      final inventario = <Garment>[
        prendaMotor('vestido-1', categoria: 'vestidos'),
        prendaMotor('top-1', categoria: 'blusas-tops'),
        prendaMotor('z-tenis', categoria: 'calzado', subcategoria: 'tenis'),
      ];
      final resultado = validarRecomendacionParaUsar(
        idsRecomendados: <String>['vestido-1', 'top-1', 'z-tenis'],
        inventario: inventario,
        criterios: const CriteriosOutfit(),
        anclaId: null,
        rolesActuales: const <RolPrenda, String>{},
      );

      expect(resultado.resultado, ResultadoUsarRecomendacion.incompleta);
    });
  });

  group('TASK-146 chaqueta con vestido', () {
    bool tieneChaqueta(String? subcategoriaVestido) {
      final resultado = engine.generate(
        _contexto(
          <Garment>[
            prendaMotor(
              'vestido-1',
              categoria: 'vestidos',
              subcategoria: subcategoriaVestido,
            ),
            prendaMotor('chaqueta-1', categoria: 'chaquetas'),
            prendaMotor('z-tenis', categoria: 'calzado', subcategoria: 'tenis'),
          ],
          incluirChaqueta: true,
        ),
      );
      expect(resultado.estado, EstadoGeneracion.listo);
      return resultado.outfits.any(
        (propuesta) => propuesta.roles.containsKey(RolPrenda.chaqueta),
      );
    }

    test('manga corta o larga no propone chaqueta', () {
      expect(tieneChaqueta('manga larga'), isFalse);
      expect(tieneChaqueta('manga corta'), isFalse);
    });

    test('sin mangas o con tiras sí permite chaqueta', () {
      expect(tieneChaqueta('sin mangas'), isTrue);
      expect(tieneChaqueta('con tiras'), isTrue);
    });

    test('sin metadato de manga no se inventa y se conserva la regla', () {
      expect(tieneChaqueta(null), isTrue);
    });
  });

  group('TASK-146 prenda cambiada manualmente', () {
    test('se conserva en todas las propuestas para cada categoría', () {
      final contexto = _contexto(inventarioMotor());
      final casos = <(String, RolPrenda)>[
        ('top-1', RolPrenda.superior),
        ('pantalon-1', RolPrenda.inferior),
        ('z-tenis', RolPrenda.calzado),
        ('vestido-1', RolPrenda.vestido),
        ('chaqueta-1', RolPrenda.chaqueta),
      ];

      for (final (id, rol) in casos) {
        final resultado = engine.generarConservando(
          contexto,
          prendaFijadaId: id,
        );
        expect(resultado.estado, EstadoGeneracion.listo, reason: id);
        expect(resultado.outfits, isNotEmpty, reason: id);
        for (final propuesta in resultado.outfits) {
          expect(propuesta.roles[rol], id, reason: '$id en ${propuesta.id}');
        }
      }
    });

    test('un vestido fijado excluye blusa y short/pantalón', () {
      final resultado = engine.generarConservando(
        _contexto(inventarioMotor()),
        prendaFijadaId: 'vestido-1',
      );

      expect(resultado.outfits, isNotEmpty);
      for (final propuesta in resultado.outfits) {
        expect(propuesta.roles[RolPrenda.vestido], 'vestido-1');
        expect(propuesta.roles.containsKey(RolPrenda.superior), isFalse);
        expect(propuesta.roles.containsKey(RolPrenda.inferior), isFalse);
      }
    });

    test('sin prenda fijada el resultado es el mismo que generate', () {
      final contexto = _contexto(inventarioMotor());
      expect(
        engine.generarConservando(contexto, prendaFijadaId: ''),
        engine.generate(contexto),
      );
    });
  });
}
