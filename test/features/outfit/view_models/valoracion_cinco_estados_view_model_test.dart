import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';

import '../support/fakes_outfit_engine.dart';

/// TASK-022/FE: puerto controlado para los cinco estados de valoración.
class _Puerto implements AgentRecommendationPort {
  _Puerto({this.feedbackOk = true});

  bool feedbackOk;
  bool undoOk = true;
  Completer<bool>? compuerta;

  /// IDs reales devueltos en cada recommend; permiten simular un cambio
  /// auténtico de recomendación y una respuesta idéntica.
  List<List<String>> propuestas = <List<String>>[
    <String>['top-1', 'pantalon-1', 'z-tenis'],
  ];

  int recommendCalls = 0;
  int feedback = 0;
  int undo = 0;
  String? ultimoPropuestaId;
  int? ultimaValoracion;
  Map<String, dynamic>? ultimoContexto;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    final indice = recommendCalls++;
    final ids =
        propuestas[indice < propuestas.length ? indice : propuestas.length - 1];
    return AgentRecommendation(
      propuestas: <AgentProposal>[
        AgentProposal(
          propuestaIds: ids,
          razones: const <String>['Coincide con tu estilo'],
          explicacion: 'Conjunto formado por tus prendas.',
        ),
      ],
      explicacion: 'Sugerencias ordenadas con tus valoraciones.',
    );
  }

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async {
    feedback++;
    ultimoPropuestaId = propuestaId;
    ultimaValoracion = valoracion;
    ultimoContexto = Map<String, dynamic>.from(contexto);
    final espera = compuerta;
    if (espera != null) {
      return espera.future;
    }
    return feedbackOk;
  }

  @override
  Future<bool> resetPreferences() async => true;

  @override
  Future<bool> undoFeedback() async {
    undo++;
    return undoOk;
  }
}

Future<OutfitResultsViewModel> _vmListo(_Puerto puerto) async {
  final vm = OutfitResultsViewModel(
    contexto: OutfitContext(
      uid: 'u-1',
      fecha: DateTime(2026, 11, 22),
      ocasion: 'universidad',
      clima: 'templado',
      prendasElegibles: inventarioMotor(),
    ),
    agentService: puerto,
  );
  await vm.generar();
  await vm.mejorarConAsistente();
  return vm;
}

Future<void> _valorar(
  OutfitResultsViewModel vm, {
  int valoracion = 1,
  String? motivo,
  String? comentario,
}) async {
  if (valoracion == 1) {
    vm.iniciarMeGusta();
  } else {
    vm.iniciarNoMeGusta();
  }
  vm.seleccionarMotivo(motivo);
  vm.cambiarComentario(comentario ?? '');
  await vm.confirmarValoracion();
}

void main() {
  group('TASK-022/FE — valoración del asistente en cinco estados (VM)', () {
    test('estado 1: sin valorar no envía nada; cancelar no guarda', () async {
      final puerto = _Puerto();
      final vm = await _vmListo(puerto);
      addTearDown(vm.dispose);

      expect(vm.estadoValoracion, EstadoValoracionAsistente.sinValorar);
      expect(vm.valoracionPreparada, isNull);
      expect(vm.motivoPreparado, isNull);
      expect(vm.comentarioPreparado, isNull);

      vm.iniciarMeGusta();
      expect(vm.estadoValoracion, EstadoValoracionAsistente.preparando);
      expect(puerto.feedback, 0);

      vm.cancelarValoracion();
      expect(vm.estadoValoracion, EstadoValoracionAsistente.sinValorar);
      expect(puerto.feedback, 0);
      expect(vm.motivoPreparado, isNull);
    });

    test('estado 2: me gusta con y sin comentario opcional', () async {
      final puerto = _Puerto();
      final vm = await _vmListo(puerto);
      addTearDown(vm.dispose);

      await _valorar(vm, comentario: 'Me quedó muy bien');
      expect(puerto.feedback, 1);
      expect(puerto.ultimaValoracion, 1);
      expect(puerto.ultimoContexto!['comentario'], 'Me quedó muy bien');
      expect(puerto.ultimoContexto!.containsKey('motivo'), isFalse);
      expect(vm.estadoValoracion, EstadoValoracionAsistente.registrada);

      // Nueva recomendación real permite un segundo me gusta sin comentario.
      puerto.propuestas.add(<String>['falda-1', 'pantalon-1', 'z-tenis']);
      await vm.actualizarSugerencias();
      await _valorar(vm);
      expect(puerto.feedback, 2);
      expect(puerto.ultimoContexto!.containsKey('comentario'), isFalse);
      expect(puerto.ultimoContexto!.containsKey('motivo'), isFalse);
    });

    test(
      'estado 3: no me gusta con motivo, sin motivo y con comentario',
      () async {
        final puerto = _Puerto();
        final vm = await _vmListo(puerto);
        addTearDown(vm.dispose);

        await _valorar(
          vm,
          valoracion: -1,
          motivo: 'color',
          comentario: 'Tono frío',
        );
        expect(puerto.feedback, 1);
        expect(puerto.ultimaValoracion, -1);
        expect(puerto.ultimoContexto!['motivo'], 'color');
        expect(puerto.ultimoContexto!['comentario'], 'Tono frío');

        puerto.propuestas.add(<String>['vestido-1', 'pantalon-1', 'z-tenis']);
        await vm.actualizarSugerencias();
        await _valorar(vm, valoracion: -1);
        expect(puerto.feedback, 2);
        expect(puerto.ultimoContexto!.containsKey('motivo'), isFalse);
        expect(puerto.ultimoContexto!.containsKey('comentario'), isFalse);
        expect(vm.estadoValoracion, EstadoValoracionAsistente.registrada);
      },
    );

    test('comentario se recorta a 280 caracteres antes de enviar', () async {
      final puerto = _Puerto();
      final vm = await _vmListo(puerto);
      addTearDown(vm.dispose);

      await _valorar(vm, comentario: 'x' * 400);
      expect(
        (puerto.ultimoContexto!['comentario'] as String).length,
        longitudMaximaComentarioValoracion,
      );
    });

    test('estado 4: doble valoración bloqueada por ID real', () async {
      final puerto = _Puerto();
      final vm = await _vmListo(puerto);
      addTearDown(vm.dispose);
      final id = vm.recomendacionIA!.propuestas.first.id;

      await _valorar(vm);
      expect(vm.propuestaValoradaId, id);
      expect(vm.recomendacionYaValorada, isTrue);

      vm.iniciarMeGusta();
      vm.iniciarNoMeGusta();
      await vm.confirmarValoracion();
      expect(
        puerto.feedback,
        1,
        reason: 'no se repite la valoración del mismo ID',
      );
      expect(vm.estadoValoracion, EstadoValoracionAsistente.registrada);
    });

    test(
      'estado 4: deshacer restaura el estado 1; fallo no lo restaura',
      () async {
        final puerto = _Puerto();
        final vm = await _vmListo(puerto);
        addTearDown(vm.dispose);

        await _valorar(vm);
        await vm.deshacerUltimaValoracion();
        expect(puerto.undo, 1);
        expect(vm.propuestaValoradaId, isNull);
        expect(vm.estadoValoracion, EstadoValoracionAsistente.sinValorar);

        await _valorar(vm, valoracion: -1);
        puerto.undoOk = false;
        await vm.deshacerUltimaValoracion();
        expect(vm.estadoValoracion, EstadoValoracionAsistente.registrada);
        vm.iniciarMeGusta();
        await vm.confirmarValoracion();
        expect(puerto.feedback, 2, reason: 'deshacer fallido no habilita otra');
      },
    );

    test(
      'estado 5: rebuild no rehabilita; nueva recomendación sí limpia',
      () async {
        final puerto = _Puerto();
        final vm = await _vmListo(puerto);
        addTearDown(vm.dispose);

        await _valorar(vm, motivo: 'prenda', comentario: 'Texto anterior');
        expect(vm.estadoValoracion, EstadoValoracionAsistente.registrada);

        // Un rebuild sin consulta explícita NO cambia el estado.
        vm.iniciarMeGusta();
        expect(vm.estadoValoracion, EstadoValoracionAsistente.registrada);

        puerto.propuestas.add(<String>['short-1', 'pantalon-1', 'z-tenis']);
        await vm.actualizarSugerencias();
        expect(vm.estadoValoracion, EstadoValoracionAsistente.sinValorar);
        expect(vm.comentarioPreparado, isNull);
        expect(vm.motivoPreparado, isNull);

        vm.iniciarNoMeGusta();
        vm.seleccionarMotivo('estilo');
        vm.cambiarComentario('Pendiente');
        expect(vm.comentarioPreparado, 'Pendiente');
      },
    );

    test(
      'estado 5: actualizar con la misma recomendación ya valorada',
      () async {
        final puerto = _Puerto();
        final vm = await _vmListo(puerto);
        addTearDown(vm.dispose);
        final id = vm.recomendacionIA!.propuestas.first.id;

        await _valorar(vm);
        await vm.actualizarSugerencias();
        expect(vm.recomendacionIA!.propuestas.first.id, id);
        expect(vm.estadoValoracion, EstadoValoracionAsistente.registrada);
        vm.iniciarNoMeGusta();
        await vm.confirmarValoracion();
        expect(puerto.feedback, 1);
      },
    );

    test(
      'estado 5: actualizar descarta motivos y comentario pendientes',
      () async {
        final puerto = _Puerto();
        puerto.propuestas.add(<String>['falda-1', 'pantalon-1', 'z-tenis']);
        final vm = await _vmListo(puerto);
        addTearDown(vm.dispose);

        vm.iniciarNoMeGusta();
        vm.seleccionarMotivo('color');
        vm.cambiarComentario('Antes de actualizar');
        await vm.actualizarSugerencias();

        expect(vm.estadoValoracion, EstadoValoracionAsistente.sinValorar);
        expect(vm.motivoPreparado, isNull);
        expect(vm.comentarioPreparado, isNull);
        expect(puerto.feedback, 0);
      },
    );

    test(
      'error: no marca éxito, conserva motivos y permite reintento',
      () async {
        final puerto = _Puerto(feedbackOk: false);
        final vm = await _vmListo(puerto);
        addTearDown(vm.dispose);

        await _valorar(
          vm,
          valoracion: -1,
          motivo: 'repeticion',
          comentario: 'Repetido',
        );
        expect(vm.estadoValoracion, EstadoValoracionAsistente.error);
        expect(vm.propuestaValoradaId, isNull);
        expect(vm.motivoPreparado, 'repeticion');
        expect(vm.comentarioPreparado, 'Repetido');
        expect(vm.feedbackMensaje, contains('No pudimos'));

        puerto.feedbackOk = true;
        await vm.reintentarValoracion();
        expect(puerto.feedback, 2);
        expect(puerto.ultimoContexto!['motivo'], 'repeticion');
        expect(puerto.ultimoContexto!['comentario'], 'Repetido');
        expect(vm.estadoValoracion, EstadoValoracionAsistente.registrada);
      },
    );

    test('anti-doble en vuelo: una segunda confirmación se descarta', () async {
      final puerto = _Puerto();
      puerto.compuerta = Completer<bool>();
      final vm = await _vmListo(puerto);
      addTearDown(vm.dispose);

      vm.iniciarMeGusta();
      final primera = vm.confirmarValoracion();
      expect(vm.estadoValoracion, EstadoValoracionAsistente.enviando);
      await vm.confirmarValoracion();
      expect(puerto.feedback, 1);

      puerto.compuerta!.complete(true);
      await primera;
      expect(puerto.feedback, 1);
      expect(vm.estadoValoracion, EstadoValoracionAsistente.registrada);
    });

    test(
      'A/B: la valoración de una cuenta no afecta a otra instancia',
      () async {
        final puertoA = _Puerto();
        final puertoB = _Puerto();
        final a = await _vmListo(puertoA);
        final b = await _vmListo(puertoB);
        addTearDown(a.dispose);
        addTearDown(b.dispose);

        await _valorar(a);
        expect(a.estadoValoracion, EstadoValoracionAsistente.registrada);
        expect(b.estadoValoracion, EstadoValoracionAsistente.sinValorar);
        expect(puertoA.feedback, 1);
        expect(puertoB.feedback, 0);
      },
    );
  });
}
