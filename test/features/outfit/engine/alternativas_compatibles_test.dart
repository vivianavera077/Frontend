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
  fecha: DateTime(2026, 11, 24),
  ocasion: ocasion,
  clima: clima,
  prendasElegibles: prendas,
  anclaId: anclaId,
  tipoCalzado: tipoCalzado,
);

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
  group('TASK-024/Fase B — consulta pura de compatibles', () {
    test('excluye la prenda actual, el ancla y los IDs ya usados', () {
      final inventario = inventarioMotor();
      final propuesta = _propuesta(inventario, anclaId: 'top-1');
      final usados = Map<RolPrenda, String>.from(propuesta.roles);

      final alternativas = alternativasCompatibles(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        'top-1',
      );
      final ids = alternativas.map((prenda) => prenda.id).toSet();

      expect(alternativas, isNotEmpty);
      expect(ids.contains(usados[RolPrenda.calzado]), isFalse);
      expect(ids.contains('top-1'), isFalse);
      for (final entrada in usados.entries) {
        if (entrada.key == RolPrenda.calzado) {
          continue;
        }
        expect(ids.contains(entrada.value), isFalse);
      }
      for (final prenda in alternativas) {
        expect(OutfitEngine.rolDe(prenda), RolPrenda.calzado);
      }
    });

    test('reutiliza las reglas duras: disponibilidad, clima, ocasión, estilo, calzado y color', () {
      final inventario = <Garment>[
        prendaMotor('top', categoria: 'blusas-tops'),
        prendaMotor('pantalon', categoria: 'pantalones', color: 'rojo'),
        prendaMotor('z-tenis-1', categoria: 'calzado', subcategoria: 'tenis'),
        prendaMotor(
          'z-lavanderia',
          categoria: 'calzado',
          subcategoria: 'tenis',
          disponibilidad: Disponibilidad.lavanderia,
        ),
        prendaMotor('z-tacones', categoria: 'calzado', subcategoria: 'tacones'),
        prendaMotor(
          'z-frio',
          categoria: 'calzado',
          subcategoria: 'tenis',
          clima: 'frio',
        ),
        prendaMotor(
          'z-deportivo',
          categoria: 'calzado',
          subcategoria: 'tenis',
          estilo: 'deportivo',
        ),
        prendaMotor(
          'z-rosa',
          categoria: 'calzado',
          subcategoria: 'tenis',
          color: 'rosa',
        ),
      ];
      // Propuesta explícita: así la pieza actual es siempre z-tenis-1 y el
      // resultado no depende del desempate interno del generador.
      final propuesta = OutfitProposal(
        id: 'p-evento',
        roles: <RolPrenda, String>{
          RolPrenda.superior: 'top',
          RolPrenda.inferior: 'pantalon',
          RolPrenda.calzado: 'z-tenis-1',
        },
        fechaCivil: null,
        criterios: const CriteriosOutfit(
          ocasion: 'evento_formal',
          clima: 'templado',
          calzadoSolicitado: 'tenis',
        ),
        versionReglas: 1,
        semilla: 7,
        puntaje: 0,
        explicacion: '',
        compatibilidadClima: CompatibilidadClima.neutra,
      );

      final sinValidas = alternativasCompatibles(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        'top',
      );
      expect(sinValidas, isEmpty);

      final ampliado = <Garment>[
        ...inventario,
        prendaMotor(
          'z-tenis-valida',
          categoria: 'calzado',
          subcategoria: 'tenis',
        ),
      ];
      final validas = alternativasCompatibles(
        propuesta,
        RolPrenda.calzado,
        ampliado,
        propuesta.criterios,
        'top',
      );
      expect(validas.map((prenda) => prenda.id), <String>['z-tenis-valida']);
    });

    test('el orden determinista coincide con el primer cambio secuencial', () {
      final inventario = inventarioMotor();
      final propuesta = _propuesta(inventario, anclaId: 'top-1');

      final alternativas = alternativasCompatibles(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        'top-1',
      );
      final repetidas = alternativasCompatibles(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        'top-1',
      );
      final cambio = cambiarPieza(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        'top-1',
      );

      expect(cambio.sustituido, isTrue);
      expect(alternativas.first.id, cambio.propuesta.roles[RolPrenda.calzado]);
      expect(
        alternativas.map((prenda) => prenda.id).toList(),
        repetidas.map((prenda) => prenda.id).toList(),
      );
    });

    test('sin alternativas y con el ancla como rol devuelve lista vacía', () {
      final inventario = _baseSinAlternativa();
      final propuesta = _propuesta(inventario);

      expect(
        alternativasCompatibles(
          propuesta,
          RolPrenda.calzado,
          inventario,
          propuesta.criterios,
          null,
        ),
        isEmpty,
      );
      expect(
        alternativasCompatibles(
          propuesta,
          RolPrenda.superior,
          inventario,
          propuesta.criterios,
          'top',
        ),
        isEmpty,
      );
    });
  });

  group('TASK-024/Fase B — cambiarPieza con ID forzado', () {
    test('aplica solo el ID elegido y conserva el resto de la propuesta', () {
      final inventario = inventarioMotor();
      final propuesta = _propuesta(inventario, anclaId: 'top-1');
      final origen = Map<RolPrenda, String>.from(propuesta.roles);
      final elegida = alternativasCompatibles(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        'top-1',
      ).last;

      final cambio = cambiarPieza(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        'top-1',
        prendaIdForzada: elegida.id,
      );

      expect(cambio.sustituido, isTrue);
      expect(cambio.propuesta.roles[RolPrenda.calzado], elegida.id);
      for (final entrada in origen.entries) {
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
      expect(cambio.aviso, mensajeCambioCorrecto);
    });

    test('un ID incompatible o desconocido no cambia nada', () {
      final inventario = inventarioMotor();
      final propuesta = _propuesta(inventario, anclaId: 'top-1');

      for (final id in <String>[
        'top-1',
        'no-existe',
        propuesta.roles[RolPrenda.calzado]!,
      ]) {
        final cambio = cambiarPieza(
          propuesta,
          RolPrenda.calzado,
          inventario,
          propuesta.criterios,
          'top-1',
          prendaIdForzada: id,
        );
        expect(cambio.sustituido, isFalse, reason: id);
        expect(cambio.propuesta, same(propuesta), reason: id);
        expect(cambio.aviso, mensajeSinSustituto, reason: id);
      }
    });

    test('sin ID forzado el comportamiento sigue siendo el anterior', () {
      final inventario = inventarioMotor();
      final propuesta = _propuesta(inventario, anclaId: 'top-1');
      final esperado = alternativasCompatibles(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        'top-1',
      ).first.id;

      final cambio = cambiarPieza(
        propuesta,
        RolPrenda.calzado,
        inventario,
        propuesta.criterios,
        'top-1',
      );

      expect(cambio.sustituido, isTrue);
      expect(cambio.propuesta.roles[RolPrenda.calzado], esperado);
    });
  });
}

List<Garment> _baseSinAlternativa() => <Garment>[
  prendaMotor('top', categoria: 'blusas-tops'),
  prendaMotor('pantalon', categoria: 'pantalones'),
  prendaMotor('z-unico', categoria: 'calzado', subcategoria: 'tenis'),
];
