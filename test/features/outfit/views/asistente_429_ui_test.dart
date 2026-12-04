import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

class _Puerto implements AgentRecommendationPort {
  _Puerto({this.respuesta, this.limite});

  @override
  Future<bool> undoFeedback() async => false;

  final AgentRecommendation? respuesta;
  final AgentRateLimited? limite;
  int llamadas = 0;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    llamadas++;
    final espera = limite;
    if (espera != null) {
      throw espera;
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
}

Widget _app(OutfitResultsViewModel vm) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: OutfitResultsScreen(
    argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
    viewModel: vm,
  ),
);

OutfitResultsViewModel _vm(
  AgentRecommendationPort puerto, {
  DateTime Function()? reloj,
}) {
  final inventario = <Garment>[
    prendaMotor('top', categoria: 'blusas-tops'),
    prendaMotor('pantalon', categoria: 'pantalones'),
    prendaMotor('z-tenis', categoria: 'calzado', subcategoria: 'tenis'),
    prendaMotor('z-tacones', categoria: 'calzado', subcategoria: 'tacones'),
  ];
  final contexto = OutfitContext(
    uid: 'u-1',
    fecha: DateTime(2026, 11, 22),
    ocasion: 'universidad',
    clima: 'templado',
    prendasElegibles: inventario,
  );
  return OutfitResultsViewModel(
    contexto: contexto,
    agentService: puerto,
    reloj: reloj,
  );
}

AgentRecommendation _respuesta() => AgentRecommendation(
  propuestas: <AgentProposal>[
    AgentProposal(
      propuestaIds: const <String>['top', 'pantalon', 'z-tenis'],
      explicacion: 'Conjunto formado por tus prendas.',
    ),
  ],
  explicacion: 'Sugerencias ordenadas con tus valoraciones.',
);

void main() {
  group('TASK-020 (429) — P19 espera sin mensajes técnicos', () {
    testWidgets(
      'fallo 429: fallback local honesto y sin reintentos automáticos',
      (tester) async {
        var ahora = DateTime(2026, 11, 22, 10, 0, 0);
        final puerto = _Puerto(limite: const AgentRateLimited(15));
        final vm = _vm(puerto, reloj: () => ahora);
        await tester.pumpWidget(_app(vm));
        await tester.pumpAndSettle();

        // La generación consulta al agente una sola vez, sin botón independiente.
        expect(puerto.llamadas, 1);
        expect(
          find.byKey(const ValueKey('aviso-recomendacion-local')),
          findsOneWidget,
        );
        expect(find.text(mensajeDegradacionAsistente), findsOneWidget);
        expect(vm.bloqueadoIA, isTrue);
        for (final texto in tester.widgetList<Text>(find.byType(Text))) {
          expect(texto.data, isNot(contains('429')));
          expect(texto.data!.toLowerCase(), isNot(contains('rate limit')));
        }
        expect(
          find.byKey(const ValueKey('mejorar-con-asistente')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('actualizar-sugerencias')),
          findsNothing,
        );

        ahora = ahora.add(const Duration(seconds: 3));
        await tester.pump(const Duration(seconds: 3));
        expect(puerto.llamadas, 1);
        expect(vm.segundosRestantes, 12);

        ahora = ahora.add(const Duration(seconds: 13));
        await tester.pump(const Duration(seconds: 13));
        expect(vm.bloqueadoIA, isFalse);
        expect(puerto.llamadas, 1, reason: 'el temporizador nunca reintenta');
        vm.dispose();
      },
    );

    testWidgets('respuesta correcta: una sola consulta y panel discreto', (
      tester,
    ) async {
      final puerto = _Puerto(respuesta: _respuesta());
      final vm = _vm(puerto);
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      expect(puerto.llamadas, 1);
      final panel = find.byKey(const ValueKey('toggle-por-que'));
      await tester.ensureVisible(panel);
      await tester.tap(panel);
      await tester.pumpAndSettle();
      expect(puerto.llamadas, 1, reason: 'abrir el panel no consulta de nuevo');
      expect(find.byKey(const ValueKey('por-que-este-look')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('actualizar-sugerencias')),
        findsNothing,
      );
      expect(find.textContaining('429'), findsNothing);
    });
  });
}
