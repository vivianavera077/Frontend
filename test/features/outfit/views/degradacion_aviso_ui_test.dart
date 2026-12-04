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

/// TASK-022/RF-327: red/401/503 y error de cálculo degradan al motor local.
class _Puerto implements AgentRecommendationPort {
  _Puerto({this.lanzaError = false});

  final bool lanzaError;
  int llamadas = 0;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    llamadas++;
    if (lanzaError) {
      throw StateError('AGENT_OUTPUT_INVALID: detalle interno');
    }
    return null;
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

Widget _app(OutfitResultsViewModel vm) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: OutfitResultsScreen(
    argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
    viewModel: vm,
  ),
);

OutfitResultsViewModel _vm(AgentRecommendationPort puerto) {
  final inventario = <Garment>[
    prendaMotor('top', categoria: 'blusas-tops'),
    prendaMotor('pantalon', categoria: 'pantalones'),
    prendaMotor('z-tenis', categoria: 'calzado', subcategoria: 'tenis'),
    prendaMotor('z-tacones', categoria: 'calzado', subcategoria: 'tacones'),
  ];
  return OutfitResultsViewModel(
    contexto: OutfitContext(
      uid: 'u-1',
      fecha: DateTime(2026, 11, 22),
      ocasion: 'universidad',
      clima: 'templado',
      prendasElegibles: inventario,
    ),
    agentService: puerto,
  );
}

const List<String> _tokensProhibidos = <String>[
  '401',
  '503',
  '429',
  'token',
  'jwt',
  'exception',
  'unavailable',
  'invalid',
  'detalle interno',
  'null',
];

void _sinDetallesTecnicos(WidgetTester tester) {
  for (final texto in tester.widgetList<Text>(find.byType(Text))) {
    final dato = (texto.data ?? '').toLowerCase();
    for (final token in _tokensProhibidos) {
      expect(dato, isNot(contains(token)), reason: 'token: $token');
    }
  }
}

void main() {
  group('TASK-022/RF-327 — aviso de degradación sin detalles técnicos', () {
    testWidgets('red/401/503: texto natural y propuestas del motor intactas', (
      tester,
    ) async {
      final puerto = _Puerto();
      final vm = _vm(puerto);
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();
      final locales = vm.propuestas.toList();

      final boton = find.byKey(const ValueKey('toggle-por-que'));
      await tester.ensureVisible(boton);
      await tester.tap(boton);
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('aviso-recomendacion-local')),
            )
            .data,
        mensajeDegradacionAsistente,
      );
      expect(vm.notaIA, mensajeDegradacionAsistente);
      _sinDetallesTecnicos(tester);
      expect(vm.propuestas, locales);
      expect(vm.propuestaActual, isNotNull);
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
      expect(vm.recomendacionIA, isNull);
      expect(vm.instantaneaIA, isNull);
    });

    testWidgets('sin reintentos automáticos tras rebuild ni otras acciones', (
      tester,
    ) async {
      final puerto = _Puerto();
      final vm = _vm(puerto);
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      final boton = find.byKey(const ValueKey('toggle-por-que'));
      await tester.ensureVisible(boton);
      await tester.tap(boton);
      await tester.pumpAndSettle();
      expect(puerto.llamadas, 1);

      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();
      expect(puerto.llamadas, 1, reason: 'un rebuild no reintenta');

      await _tapon(tester, 'otra-propuesta');
      expect(puerto.llamadas, 1);
      await _tapon(tester, 'toggle-por-que');
      expect(puerto.llamadas, 1, reason: 'abrir el panel no reintenta');
      expect(vm.propuestaActual, isNotNull);
    });

    testWidgets('error de cálculo usa el mismo aviso natural', (tester) async {
      final puerto = _Puerto(lanzaError: true);
      final vm = _vm(puerto);
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      final boton = find.byKey(const ValueKey('toggle-por-que'));
      await tester.ensureVisible(boton);
      await tester.tap(boton);
      await tester.pumpAndSettle();

      expect(vm.notaIA, mensajeDegradacionAsistente);
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('aviso-recomendacion-local')),
            )
            .data,
        mensajeDegradacionAsistente,
      );
      _sinDetallesTecnicos(tester);
      expect(vm.propuestaActual, isNotNull);
    });
  });
}

Future<void> _tapon(WidgetTester tester, String clave) async {
  final finder = find.byKey(ValueKey(clave));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
