import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

OutfitContext _contexto(List<Garment> prendas) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  prendasElegibles: prendas,
);

List<Garment> _inventario() => <Garment>[
  prendaMotor('top-1', categoria: 'blusas-tops'),
  prendaMotor('top-2', categoria: 'blusas-tops'),
  prendaMotor('pantalon-1', categoria: 'pantalones'),
  prendaMotor('falda-1', categoria: 'faldas'),
  prendaMotor('z-tenis', categoria: 'calzado', subcategoria: 'tenis'),
  prendaMotor('z-botas', categoria: 'calzado', subcategoria: 'botas'),
];

void main() {
  const engine = OutfitEngine();

  group('TASK-153 generarOpcionesNuevas', () {
    test('no repite firmas ya vistas y cambia más de una pieza', () {
      final contexto = _contexto(_inventario());
      final inicial = engine.generate(contexto, semilla: 1).outfits.first;
      final vistos = <String>{OutfitEngine.firmaCompleta(inicial)};

      final primera = engine.generarOpcionesNuevas(
        contexto,
        semilla: 1,
        excluir: vistos,
        referencia: inicial,
      );
      expect(primera.outfits, isNotEmpty);
      final primeraOpcion = primera.outfits.first;
      expect(
        vistos.contains(OutfitEngine.firmaCompleta(primeraOpcion)),
        isFalse,
      );
      // No se queda casi igual: al menos dos roles principales cambian.
      expect(
        OutfitEngine.cambiosPrincipales(primeraOpcion, inicial),
        greaterThanOrEqualTo(2),
      );

      vistos.add(OutfitEngine.firmaCompleta(primeraOpcion));
      final segunda = engine.generarOpcionesNuevas(
        contexto,
        semilla: 1,
        excluir: vistos,
        referencia: primeraOpcion,
      );
      expect(segunda.outfits, isNotEmpty);
      expect(
        OutfitEngine.firmaCompleta(segunda.outfits.first),
        isNot(OutfitEngine.firmaCompleta(primeraOpcion)),
      );
    });

    test('conservando una prenda, todas las opciones la mantienen', () {
      final contexto = _contexto(_inventario());
      final vistos = <String>{};
      for (var intento = 0; intento < 3; intento++) {
        final resultado = engine.generarOpcionesNuevas(
          contexto,
          semilla: 1,
          prendaFijadaId: 'z-tenis',
          excluir: vistos,
        );
        expect(resultado.outfits, isNotEmpty, reason: 'intento $intento');
        final opcion = resultado.outfits.first;
        expect(opcion.roles[RolPrenda.calzado], 'z-tenis');
        vistos.add(OutfitEngine.firmaCompleta(opcion));
      }
      expect(vistos, hasLength(3), reason: 'cada uso ofrece una opción nueva');
    });

    test('se agota con un mensaje honesto y sin repetir', () {
      final contexto = _contexto(_inventario());
      final vistos = <String>{};
      var usos = 0;
      while (usos < 60) {
        final resultado = engine.generarOpcionesNuevas(
          contexto,
          semilla: 1,
          excluir: vistos,
          intentos: 2,
        );
        if (resultado.outfits.isEmpty) {
          expect(resultado.explicacion, mensajeSinCombinacionesNuevas);
          break;
        }
        for (final propuesta in resultado.outfits) {
          expect(vistos.add(OutfitEngine.firmaCompleta(propuesta)), isTrue);
        }
        usos++;
      }
      expect(usos, greaterThan(0));
    });
  });
}
