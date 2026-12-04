import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';

import '../support/fakes_outfit_engine.dart';

class FakeAgentPort implements AgentRecommendationPort {
  FakeAgentPort({this.respuesta, this.feedbackOk = true, this.resetOk = true});

  @override
  Future<bool> undoFeedback() async => false;

  AgentRecommendation? respuesta;
  bool feedbackOk;
  bool resetOk;

  int recommendCalls = 0;
  int feedbackCalls = 0;
  int resetCalls = 0;
  Map<String, dynamic>? ultimoContexto;
  String? ultimoPropuestaId;
  int? ultimaValoracion;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    recommendCalls++;
    ultimoContexto = contexto;
    return respuesta;
  }

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async {
    feedbackCalls++;
    ultimoPropuestaId = propuestaId;
    ultimaValoracion = valoracion;
    return feedbackOk;
  }

  @override
  Future<bool> resetPreferences() async {
    resetCalls++;
    return resetOk;
  }
}

AgentRecommendation _ejemplo() => AgentRecommendation(
  propuestas: <AgentProposal>[
    AgentProposal(
      propuestaIds: const <String>['top-1', 'pantalon-1', 'z-tenis'],
      explicacion: 'Propuesta del asistente.',
      razones: const <String>['Prenda real.'],
    ),
  ],
  explicacion: 'Sugerencias ordenadas con tus valoraciones.',
  modeloVersion: 'v1',
);

Future<OutfitResultsViewModel> _vm(FakeAgentPort puerto) async {
  final inventario = inventarioMotor();
  final contexto = OutfitContext(
    uid: 'u-1',
    fecha: DateTime(2026, 11, 22),
    ocasion: 'universidad',
    clima: 'templado',
    prendasElegibles: inventario,
  );
  final vm = OutfitResultsViewModel(contexto: contexto, agentService: puerto);
  await vm.generar();
  return vm;
}

void main() {
  group('TASK-020 — asistente opcional en P19', () {
    test(
      'sin respuesta del servicio degrada al motor local sin error',
      () async {
        final puerto = FakeAgentPort(respuesta: null);
        final vm = await _vm(puerto);
        final locales = vm.propuestas.toList();

        await vm.mejorarConAsistente();

        expect(puerto.recommendCalls, 1);
        expect(vm.recomendacionIA, isNull);
        expect(vm.notaIA, mensajeDegradacionAsistente);
        expect(vm.propuestas, locales);
        expect(vm.propuestaActual, isNotNull);
      },
    );

    test(
      'con respuesta muestra sugerencias sin sustituir las propuestas',
      () async {
        final puerto = FakeAgentPort(respuesta: _ejemplo());
        final vm = await _vm(puerto);
        final locales = vm.propuestas.toList();

        await vm.mejorarConAsistente();

        expect(vm.recomendacionIA, isNotNull);
        expect(vm.notaIA, 'Sugerencias ordenadas con tus valoraciones.');
        expect(vm.propuestas, locales);
        expect(puerto.ultimoContexto!['modo'], 'completo');
        expect(puerto.ultimoContexto!['ocasion'], 'universidad');
        expect(puerto.ultimoContexto!.containsKey('userId'), isFalse);
      },
    );

    test(
      'feedback explícito (+1/-1) con estados carga, éxito y error',
      () async {
        final puerto = FakeAgentPort(respuesta: _ejemplo());
        final vm = await _vm(puerto);
        await vm.mejorarConAsistente();
        final id = vm.recomendacionIA!.propuestas.first.id;

        await vm.valorarAsistente(1);

        expect(puerto.feedbackCalls, 1);
        expect(puerto.ultimoPropuestaId, id);
        expect(puerto.ultimaValoracion, 1);
        expect(vm.feedbackEstado, EstadoAccionAsistente.enviado);
        expect(vm.feedbackMensaje, contains('Gracias'));

        puerto.feedbackOk = false;
        await vm.valorarAsistente(-1);
        expect(vm.feedbackEstado, EstadoAccionAsistente.error);
        expect(vm.feedbackMensaje, contains('No pudimos'));

        // Valoraciones no válidas no llegan al servicio.
        await vm.valorarAsistente(0);
        expect(puerto.feedbackCalls, 2);
      },
    );

    test('restablecer preferencias con estados éxito y error', () async {
      final puerto = FakeAgentPort(respuesta: _ejemplo());
      final vm = await _vm(puerto);
      await vm.mejorarConAsistente();

      await vm.restablecerPreferencias();
      expect(puerto.resetCalls, 1);
      expect(vm.resetEstado, EstadoAccionAsistente.enviado);
      expect(vm.resetMensaje, contains('restablecidas'));

      puerto.resetOk = false;
      await vm.restablecerPreferencias();
      expect(vm.resetEstado, EstadoAccionAsistente.error);
      expect(vm.resetMensaje, contains('No pudimos'));
    });

    test(
      'generar, avanzar y cambiar pieza NO envían feedback ni registran uso',
      () async {
        final puerto = FakeAgentPort(respuesta: _ejemplo());
        final vm = await _vm(puerto);

        await vm.generar();
        vm.siguiente();
        vm.cambiarPiezaDelRol(RolPrenda.calzado);

        expect(puerto.recommendCalls, 0);
        expect(puerto.feedbackCalls, 0);
        expect(puerto.resetCalls, 0);
        expect(vm.recomendacionIA, isNull);
      },
    );
  });
}
