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
  required String uid,
  String? anclaId,
}) => OutfitContext(
  uid: uid,
  fecha: DateTime(2026, 11, 22),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: prendas,
  anclaId: anclaId,
);

void main() {
  const engine = OutfitEngine();

  group('RF-317 — ancla en el motor', () {
    test('aparece exactamente una vez en TODAS las propuestas', () {
      final inventario = inventarioMotor();
      final resultado = engine.generate(
        _contexto(inventario, uid: 'u-1', anclaId: 'top-1'),
        semilla: 7,
      );

      expect(resultado.estado, EstadoGeneracion.listo);
      expect(resultado.outfits, isNotEmpty);
      for (final propuesta in resultado.outfits) {
        expect(propuesta.roles[RolPrenda.superior], 'top-1');
        expect(
          propuesta.roles.values.where((id) => id == 'top-1'),
          hasLength(1),
        );
        expect(
          propuesta.roles.values.toSet(),
          hasLength(propuesta.roles.length),
        );
      }
    });

    test('el ancla se inyecta también en un rol opcional sin incluirlo', () {
      final inventario = <Garment>[
        ...inventarioMotor(),
        prendaMotor('chaqueta-ancla', categoria: 'chaquetas'),
      ];
      final resultado = engine.generate(
        _contexto(inventario, uid: 'u-1', anclaId: 'chaqueta-ancla'),
      );

      expect(resultado.estado, EstadoGeneracion.listo);
      for (final propuesta in resultado.outfits) {
        expect(propuesta.roles[RolPrenda.chaqueta], 'chaqueta-ancla');
        expect(
          propuesta.roles.values.where((id) => id == 'chaqueta-ancla'),
          hasLength(1),
        );
      }
    });

    test('sin categoría válida: sin resultados con motivo legible', () {
      final inventario = <Garment>[
        ...inventarioMotor(),
        prendaMotor('rarito', categoria: 'sin-categoria'),
      ];
      final resultado = engine.generate(
        _contexto(inventario, uid: 'u-1', anclaId: 'rarito'),
      );

      expect(resultado.outfits, isEmpty);
      expect(resultado.estado, EstadoGeneracion.sinCoincidencias);
      expect(resultado.explicacion, contains('categoría'));
    });

    test('ancla no disponible: se niega a generar sin ella', () {
      final inventario = <Garment>[
        ...inventarioMotor(),
        prendaMotor(
          'top-lavanderia',
          categoria: 'blusas-tops',
          disponibilidad: Disponibilidad.lavanderia,
        ),
      ];
      final resultado = engine.generate(
        _contexto(inventario, uid: 'u-1', anclaId: 'top-lavanderia'),
      );

      expect(resultado.outfits, isEmpty);
      expect(resultado.estado, EstadoGeneracion.sinCoincidencias);
      expect(resultado.explicacion, mensajeAnclaNoDisponible);
    });
  });

  group('RF-319 — cambiar una sola pieza', () {
    test(
      'sustituye un rol y conserva IDs, semilla, versión, criterios y ancla',
      () {
        final inventario = inventarioMotor();
        final propuesta = engine
            .generate(_contexto(inventario, uid: 'u-1', anclaId: 'top-1'))
            .outfits
            .first;
        final originales = Map<RolPrenda, String>.from(propuesta.roles);

        final cambio = cambiarPieza(
          propuesta,
          RolPrenda.calzado,
          inventario,
          propuesta.criterios,
          'top-1',
        );

        expect(cambio.sustituido, isTrue);
        expect(cambio.aviso, mensajeCambioCorrecto);
        expect(
          cambio.propuesta.roles[RolPrenda.calzado],
          isNot(originales[RolPrenda.calzado]),
        );
        for (final entrada in originales.entries) {
          if (entrada.key == RolPrenda.calzado) {
            continue;
          }
          expect(cambio.propuesta.roles[entrada.key], entrada.value);
        }
        expect(cambio.propuesta.roles[RolPrenda.superior], 'top-1');
        expect(cambio.propuesta.id, propuesta.id);
        expect(cambio.propuesta.semilla, propuesta.semilla);
        expect(cambio.propuesta.versionReglas, propuesta.versionReglas);
        expect(cambio.propuesta.criterios, propuesta.criterios);
        expect(
          cambio.propuesta.compatibilidadClima,
          propuesta.compatibilidadClima,
        );
      },
    );

    test('sin sustituto devuelve la propuesta original y aviso legible', () {
      final inventario = <Garment>[
        prendaMotor('top', categoria: 'blusas-tops'),
        prendaMotor('pantalon', categoria: 'pantalones'),
        prendaMotor('z-unico', categoria: 'calzado', subcategoria: 'tenis'),
      ];
      final propuesta = engine
          .generate(_contexto(inventario, uid: 'u-1'))
          .outfits
          .first;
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
    });

    test('intentar cambiar el ancla queda bloqueado', () {
      final inventario = inventarioMotor();
      final propuesta = engine
          .generate(_contexto(inventario, uid: 'u-1', anclaId: 'top-1'))
          .outfits
          .first;
      final cambio = cambiarPieza(
        propuesta,
        RolPrenda.superior,
        inventario,
        propuesta.criterios,
        'top-1',
      );

      expect(cambio.sustituido, isFalse);
      expect(cambio.propuesta, same(propuesta));
      expect(cambio.aviso, mensajeAnclaNoSustituible);
    });

    test('el ancla de otra cuenta nunca entra como alternativa', () {
      final inventarioA = inventarioMotor();
      final inventarioB = inventarioMotor()
          .map((prenda) => prenda.copyWith(id: 'b-${prenda.id}'))
          .toList();
      final a = engine
          .generate(_contexto(inventarioA, uid: 'u-A', anclaId: 'top-1'))
          .outfits
          .first;
      final idsA = inventarioA.map((prenda) => prenda.id).toSet();
      final idsB = inventarioB.map((prenda) => prenda.id).toSet();
      expect(a.roles.values.every(idsA.contains), isTrue);

      final cambio = cambiarPieza(
        a,
        RolPrenda.calzado,
        inventarioB,
        a.criterios,
        'top-1',
      );
      expect(cambio.sustituido, isTrue);
      expect(idsB.contains(cambio.propuesta.roles[RolPrenda.calzado]), isTrue);
      expect(idsA.contains(cambio.propuesta.roles[RolPrenda.calzado]), isFalse);
    });
  });
}
