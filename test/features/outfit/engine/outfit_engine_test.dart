import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fakes_outfit_engine.dart';

OutfitContext contexto(
  List<Garment> prendas, {
  String? ocasion = 'universidad',
  String? clima = 'templado',
  String? tipoCalzado,
}) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  ocasion: ocasion,
  clima: clima,
  prendasElegibles: prendas,
  tipoCalzado: tipoCalzado,
);

void main() {
  const engine = OutfitEngine();

  group('determinismo y versión', () {
    test('misma semilla produce el mismo resultado y versión 1', () {
      final ctx = contexto(inventarioMotor());
      final primero = engine.generate(ctx, semilla: 42);
      final repetido = engine.generate(ctx, semilla: 42);

      expect(REGLA_VERSION, 1);
      expect(primero.estado, EstadoGeneracion.listo);
      expect(primero, repetido);
      expect(
        primero.outfits.map((o) => o.id).toList(),
        repetido.outfits.map((o) => o.id).toList(),
      );
      expect(
        primero.outfits.map((o) => o.roles).toList(),
        repetido.outfits.map((o) => o.roles).toList(),
      );
      for (final propuesta in primero.outfits) {
        expect(propuesta.versionReglas, REGLA_VERSION);
        expect(propuesta.semilla, 42);
        expect(propuesta.id, contains('v1-s42-'));
        expect(propuesta.fechaCivil, '2026-11-22');
      }
    });

    test('otra semilla cambia la identidad de la repetición', () {
      final ctx = contexto(inventarioMotor());
      final a = engine.generate(ctx, semilla: 1);
      final b = engine.generate(ctx, semilla: 2);
      expect(a.outfits.first.id == b.outfits.first.id, isFalse);
    });
  });

  group('RF-308 estructuras y unicidad', () {
    test('aparecen las cuatro estructuras con inventario completo', () {
      // Inventario mínimo: una sola combinación por estructura, sin capas
      // opcionales que compitan por los primeros lugares.
      final minimo = <Garment>[
        prendaMotor('top-1', categoria: 'blusas-tops'),
        prendaMotor('pantalon-1', categoria: 'pantalones'),
        prendaMotor('falda-1', categoria: 'faldas'),
        prendaMotor('short-1', categoria: 'shorts'),
        prendaMotor('vestido-1', categoria: 'vestidos'),
        prendaMotor('z-tenis', categoria: 'calzado', subcategoria: 'tenis'),
      ];
      final resultado = engine.generate(contexto(minimo));
      expect(resultado.outfits, hasLength(4));
      final estructuras = <String>{
        for (final propuesta in resultado.outfits)
          propuesta.roles.containsKey(RolPrenda.vestido)
              ? 'vestido'
              : 'superior+inferior',
      };
      expect(
        estructuras,
        containsAll(<String>['vestido', 'superior+inferior']),
      );
      // Las tres variantes de inferior comparten la misma firma de roles;
      // se comprueba que las tres prendas llegaron a aparecer.
      final inferiores = resultado.outfits
          .map((o) => o.roles[RolPrenda.inferior])
          .whereType<String>()
          .toSet();
      expect(
        inferiores,
        containsAll(<String>['pantalon-1', 'falda-1', 'short-1']),
      );
    });

    test('ninguna propuesta repite ID ni deja rol obligatorio vacío', () {
      final resultado = engine.generate(contexto(inventarioMotor()));
      expect(resultado.outfits, isNotEmpty);
      for (final propuesta in resultado.outfits) {
        expect(propuesta.roles.values.toSet().length, propuesta.roles.length);
        expect(propuesta.roles[RolPrenda.calzado], isNotNull);
        expect(
          propuesta.roles[RolPrenda.superior] != null ||
              propuesta.roles[RolPrenda.vestido] != null,
          isTrue,
        );
        expect(
          propuesta.roles[RolPrenda.inferior] != null ||
              propuesta.roles[RolPrenda.vestido] != null,
          isTrue,
        );
      }
    });

    test('un ID duplicado en dos categorías no ocupa dos roles', () {
      final resultado = engine.generate(
        contexto(<Garment>[
          prendaMotor('mismo', categoria: 'blusas-tops'),
          prendaMotor('mismo', categoria: 'pantalones'),
          prendaMotor('z', categoria: 'calzado', subcategoria: 'tenis'),
        ]),
      );
      if (resultado.estaListo) {
        for (final propuesta in resultado.outfits) {
          expect(propuesta.roles.values.toSet().length, propuesta.roles.length);
        }
      }
    });
  });

  group('RF-307 calzado exacto', () {
    test('botas y tacones no se sustituyen entre sí', () {
      final base = <Garment>[
        prendaMotor('top', categoria: 'blusas-tops'),
        prendaMotor('pantalon', categoria: 'pantalones'),
        prendaMotor('z-botas', categoria: 'calzado', subcategoria: 'botas'),
        prendaMotor('z-tacones', categoria: 'calzado', subcategoria: 'Tacones'),
      ];

      final tacones = engine.generate(contexto(base, tipoCalzado: 'tacones'));
      expect(tacones.estado, EstadoGeneracion.listo);
      expect(
        tacones.outfits.map((o) => o.roles[RolPrenda.calzado]).toSet().single,
        'z-tacones',
      );
      expect(tacones.outfits.first.criterios.calzadoSolicitado, 'tacones');

      final botas = engine.generate(contexto(base, tipoCalzado: 'botas'));
      expect(
        botas.outfits.map((o) => o.roles[RolPrenda.calzado]).toSet().single,
        'z-botas',
      );
    });

    test('sin coincidencias avisa y no ofrece otro tipo', () {
      final base = <Garment>[
        prendaMotor('top', categoria: 'blusas-tops'),
        prendaMotor('pantalon', categoria: 'pantalones'),
        prendaMotor('z-botas', categoria: 'calzado', subcategoria: 'botas'),
      ];
      final resultado = engine.generate(
        contexto(base, tipoCalzado: 'sandalias'),
      );
      expect(resultado.estado, EstadoGeneracion.sinCoincidencias);
      expect(resultado.outfits, isEmpty);
      expect(
        resultado.explicacion,
        'No encontramos calzado de ese tipo. ¿Cambias la preferencia?',
      );
    });

    test('la igualdad es exacta: tacones no coincide con tacones altos', () {
      final resultado = engine.generate(
        contexto(<Garment>[
          prendaMotor('top', categoria: 'blusas-tops'),
          prendaMotor('pantalon', categoria: 'pantalones'),
          prendaMotor(
            'z-altos',
            categoria: 'calzado',
            subcategoria: 'tacones altos',
          ),
        ], tipoCalzado: 'tacones'),
      );
      expect(resultado.estado, EstadoGeneracion.sinCoincidencias);
    });
  });

  group('RF-309 clima y capas', () {
    test('etiqueta compatible supera a incompatible; vacía no penaliza', () {
      List<Garment> conTop(String? climaTop) => <Garment>[
        prendaMotor('top', categoria: 'blusas-tops', clima: climaTop),
        prendaMotor('pantalon', categoria: 'pantalones', clima: 'templado'),
        prendaMotor(
          'z',
          categoria: 'calzado',
          subcategoria: 'tenis',
          clima: 'templado',
        ),
      ];
      final compatible = engine.generate(
        contexto(conTop('templado'), clima: 'templado'),
      );
      final incompatible = engine.generate(
        contexto(conTop('frio'), clima: 'templado'),
      );
      final neutro = engine.generate(contexto(conTop(null), clima: 'templado'));

      expect(
        compatible.outfits.first.puntaje,
        greaterThan(incompatible.outfits.first.puntaje),
      );
      expect(
        neutro.outfits.first.puntaje,
        greaterThan(incompatible.outfits.first.puntaje),
      );
      expect(
        compatible.outfits.first.compatibilidadClima,
        CompatibilidadClima.compatible,
      );
    });

    test('frío añade chaqueta compatible con bonificación de capa', () {
      List<Garment> inventario({bool conChaqueta = true}) => <Garment>[
        prendaMotor('top', categoria: 'blusas-tops', clima: 'frio'),
        prendaMotor('pantalon', categoria: 'pantalones', clima: 'frio'),
        prendaMotor(
          'z',
          categoria: 'calzado',
          subcategoria: 'botas',
          clima: 'frio',
        ),
        if (conChaqueta)
          prendaMotor('chaqueta', categoria: 'chaquetas', clima: 'frio'),
      ];
      final con = engine.generate(contexto(inventario(), clima: 'frio'));
      final sin = engine.generate(
        contexto(inventario(conChaqueta: false), clima: 'frio'),
      );
      expect(con.outfits.first.roles[RolPrenda.chaqueta], 'chaqueta');
      expect(con.outfits.first.puntaje, greaterThan(sin.outfits.first.puntaje));
      expect(con.outfits.first.explicacion, isNot(contains('Para Frío:')));
    });

    test('lluvia penaliza sandalias sin afirmar protección', () {
      final resultado = engine.generate(
        contexto(<Garment>[
          prendaMotor('top', categoria: 'blusas-tops', clima: 'lluvioso'),
          prendaMotor('pantalon', categoria: 'pantalones', clima: 'lluvioso'),
          prendaMotor(
            'z-tenis',
            categoria: 'calzado',
            subcategoria: 'tenis',
            clima: 'lluvioso',
          ),
          prendaMotor(
            'z-sandalias',
            categoria: 'calzado',
            subcategoria: 'sandalias',
            clima: 'lluvioso',
          ),
        ], clima: 'lluvioso'),
      );
      expect(resultado.estado, EstadoGeneracion.listo);
      final tenis = resultado.outfits.firstWhere(
        (o) => o.roles[RolPrenda.calzado] == 'z-tenis',
      );
      final sandalias = resultado.outfits.firstWhere(
        (o) => o.roles[RolPrenda.calzado] == 'z-sandalias',
      );
      expect(
        tenis.puntaje,
        greaterThan(sandalias.puntaje),
        reason:
            'las sandalias bajan dos puntos con lluvia: '
            'tenis=${tenis.puntaje}, sandalias=${sandalias.puntaje}',
      );
      final texto = resultado.outfits
          .map((o) => o.explicacion)
          .join(' ')
          .toLowerCase();
      expect(texto, isNot(contains('protec')));
      expect(texto, isNot(contains('impermeab')));
    });
  });

  group('RF-310 ocasión, estilo y color', () {
    test('ocasión y formalidad suman según la tabla declarada', () {
      List<Garment> conEstilo(String estilo) => <Garment>[
        prendaMotor(
          'top',
          categoria: 'blusas-tops',
          estilo: estilo,
          ocasiones: const <String>['evento_formal'],
        ),
        prendaMotor('pantalon', categoria: 'pantalones', estilo: estilo),
        prendaMotor(
          'z',
          categoria: 'calzado',
          subcategoria: 'tenis',
          estilo: estilo,
        ),
      ];
      final formal = engine.generate(
        contexto(conEstilo('formal'), ocasion: 'evento_formal'),
      );
      final deportivo = engine.generate(
        contexto(conEstilo('deportivo'), ocasion: 'evento_formal'),
      );
      expect(
        formal.outfits.first.puntaje,
        greaterThan(deportivo.outfits.first.puntaje),
      );
    });

    test('el estilo mayoritario da +1 a la prenda coherente', () {
      final resultado = engine.generate(
        contexto(
          <Garment>[
            prendaMotor(
              'top-formal',
              categoria: 'blusas-tops',
              estilo: 'formal',
            ),
            prendaMotor(
              'top-casual',
              categoria: 'blusas-tops',
              estilo: 'casual',
            ),
            prendaMotor('pantalon', categoria: 'pantalones', estilo: 'formal'),
            prendaMotor('falda', categoria: 'faldas', estilo: 'formal'),
            prendaMotor('short', categoria: 'shorts', estilo: 'formal'),
            prendaMotor('vestido', categoria: 'vestidos', estilo: 'formal'),
            prendaMotor(
              'z',
              categoria: 'calzado',
              subcategoria: 'tenis',
              estilo: 'formal',
            ),
          ],
          ocasion: null,
          clima: null,
        ),
      );
      expect(resultado.estado, EstadoGeneracion.listo);
      expect(
        resultado.outfits.first.roles[RolPrenda.superior],
        'top-formal',
        reason: 'el estilo dominante del armario es formal',
      );
      expect(resultado.outfits.first.criterios.estilo, 'formal');
    });

    test('color complementario supera al choque declarado', () {
      List<Garment> inventario(String colorInferior) => <Garment>[
        prendaMotor('top', categoria: 'blusas-tops', color: 'rojo'),
        prendaMotor('pantalon', categoria: 'pantalones', color: colorInferior),
        prendaMotor(
          'z',
          categoria: 'calzado',
          subcategoria: 'tenis',
          color: 'blanco',
        ),
      ];
      final armonia = engine.generate(
        contexto(inventario('verde'), ocasion: null, clima: null),
      );
      final choque = engine.generate(
        contexto(inventario('rosa'), ocasion: null, clima: null),
      );
      expect(
        armonia.outfits.first.puntaje,
        greaterThan(choque.outfits.first.puntaje),
      );
    });

    test('colores personalizados se normalizan sin inventar relaciones', () {
      final resultado = engine.generate(
        contexto(
          <Garment>[
            prendaMotor('top', categoria: 'blusas-tops', color: 'Verde menta'),
            prendaMotor(
              'pantalon',
              categoria: 'pantalones',
              colorDominante: 'azul-marino',
            ),
            prendaMotor(
              'z',
              categoria: 'calzado',
              subcategoria: 'tenis',
              color: 'mostaza quemada',
            ),
          ],
          ocasion: null,
          clima: null,
        ),
      );
      expect(resultado.estado, EstadoGeneracion.listo);
      expect(resultado.outfits.first.explicacion, isNotEmpty);
    });
  });

  group('insuficiente y rendimiento', () {
    test('reutiliza calcularEsencialesFaltantes de WardrobeViewModel', () {
      final sinCalzado = <Garment>[
        prendaMotor('top', categoria: 'blusas-tops'),
        prendaMotor('pantalon', categoria: 'pantalones'),
      ];
      final resultado = engine.generate(contexto(sinCalzado));
      expect(resultado.estado, EstadoGeneracion.insuficiente);
      expect(resultado.outfits, isEmpty);
      expect(resultado.faltantes, calcularEsencialesFaltantes(sinCalzado));
      expect(resultado.faltantes, contains('calzado'));
      expect(resultado.explicacion, contains('Te faltan:'));
    });

    test('con armario vacío se listan los tres grupos esenciales', () {
      final resultado = engine.generate(contexto(const <Garment>[]));
      expect(resultado.estado, EstadoGeneracion.insuficiente);
      expect(resultado.faltantes, <String>[
        'parte superior',
        'parte inferior o vestido',
        'calzado',
      ]);
    });

    test('top-N por rol acota el trabajo con armarios grandes', () {
      final muchas = <Garment>[
        for (var i = 0; i < 30; i++)
          prendaMotor('top-$i', categoria: 'blusas-tops'),
        prendaMotor('pantalon', categoria: 'pantalones'),
        prendaMotor('z', categoria: 'calzado', subcategoria: 'tenis'),
      ];
      final resultado = engine.generate(contexto(muchas));
      expect(resultado.estado, EstadoGeneracion.listo);
      expect(resultado.outfits.length, lessThanOrEqualTo(6));
      for (final propuesta in resultado.outfits) {
        expect(propuesta.roles.values.toSet().length, propuesta.roles.length);
      }
    });
  });
}
