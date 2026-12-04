import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';

import '../support/fakes_outfit_engine.dart';

/// TASK-021: puerto que captura el `contexto` real enviado a `sendFeedback`.
class _PuertoConTexto implements AgentRecommendationPort {
  _PuertoConTexto({this.feedbackOk = true});

  @override
  Future<bool> undoFeedback() async => false;

  final bool feedbackOk;

  int feedbackCalls = 0;
  Map<String, dynamic>? ultimoContexto;
  int? ultimaValoracion;
  Completer<bool>? compuerta;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async => AgentRecommendation(
    propuestas: <AgentProposal>[
      AgentProposal(
        propuestaIds: const <String>['top-1', 'pantalon-1', 'z-tenis'],
        razones: const <String>['Coincide con tu estilo'],
        explicacion: 'Propuesta del asistente.',
      ),
    ],
    explicacion: 'Sugerencias ordenadas con tus valoraciones.',
  );

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async {
    feedbackCalls++;
    ultimoContexto = Map<String, dynamic>.from(contexto);
    ultimaValoracion = valoracion;
    final espera = compuerta;
    if (espera != null) {
      return espera.future;
    }
    return feedbackOk;
  }

  @override
  Future<bool> resetPreferences() async => true;
}

Future<OutfitResultsViewModel> _vmListo(_PuertoConTexto puerto) async {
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
  expect(vm.recomendacionIA, isNotNull);
  return vm;
}

void main() {
  group('TASK-021 — motivo opcional en el feedback del asistente', () {
    test('los cuatro motivos del enum llegan dentro de contexto', () async {
      final puerto = _PuertoConTexto();
      final vm = await _vmListo(puerto);

      for (final motivo in <String>[
        'color',
        'estilo',
        'prenda',
        'repeticion',
      ]) {
        await vm.valorarAsistente(1, motivo: motivo);
        expect(puerto.ultimoContexto!['motivo'], motivo, reason: motivo);
      }
      expect(puerto.feedbackCalls, 4);
      // Los campos anteriores no se alteran.
      expect(puerto.ultimoContexto!['ocasion'], 'universidad');
      expect(puerto.ultimoContexto!['clima'], 'templado');
    });

    test('sin motivo el campo motivo NO se envía', () async {
      final puerto = _PuertoConTexto();
      final vm = await _vmListo(puerto);

      await vm.valorarAsistente(-1);

      expect(puerto.feedbackCalls, 1);
      expect(puerto.ultimoContexto!.containsKey('motivo'), isFalse);
      expect(puerto.ultimaValoracion, -1);
      expect(vm.feedbackEstado, EstadoAccionAsistente.enviado);
    });

    test('un motivo inventado tampoco se envía (evita 400)', () async {
      final puerto = _PuertoConTexto();
      final vm = await _vmListo(puerto);

      await vm.valorarAsistente(1, motivo: 'inventado');

      expect(puerto.feedbackCalls, 1);
      expect(puerto.ultimoContexto!.containsKey('motivo'), isFalse);
    });

    test(
      'anti-duplicado: una segunda valoración en vuelo se descarta',
      () async {
        final puerto = _PuertoConTexto();
        puerto.compuerta = Completer<bool>();
        final vm = await _vmListo(puerto);

        final primero = vm.valorarAsistente(1, motivo: 'color');
        final segundo = vm.valorarAsistente(-1, motivo: 'estilo');
        expect(vm.feedbackEstado, EstadoAccionAsistente.enviando);
        expect(puerto.feedbackCalls, 1);

        puerto.compuerta!.complete(true);
        await Future.wait<void>(<Future<void>>[primero, segundo]);
        expect(puerto.feedbackCalls, 1);
        expect(vm.feedbackEstado, EstadoAccionAsistente.enviado);
      },
    );

    test('si el envío falla avisa y conserva la recomendación', () async {
      final puerto = _PuertoConTexto(feedbackOk: false);
      final vm = await _vmListo(puerto);
      final antes = vm.recomendacionIA;

      await vm.valorarAsistente(1, motivo: 'prenda');

      expect(vm.feedbackEstado, EstadoAccionAsistente.error);
      expect(vm.feedbackMensaje, contains('No pudimos'));
      expect(vm.recomendacionIA, same(antes));
      expect(vm.propuestaActual, isNotNull);
    });
  });
}
