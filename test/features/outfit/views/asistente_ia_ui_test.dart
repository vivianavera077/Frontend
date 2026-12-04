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

class _PuertoFalso implements AgentRecommendationPort {
  _PuertoFalso(this.respuesta);

  @override
  Future<bool> undoFeedback() async => false;

  final AgentRecommendation? respuesta;
  int feedback = 0;
  int resets = 0;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async => respuesta;

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async {
    feedback++;
    return true;
  }

  @override
  Future<bool> resetPreferences() async {
    resets++;
    return true;
  }
}

Widget _app(OutfitResultsViewModel vm, {bool? showSource}) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: OutfitResultsScreen(
    argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
    viewModel: vm,
    showSourceIndicator: showSource,
  ),
);

OutfitResultsViewModel _vm(AgentRecommendationPort puerto) {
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
  return OutfitResultsViewModel(contexto: contexto, agentService: puerto);
}

AgentRecommendation _respuesta() => AgentRecommendation(
  propuestas: <AgentProposal>[
    AgentProposal(
      propuestaIds: const <String>['top', 'pantalon', 'z-tenis'],
      explicacion: 'Conjunto formado por tus prendas.',
    ),
  ],
  explicacion: 'Sugerencias ordenadas con tus valoraciones.',
  modeloVersion: 'v1',
);

void main() {
  group('TASK-020 — P19 ofrece el asistente sin sustituir el motor', () {
    testWidgets('sin servicio conserva las propuestas locales y avisa', (
      tester,
    ) async {
      final vm = _vm(_PuertoFalso(null));
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      final boton = find.byKey(const ValueKey('toggle-por-que'));
      expect(boton, findsOneWidget);
      await tester.ensureVisible(boton);
      await tester.tap(boton);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('aviso-recomendacion-local')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('aviso-recomendacion-local')),
            )
            .data,
        mensajeDegradacionAsistente,
      );
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
      expect(vm.propuestaActual, isNotNull);
    });

    testWidgets('con respuesta muestra sugerencias y permite valorar y reset', (
      tester,
    ) async {
      final puerto = _PuertoFalso(_respuesta());
      final vm = _vm(puerto);
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      final boton = find.byKey(const ValueKey('toggle-por-que'));
      await tester.ensureVisible(boton);
      await tester.tap(boton);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('por-que-este-look')), findsOneWidget);
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('explicacion-asistente-ia')),
        findsOneWidget,
      );

      final gusta = find.byKey(const ValueKey('valorar-asistente-positivo'));
      await tester.ensureVisible(gusta);
      await tester.tap(gusta);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirmar-valoracion')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
      expect(puerto.feedback, 1);

      final reset = find.byKey(const ValueKey('restablecer-preferencias'));
      await tester.ensureVisible(reset);
      await tester.tap(reset);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('confirmar-reset-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('confirmar-reset-confirm')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('estado-reset-asistente')),
        findsOneWidget,
      );
      expect(puerto.resets, 1);
      expect(vm.propuestaActual, isNotNull);
    });
  });

  group('TASK-020 — indicador temporal de QA del origen', () {
    testWidgets(
      'con flag y respuesta del agente muestra "Asistente inteligente"',
      (tester) async {
        final vm = _vm(_PuertoFalso(_respuesta()));
        await tester.pumpWidget(_app(vm, showSource: true));
        await tester.pumpAndSettle();

        final boton = find.byKey(const ValueKey('toggle-por-que'));
        await tester.ensureVisible(boton);
        await tester.tap(boton);
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('indicador-origen')), findsOneWidget);
        expect(find.text('Asistente inteligente'), findsOneWidget);
        expect(find.text('Modo local'), findsNothing);
        expect(vm.origenEsAgente, isTrue);
        expect(vm.propuestaActual, isNotNull);
      },
    );

    testWidgets('con flag y degradación muestra "Modo local"', (tester) async {
      final vm = _vm(_PuertoFalso(null));
      await tester.pumpWidget(_app(vm, showSource: true));
      await tester.pumpAndSettle();

      final boton = find.byKey(const ValueKey('toggle-por-que'));
      await tester.ensureVisible(boton);
      await tester.tap(boton);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('indicador-origen')), findsOneWidget);
      expect(find.text('Modo local'), findsOneWidget);
      expect(find.text('Asistente inteligente'), findsNothing);
      expect(vm.origenEsAgente, isFalse);
      expect(vm.propuestaActual, isNotNull);
    });

    testWidgets('sin flag no hay chip, semántica ni espacio reservado', (
      tester,
    ) async {
      final vm = _vm(_PuertoFalso(_respuesta()));
      await tester.pumpWidget(_app(vm, showSource: false));
      await tester.pumpAndSettle();

      final boton = find.byKey(const ValueKey('toggle-por-que'));
      await tester.ensureVisible(boton);
      await tester.tap(boton);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('indicador-origen')), findsNothing);
      expect(find.text('Asistente inteligente'), findsNothing);
      expect(find.text('Modo local'), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp('Origen de las sugerencias')),
        findsNothing,
      );
    });
  });
}
