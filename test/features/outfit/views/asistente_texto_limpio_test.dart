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

/// TASK-020 (limpieza visual): texto técnico de ejemplo para comprobar que la
/// interfaz no lo muestra aunque el backend lo envíe.
class _Puerto implements AgentRecommendationPort {
  _Puerto(this.respuesta);

  @override
  Future<bool> undoFeedback() async => false;

  final AgentRecommendation? respuesta;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async => respuesta;

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async => true;

  @override
  Future<bool> resetPreferences() async => true;
}

AgentRecommendation _respuestaRuidosa() => AgentRecommendation(
  propuestas: <AgentProposal>[
    AgentProposal(
      propuestaIds: const <String>['top', 'pantalon', 'z-tenis', 'extra-named'],
      explicacion: 'Conjunto formado por tus prendas.',
    ),
  ],
  explicacion:
      'No sustituimos el ancla ni añadimos piezas que no tengas. '
      'Es una recomendación basada en reglas, no un modelo generativo entrenado. '
      'Solo puedes formar una combinación con tu armario actual. '
      'Agrega más prendas para ver alternativas.',
  modeloVersion: 'v1',
);

Future<OutfitResultsViewModel> _abrir(
  WidgetTester tester,
  _Puerto puerto,
) async {
  final inventario = <Garment>[
    prendaMotor('top', categoria: 'blusas-tops', clima: 'templado'),
    prendaMotor('pantalon', categoria: 'pantalones', clima: 'templado'),
    prendaMotor(
      'z-tenis',
      categoria: 'calzado',
      subcategoria: 'tenis',
      clima: 'templado',
    ),
    prendaMotor(
      'z-tacones',
      categoria: 'calzado',
      subcategoria: 'tacones',
      clima: 'templado',
    ),
    Garment(
      id: 'extra-named',
      photoPath: 'u-1/extra-named.jpg',
      categoria: 'vestidos',
      nombreEtiqueta: 'Vestido midi floral',
      photoUrl: 'https://fotos.stylemate.test/extra-named.jpg',
      createdAt: DateTime(2026),
    ),
  ];
  final vm = OutfitResultsViewModel(
    contexto: OutfitContext(
      uid: 'u-1',
      fecha: DateTime(2026, 11, 22),
      ocasion: 'universidad',
      clima: 'templado',
      prendasElegibles: inventario,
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
  final boton = find.byKey(const ValueKey('toggle-por-que'));
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
  return vm;
}

void main() {
  group('TASK-020 — limpieza visual del panel del asistente', () {
    testWidgets('conserva el título y elimina texto técnico del agente', (
      tester,
    ) async {
      await _abrir(tester, _Puerto(_respuestaRuidosa()));

      expect(find.text('¿Por qué este look?'), findsOneWidget);
      final explicacion = tester
          .widget<Text>(find.byKey(const ValueKey('explicacion-asistente-ia')))
          .data!;
      expect(explicacion, contains('Solo puedes formar una combinación'));
      // Contrato v6: sin ellipsis; el texto envuelve y Semantics lo lee íntegro.
      expect(explicacion, isNot(endsWith('…')));
      for (final frase in <String>[
        'modelo generativo',
        'entrenado',
        'basada en reglas',
        'No sustituimos',
        'Explicación:',
        'Sugerencia del asistente',
        'v1',
      ]) {
        expect(find.textContaining(frase), findsNothing, reason: frase);
      }
    });

    testWidgets('nombre una sola vez, sin repetir la categoría equivalente', (
      tester,
    ) async {
      await _abrir(tester, _Puerto(_respuestaRuidosa()));

      final tarjeta = find.byKey(const ValueKey('sugerencia-asistente-0'));
      expect(tarjeta, findsOneWidget);
      expect(
        find.descendant(
          of: tarjeta,
          matching: find.text('Vestido midi floral'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tarjeta, matching: find.text('Vestidos')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: tarjeta,
          matching: find.textContaining('Categoría:'),
        ),
        findsNothing,
      );
    });

    testWidgets('botones y confirmaciones siguen accesibles', (tester) async {
      await _abrir(tester, _Puerto(_respuestaRuidosa()));

      for (final clave in <String>[
        'toggle-por-que',
        'valorar-asistente-positivo',
        'valorar-asistente-negativo',
        'restablecer-preferencias',
        'toggle-por-que',
      ]) {
        expect(find.byKey(ValueKey(clave)), findsOneWidget, reason: clave);
      }
      final gusta = find.byKey(const ValueKey('valorar-asistente-positivo'));
      await tester.ensureVisible(gusta);
      await tester.tap(gusta);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirmar-valoracion')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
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
    });

    testWidgets('aviso de degradación se conserva', (tester) async {
      await _abrir(tester, _Puerto(null));
      expect(
        find.byKey(const ValueKey('aviso-recomendacion-local')),
        findsOneWidget,
      );
      // El aviso honesto no atribuye al asistente las propuestas locales.
      expect(find.text(mensajeDegradacionAsistente), findsOneWidget);
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
      expect(find.byKey(const ValueKey('bloque-asistente-ia')), findsNothing);
    });
  });
}
