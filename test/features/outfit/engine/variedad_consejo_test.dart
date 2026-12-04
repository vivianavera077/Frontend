import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/engine/consejo_maquillaje.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

OutfitContext _contexto(List<Garment> prendas, {String? tipoCalzado}) =>
    OutfitContext(
      uid: 'u-1',
      fecha: DateTime(2026, 11, 22),
      ocasion: 'universidad',
      clima: 'templado',
      prendasElegibles: prendas,
      tipoCalzado: tipoCalzado,
    );

void main() {
  const engine = OutfitEngine();

  group('RF-311 variedad sin tocar reglas duras', () {
    test(
      'la firma ignora piezas opcionales y detecta otra prenda principal',
      () {
        final base = <RolPrenda, String>{
          RolPrenda.superior: 'top',
          RolPrenda.inferior: 'pantalon',
          RolPrenda.calzado: 'z',
        };
        final conAccesorio = <RolPrenda, String>{
          ...base,
          RolPrenda.accesorio: 'accesorio',
        };
        final otraInferior = <RolPrenda, String>{
          ...base,
          RolPrenda.inferior: 'falda',
        };
        final vestido = <RolPrenda, String>{
          RolPrenda.vestido: 'vestido',
          RolPrenda.calzado: 'z',
        };

        expect(
          OutfitEngine.firmaRolesPrincipales(base),
          OutfitEngine.firmaRolesPrincipales(conAccesorio),
        );
        expect(
          OutfitEngine.firmaRolesPrincipales(base) ==
              OutfitEngine.firmaRolesPrincipales(otraInferior),
          isFalse,
        );
        expect(
          OutfitEngine.firmaRolesPrincipales(base) ==
              OutfitEngine.firmaRolesPrincipales(vestido),
          isFalse,
        );
        expect(OutfitEngine.penalizacionSimilitud(base, const []), 0);
        expect(
          OutfitEngine.penalizacionSimilitud(
            conAccesorio,
            <Map<RolPrenda, String>>[base],
          ),
          1,
        );
        expect(
          OutfitEngine.penalizacionSimilitud(base, <Map<RolPrenda, String>>[
            base,
            conAccesorio,
          ]),
          2,
        );
        expect(OutfitEngine.penalizacionSimilitud(otraInferior, [base]), 0);
        expect(OutfitEngine.penalizacionSimilitud(vestido, [base]), 0);
      },
    );

    test('el índice desplaza repetidos al final aunque puntúen más alto', () {
      final orden = OutfitEngine.ordenarConVariedadIndices(
        firmas: const <String>['A', 'A', 'B', 'A', 'B'],
        puntajes: const <int>[10, 9, 5, 8, 4],
        hashes: const <int>[1, 2, 3, 4, 5],
        claves: const <String>['a1', 'a2', 'b1', 'a3', 'b2'],
      );
      expect(orden, <int>[0, 2, 1, 4, 3]);
    });

    test('desempate FNV estable y resultado reproducible', () {
      final argumentos = <String, Object>{
        'firmas': <String>['X', 'Y'],
        'puntajes': <int>[5, 5],
        'hashes': <int>[9, 2],
        'claves': <String>['x', 'y'],
      };
      List<int> ordenar() => OutfitEngine.ordenarConVariedadIndices(
        firmas: argumentos['firmas']! as List<String>,
        puntajes: argumentos['puntajes']! as List<int>,
        hashes: argumentos['hashes']! as List<int>,
        claves: argumentos['claves']! as List<String>,
      );
      expect(ordenar(), <int>[1, 0]);
      expect(ordenar(), ordenar());
    });

    test('generar conserva calzado exacto, unicidad, semilla y variedad', () {
      final prendas = <Garment>[
        prendaMotor('top-1', categoria: 'blusas-tops', clima: 'templado'),
        prendaMotor('top-2', categoria: 'blusas-tops', clima: 'templado'),
        prendaMotor('pantalon', categoria: 'pantalones', clima: 'templado'),
        prendaMotor(
          'z-tenis',
          categoria: 'calzado',
          subcategoria: 'tenis',
          clima: 'templado',
        ),
        prendaMotor(
          'z-tacones',
          categoria: 'calzado',
          subcategoria: 'tacones',
          clima: 'frio',
        ),
      ];
      final contexto = _contexto(prendas, tipoCalzado: 'tacones');
      final resultado = engine.generate(contexto, semilla: 42);
      final repetido = engine.generate(contexto, semilla: 42);

      expect(resultado.estado, EstadoGeneracion.listo);
      expect(resultado, repetido);
      expect(REGLA_VERSION, 1);
      for (final propuesta in resultado.outfits) {
        expect(propuesta.roles[RolPrenda.calzado], 'z-tacones');
        expect(propuesta.roles.values.toSet().length, propuesta.roles.length);
        expect(propuesta.semilla, 42);
        expect(propuesta.versionReglas, REGLA_VERSION);
      }
      final firmas = resultado.outfits
          .map(
            (propuesta) => OutfitEngine.firmaRolesPrincipales(propuesta.roles),
          )
          .toList();
      expect(firmas.toSet().length, firmas.length);
    });
  });

  group('RF-312 consejo de maquillaje determinista', () {
    test('mismo contexto da el mismo texto; otro contexto lo cambia', () {
      final texto = consejoMaquillaje('universidad', 'templado');
      expect(texto, consejoMaquillaje('universidad', 'templado'));
      expect(consejoMaquillaje(null, null), consejoMaquillaje(null, null));
      expect(texto, contains('día templado'));
      expect(consejoMaquillaje('evento_formal', 'templado'), isNot(texto));
      expect(consejoMaquillaje('universidad', 'frio'), isNot(texto));
      expect(texto, contains('Puedes omitirlo'));
    });

    test('no nombra productos del armario ni atributos personales', () {
      final textos = <String>[
        consejoMaquillaje('universidad', 'templado'),
        consejoMaquillaje('evento_formal', 'frio'),
        consejoMaquillaje('fiesta', 'lluvioso'),
        consejoMaquillaje(null, null),
      ];
      for (final texto in textos) {
        final minusculas = texto.toLowerCase();
        for (final prohibido in <String>[
          'top',
          'pantalon',
          'vestido',
          'zapato',
          'accesorio',
          'cartera',
          'labial',
          'crema',
          'corrector',
          'piel',
          'rostro',
        ]) {
          expect(minusculas, isNot(contains(prohibido)));
        }
      }
    });

    test('la propuesta deriva el consejo de sus criterios', () {
      final propuesta = OutfitProposal(
        id: 'p-1',
        roles: <RolPrenda, String>{
          RolPrenda.superior: 'top',
          RolPrenda.inferior: 'pantalon',
          RolPrenda.calzado: 'z',
        },
        fechaCivil: '2026-11-22',
        criterios: const CriteriosOutfit(
          ocasion: 'universidad',
          clima: 'templado',
        ),
        versionReglas: REGLA_VERSION,
        semilla: 1,
        puntaje: 0,
        explicacion: ' explicación ',
        compatibilidadClima: CompatibilidadClima.neutra,
      );
      expect(
        propuesta.consejoMaquillaje,
        consejoMaquillaje('universidad', 'templado'),
      );
    });
  });
}
