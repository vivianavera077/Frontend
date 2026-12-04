import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';

import '../support/fakes_outfit_engine.dart';

/// TASK-022/RF-326: puerto controlado para verificar que deshacer no toca la
/// instantánea, limpia el feedback e invalida la caché de preferencias.
class _Puerto implements AgentRecommendationPort {
  _Puerto({this.undoOk = true});

  bool undoOk;
  Completer<bool>? compuerta;

  int recommendCalls = 0;
  int undoCalls = 0;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    recommendCalls++;
    return AgentRecommendation(
      propuestas: <AgentProposal>[
        AgentProposal(
          propuestaIds: const <String>['top-1', 'pantalon-1', 'z-tenis'],
          explicacion: 'Propuesta del asistente.',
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
  }) async => true;

  @override
  Future<bool> resetPreferences() async => true;

  @override
  Future<bool> undoFeedback() async {
    undoCalls++;
    final espera = compuerta;
    if (espera != null) {
      return espera.future;
    }
    return undoOk;
  }
}

Future<OutfitResultsViewModel> _vm(_Puerto puerto) async {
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
  return vm;
}

void main() {
  group('TASK-022/RF-326 — deshacer última valoración (ViewModel)', () {
    test(
      'éxito: mensaje claro, feedback limpio e instantánea intacta',
      () async {
        final puerto = _Puerto();
        final vm = await _vm(puerto);
        addTearDown(vm.dispose);
        await vm.mejorarConAsistente();
        await vm.valorarAsistente(1);
        expect(vm.feedbackEstado, EstadoAccionAsistente.enviado);

        final instantanea = vm.instantaneaIA;
        final recomendacion = vm.recomendacionIA;
        final locales = vm.propuestas.toList();

        await vm.deshacerUltimaValoracion();

        expect(puerto.undoCalls, 1);
        expect(vm.undoEstado, EstadoAccionAsistente.enviado);
        expect(vm.undoMensaje, 'Última valoración deshecha');
        expect(vm.feedbackEstado, EstadoAccionAsistente.inactivo);
        expect(vm.feedbackMensaje, isNull);
        expect(vm.instantaneaIA, same(instantanea));
        expect(vm.recomendacionIA, same(recomendacion));
        expect(vm.propuestas, locales);
        expect(vm.propuestaActual, isNotNull);
      },
    );

    test(
      'pesos reflejados: tras deshacer se invalida la caché del agente',
      () async {
        final puerto = _Puerto();
        final vm = await _vm(puerto);
        addTearDown(vm.dispose);

        await vm.mejorarConAsistente();
        expect(puerto.recommendCalls, 1);
        await vm.mejorarConAsistente();
        expect(puerto.recommendCalls, 1, reason: 'rebuild reutiliza la caché');

        await vm.deshacerUltimaValoracion();
        await vm.mejorarConAsistente();
        expect(
          puerto.recommendCalls,
          2,
          reason: 'los pesos recalculados exigen una consulta nueva',
        );
      },
    );

    test(
      'error: aviso comprensible sin borrar feedback ni instantánea',
      () async {
        final puerto = _Puerto(undoOk: false);
        final vm = await _vm(puerto);
        addTearDown(vm.dispose);
        await vm.mejorarConAsistente();
        await vm.valorarAsistente(-1);
        final instantanea = vm.instantaneaIA;
        final mensajeFeedback = vm.feedbackMensaje;

        await vm.deshacerUltimaValoracion();

        expect(vm.undoEstado, EstadoAccionAsistente.error);
        expect(vm.undoMensaje, contains('No pudimos'));
        expect(vm.undoMensaje, isNot(contains('503')));
        expect(vm.feedbackEstado, EstadoAccionAsistente.enviado);
        expect(vm.feedbackMensaje, mensajeFeedback);
        expect(vm.instantaneaIA, same(instantanea));
      },
    );

    test('anti-doble envío: una segunda petición en vuelo se ignora', () async {
      final puerto = _Puerto();
      final vm = await _vm(puerto);
      addTearDown(vm.dispose);
      await vm.mejorarConAsistente();
      puerto.compuerta = Completer<bool>();

      final primera = vm.deshacerUltimaValoracion();
      await vm.deshacerUltimaValoracion();
      expect(puerto.undoCalls, 1);
      expect(vm.undoEstado, EstadoAccionAsistente.enviando);

      puerto.compuerta!.complete(true);
      await primera;
      expect(vm.undoEstado, EstadoAccionAsistente.enviado);
      expect(puerto.undoCalls, 1);
    });
  });
}
