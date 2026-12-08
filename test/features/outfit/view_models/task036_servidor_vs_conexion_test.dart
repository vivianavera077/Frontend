import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';

import '../support/fakes_outfit_engine.dart';

/// TASK-036: el ViewModel elige el texto según la causa y nunca atribuye al
/// asistente las propuestas que siguen saliendo del motor local.
class _Puerto implements AgentRecommendationPort {
  _Puerto({this._error, AgentRecommendation? respuesta})
    : _respuesta =
          respuesta ??
          AgentRecommendation(
            propuestas: <AgentProposal>[
              AgentProposal(
                propuestaIds: const <String>['top-1', 'pantalon-1', 'z-tenis'],
              ),
            ],
            explicacion: 'Con tus prendas disponibles.',
          );

  Object? _error;
  AgentRecommendation? _respuesta;
  bool responderVacio = false;
  int llamadas = 0;

  void fallarCon(Object error) => _error = error;

  void recuperarCon(AgentRecommendation respuesta) {
    _error = null;
    _respuesta = respuesta;
  }

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    llamadas++;
    if (_error != null) {
      throw _error!;
    }
    return responderVacio ? null : _respuesta;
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
  group('TASK-036 — servidor vs conexión en el ViewModel', () {
    test(
      'error del servidor: texto propio, fallback honesto y sin atribución',
      () async {
        final puerto = _Puerto(error: const AgentServerException());
        final vm = _vm(puerto);
        await vm.generar();
        final locales = vm.propuestas.toList();
        final semilla = vm.semilla;

        await vm.mejorarConAsistente();

        expect(vm.avisoErrorAsistente, mensajeErrorServidorAsistente);
        expect(vm.avisoErrorAsistente, isNot(mensajeErrorConexionAsistente));
        expect(vm.avisoFallbackAsistente, mensajeDegradacionAsistente);
        expect(vm.origenEsAgente, isFalse);
        expect(vm.recomendacionIA, isNull);
        expect(vm.instantaneaIA, isNull);
        expect(vm.propuestas, locales);
        expect(vm.semilla, semilla);
        expect(vm.bloqueadoIA, isFalse);
        expect(vm.notaIA, mensajeDegradacionAsistente);
      },
    );

    test('error de conexión: texto acordado distinto del servidor', () async {
      final vm = _vm(_Puerto(error: const AgentConnectionException()));
      await vm.generar();

      await vm.mejorarConAsistente();

      expect(vm.avisoErrorAsistente, mensajeErrorConexionAsistente);
      expect(vm.avisoErrorAsistente, isNot(mensajeErrorServidorAsistente));
      expect(vm.avisoFallbackAsistente, mensajeDegradacionAsistente);
      expect(vm.origenEsAgente, isFalse);
    });

    test(
      '429 conserva su texto y no se presenta como error de servidor',
      () async {
        final vm = _vm(_Puerto(error: const AgentRateLimited(12)));
        await vm.generar();

        await vm.mejorarConAsistente();

        expect(
          vm.notaIA,
          'Recomendación local: el asistente no está disponible ahora.',
        );
        expect(vm.avisoErrorAsistente, isNull);
        expect(vm.segundosRestantes, greaterThan(0));
        expect(vm.origenEsAgente, isFalse);
      },
    );

    test(
      'respuesta nula degrada sin nota de conexión ni de servidor',
      () async {
        final puerto = _Puerto()..responderVacio = true;
        final vm = _vm(puerto);
        await vm.generar();

        await vm.mejorarConAsistente();

        expect(vm.avisoErrorAsistente, isNull);
        expect(vm.avisoFallbackAsistente, mensajeDegradacionAsistente);
        expect(vm.notaIA, mensajeDegradacionAsistente);
        expect(vm.origenEsAgente, isFalse);
      },
    );

    test(
      'reintentar tras error del servidor es explícito y puede recuperarse',
      () async {
        final puerto = _Puerto(error: const AgentServerException());
        final vm = _vm(puerto);
        await vm.generar();

        await vm.mejorarConAsistente();
        expect(puerto.llamadas, 1);
        expect(vm.avisoErrorAsistente, mensajeErrorServidorAsistente);

        // El ViewModel no reintenta solo: solo la acción del usuario lo hace.
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(puerto.llamadas, 1);

        puerto.recuperarCon(
          AgentRecommendation(
            propuestas: <AgentProposal>[
              AgentProposal(
                propuestaIds: const <String>['top-1', 'pantalon-1', 'z-tenis'],
              ),
            ],
          ),
        );
        await vm.reintentarAsistente();

        expect(puerto.llamadas, 2);
        expect(vm.avisoErrorAsistente, isNull);
        expect(vm.avisoFallbackAsistente, isNull);
        expect(vm.origenEsAgente, isTrue);
      },
    );

    test(
      'error del servidor gana al aviso de recomendación incompleta',
      () async {
        final puerto = _Puerto(
          respuesta: AgentRecommendation(
            propuestas: <AgentProposal>[
              AgentProposal(
                propuestaIds: const <String>[
                  'prenda-inexistente',
                  'top-1',
                  'pantalon-1',
                ],
              ),
            ],
          ),
        );
        final vm = _vm(puerto);
        await vm.generar();

        await vm.mejorarConAsistente();
        vm.usarRecomendacion(vm.instantaneaIA!.propuestas.first);
        expect(vm.mensajeUsarOutfit, mensajeUsarIncompleta);

        puerto.fallarCon(const AgentServerException());
        await vm.actualizarSugerencias();

        expect(vm.avisoErrorAsistente, mensajeErrorServidorAsistente);
        expect(vm.mensajeUsarOutfit, isNull);
        // Error transitorio: el ViewModel conserva la instantánea previa
        // (documentado en su manejo de AgentServerException), por lo que el
        // origen visible sigue siendo el agente.
        expect(vm.origenEsAgente, isTrue);
      },
    );
  });
}
