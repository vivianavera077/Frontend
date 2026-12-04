import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

class _PuertoV2 implements AgentRecommendationPort {
  Map<String, dynamic>? contexto;
  AgentRecommendation? respuesta;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    this.contexto = contexto;
    return respuesta;
  }

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async => true;

  @override
  Future<bool> resetPreferences() async => true;

  @override
  Future<bool> undoFeedback() async => false;
}

OutfitContext _contexto() {
  final base = <Garment>[
    prendaMotor('top', categoria: 'blusas-tops', clima: 'frio'),
    prendaMotor('pantalon', categoria: 'pantalones', clima: 'frio'),
    prendaMotor(
      'botas',
      categoria: 'calzado',
      subcategoria: 'botas',
      clima: 'frio',
    ),
  ];
  final accesorios = <Garment>[
    for (final par in <(String, String)>[
      ('reloj', 'reloj'),
      ('cadena', 'cadena'),
      ('aretes', 'aretes'),
      ('pulsera', 'pulsera'),
    ])
      prendaMotor(
        par.$1,
        categoria: 'accesorios',
        subcategoria: par.$2,
        clima: 'frio',
      ),
  ];
  return OutfitContext(
    uid: 'u-1',
    fecha: DateTime(2026, 11, 27),
    ocasion: 'universidad',
    clima: 'frio',
    prendasElegibles: base,
    incluirAccesorios: true,
    accesoriosElegibles: accesorios,
    maxAccesorios: 3,
    incluirChaqueta: false,
    ocasiones: const <String>['universidad'],
    estilos: const <String>['casual'],
    patron: null,
  );
}

void main() {
  test(
    'contexto enviado al agente incluye campos v2 y TODOS los IDs',
    () async {
      final puerto = _PuertoV2();
      final vm = OutfitResultsViewModel(
        contexto: _contexto(),
        agentService: puerto,
      );
      await vm.generar();
      await vm.mejorarConAsistente();

      expect(puerto.contexto!['maxAccesorios'], 3);
      expect(puerto.contexto!['incluirChaqueta'], isFalse);
      expect(puerto.contexto!['ocasiones'], <String>['universidad']);
      expect(puerto.contexto!['estilos'], <String>['casual']);
      expect(puerto.contexto!.containsKey('patron'), isFalse);
      expect(puerto.contexto!['modo'], 'completo');
      expect(puerto.contexto!.containsKey('userId'), isFalse);
      final propuesta = vm.propuestaActual!;
      expect(
        puerto.contexto!['prendasActuales'],
        propuesta.items.map((item) => item.garmentId).toList(),
      );
    },
  );

  test(
    'el agente puede devolver varios IDs y se parsean sin perder ninguno',
    () async {
      final ids = <String>[
        'top',
        'pantalon',
        'botas',
        'reloj',
        'cadena',
        'aretes',
      ];
      final puerto = _PuertoV2()
        ..respuesta = AgentRecommendation(
          propuestas: <AgentProposal>[
            AgentProposal(propuestaIds: ids, explicacion: 'Con tus prendas.'),
          ],
          explicacion: 'Con tus prendas.',
        );
      final vm = OutfitResultsViewModel(
        contexto: _contexto(),
        agentService: puerto,
      );
      await vm.generar();
      await vm.mejorarConAsistente();

      expect(vm.instantaneaIA!.propuestas.single.propuestaIds, ids);
      expect(vm.instantaneaIA!.todosLosIds, ids);
    },
  );

  test(
    'sustituir el accesorio de posición 1 conserva el otro y el ancla',
    () async {
      final vm = OutfitResultsViewModel(
        contexto: _contexto().copyWith(anclaId: 'top'),
      );
      await vm.generar();
      final antes = vm.propuestaActual!;
      final accesorios = antes.itemsDeRol(RolPrenda.accesorio);
      expect(accesorios.length, 3, reason: 'el contexto pide tres accesorios');

      final destino = accesorios[1].garmentId;
      final alternativas = vm.alternativasDelRol(
        RolPrenda.accesorio,
        posicion: 1,
      );
      final elegida = alternativas
          .firstWhere((prenda) => prenda.id != destino)
          .id;
      final aplicado = vm.aplicarAlternativa(
        RolPrenda.accesorio,
        elegida,
        posicion: 1,
      );

      expect(aplicado, isTrue);
      final despues = vm.propuestaActual!;
      final nuevos = despues.itemsDeRol(RolPrenda.accesorio);
      expect(
        nuevos.map((item) => item.garmentId),
        contains(accesorios.first.garmentId),
      );
      expect(
        nuevos.map((item) => item.garmentId),
        contains(accesorios.last.garmentId),
      );
      expect(nuevos[1].garmentId, elegida);
      expect(despues.roles[RolPrenda.superior], 'top');
      expect(vm.anclaId, 'top');
      expect(vm.rolAncla, RolPrenda.superior);
    },
  );
}
