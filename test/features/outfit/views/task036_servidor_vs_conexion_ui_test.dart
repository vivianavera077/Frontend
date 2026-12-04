import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';

import '../support/fakes_outfit_engine.dart';

class _Puerto implements AgentRecommendationPort {
  _Puerto({required this.respuesta});

  final AgentRecommendation respuesta;
  Object? error;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    if (error != null) {
      throw error!;
    }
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

void main() {
  group('TASK-036 — contrato visual del error del servidor en P19', () {
    testWidgets(
      'el error del servidor gana al aviso de recomendación incompleta',
      (tester) async {
        final puerto = _Puerto(
          respuesta: AgentRecommendation(
            propuestas: <AgentProposal>[
              AgentProposal(
                propuestaIds: const <String>[
                  'prenda-inexistente',
                  'top-1',
                  'pantalon-1',
                ],
                explicacion: 'Incompleta a propósito.',
              ),
            ],
          ),
        );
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
        await tester.pumpWidget(
          MaterialApp(
            theme: StyleMateTheme.light(),
            home: OutfitResultsScreen(
              argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
              viewModel: vm,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final locales = vm.propuestas.toList();
        // El agente respondió: se aplica su propuesta sin nota de fallback.
        expect(vm.recomendacionIA, isNotNull);
        expect(find.text(mensajeDegradacionAsistente), findsNothing);
        expect(
          find.byKey(const ValueKey('aviso-recomendacion-local')),
          findsNothing,
        );

        puerto.error = const AgentServerException();
        await tester.pumpAndSettle();

        expect(find.text(mensajeErrorServidorAsistente), findsNothing);
        expect(find.text(mensajeErrorConexionAsistente), findsNothing);
        expect(find.text(mensajeDegradacionAsistente), findsNothing);
        expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
        expect(find.textContaining('500'), findsNothing);
        expect(find.textContaining('192.'), findsNothing);
        expect(vm.propuestas, locales);
        expect(vm.origenEsAgente, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
