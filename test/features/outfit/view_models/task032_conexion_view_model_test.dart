import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';

import '../support/fakes_outfit_engine.dart';

/// TASK-032: el ViewModel distingue red caída de degradación, mantiene las
/// propuestas locales y nunca atribuye el fallback al asistente.
class _Puerto implements AgentRecommendationPort {
  _Puerto({this.fallaPrimero = false});

  final bool fallaPrimero;
  int llamadas = 0;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    llamadas++;
    if (fallaPrimero && llamadas == 1) {
      throw const AgentConnectionException();
    }
    return AgentRecommendation(
      propuestas: <AgentProposal>[
        AgentProposal(
          propuestaIds: const <String>['top-1', 'pantalon-1', 'z-tenis'],
        ),
      ],
      explicacion: 'Con tus prendas disponibles.',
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
  Future<bool> undoFeedback() async => false;
}

OutfitResultsViewModel _vm(AgentRecommendationPort puerto) =>
    OutfitResultsViewModel(
      contexto: OutfitContext(
        uid: 'u-1',
        fecha: DateTime(2026, 11, 22),
        ocasion: 'universidad',
        clima: 'templado',
        prendasElegibles: inventarioMotor(),
      ),
      agentService: puerto,
    );

void main() {
  group('TASK-032 — nota de conexión distinta en el ViewModel', () {
    test(
      'error de red conserva propuestas locales y no se atribuye al agente',
      () async {
        final vm = _vm(_Puerto(fallaPrimero: true));
        await vm.generar();
        final locales = vm.propuestas.toList();

        await vm.mejorarConAsistente();

        expect(vm.avisoErrorAsistente, mensajeErrorConexionAsistente);
        expect(
          vm.avisoFallbackAsistente,
          'Recomendación local: el asistente no está disponible ahora.',
        );
        expect(vm.origenEsAgente, isFalse);
        expect(vm.recomendacionIA, isNull);
        expect(vm.instantaneaIA, isNull);
        expect(vm.propuestas, locales);
        expect(vm.propuestaActual, isNotNull);
      },
    );

    test('degradación sin red lanzada no muestra error de conexión', () async {
      final vm = _vm(_Puerto());
      await vm.generar();
      // Respuesta sin propuestas: solo fallback, sin nota de conexión.
      final puertoVacio = _PuertoVacio();
      final otro = OutfitResultsViewModel(
        contexto: vm.contexto,
        agentService: puertoVacio,
      );
      await otro.generar();
      await otro.mejorarConAsistente();

      expect(otro.avisoErrorAsistente, isNull);
      expect(
        otro.avisoFallbackAsistente,
        'Recomendación local: el asistente no está disponible ahora.',
      );
      expect(otro.origenEsAgente, isFalse);
    });

    test(
      'reintentar vuelve a consultar sin regenerar ni tocar el armario',
      () async {
        final puerto = _Puerto(fallaPrimero: true);
        final vm = _vm(puerto);
        await vm.generar();
        final semilla = vm.semilla;
        final locales = vm.propuestas.toList();

        await vm.mejorarConAsistente();
        expect(puerto.llamadas, 1);
        await vm.reintentarAsistente();

        expect(puerto.llamadas, 2);
        expect(vm.semilla, semilla);
        expect(vm.propuestas.first, locales.first);
        expect(vm.avisoErrorAsistente, isNull);
        expect(vm.avisoFallbackAsistente, isNull);
        expect(vm.origenEsAgente, isTrue);
      },
    );
  });
}

class _PuertoVacio implements AgentRecommendationPort {
  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async => null;

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async => false;

  @override
  Future<bool> resetPreferences() async => false;

  @override
  Future<bool> undoFeedback() async => false;
}
