import 'dart:async';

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

/// TASK-022/FE: interfaz de los cinco estados de valoración.
class _Puerto implements AgentRecommendationPort {
  _Puerto({this.feedbackOk = true});

  bool feedbackOk;
  bool undoOk = true;
  Completer<bool>? compuerta;

  int feedback = 0;
  int undo = 0;
  Map<String, dynamic>? ultimoContexto;
  int? ultimaValoracion;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async => AgentRecommendation(
    propuestas: <AgentProposal>[
      AgentProposal(
        propuestaIds: const <String>[
          'top-1',
          'pantalon-1',
          'z-tenis',
          'z-tacones',
        ],
        razones: const <String>['Coincide con tu estilo'],
        explicacion: 'Conjunto formado por tus prendas.',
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
    feedback++;
    ultimaValoracion = valoracion;
    ultimoContexto = Map<String, dynamic>.from(contexto);
    final espera = compuerta;
    if (espera != null) {
      return espera.future;
    }
    return feedbackOk;
  }

  @override
  Future<bool> resetPreferences() async => true;

  @override
  Future<bool> undoFeedback() async {
    undo++;
    return undoOk;
  }
}

Future<OutfitResultsViewModel> _abrir(
  WidgetTester tester,
  _Puerto puerto,
) async {
  final vm = OutfitResultsViewModel(
    contexto: OutfitContext(
      uid: 'u-1',
      fecha: DateTime(2026, 11, 22),
      ocasion: 'universidad',
      clima: 'templado',
      prendasElegibles: <Garment>[
        prendaMotor('top-1', categoria: 'blusas-tops', clima: 'templado'),
        prendaMotor('pantalon-1', categoria: 'pantalones', clima: 'templado'),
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
      ],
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

Future<void> _tapon(WidgetTester tester, String clave) async {
  final finder = find.byKey(ValueKey(clave));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('TASK-022/FE — cinco estados visibles de la valoración', () {
    testWidgets('estado 1: solo me gusta / no me gusta', (tester) async {
      final puerto = _Puerto();
      await _abrir(tester, puerto);

      expect(
        find.byKey(const ValueKey('valoracion-sin-valorar')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('valorar-asistente-positivo')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('valorar-asistente-negativo')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('motivo-color')), findsNothing);
      expect(
        find.byKey(const ValueKey('campo-comentario-valoracion')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('confirmar-valoracion')), findsNothing);
      expect(puerto.feedback, 0);
    });

    testWidgets('estado 2: me gusta con comentario y confirmación', (
      tester,
    ) async {
      final puerto = _Puerto();
      await _abrir(tester, puerto);

      await _tapon(tester, 'valorar-asistente-positivo');
      expect(
        find.byKey(const ValueKey('valoracion-preparando')),
        findsOneWidget,
      );
      expect(find.text('¿Qué te gustó?'), findsOneWidget);
      expect(find.byKey(const ValueKey('motivo-color')), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('campo-comentario-valoracion')),
        'Me encanta',
      );
      await tester.pumpAndSettle();
      await _tapon(tester, 'confirmar-valoracion');

      expect(puerto.feedback, 1);
      expect(puerto.ultimaValoracion, 1);
      expect(puerto.ultimoContexto!['comentario'], 'Me encanta');
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
      expect(
        find.text('¡Listo! Gracias por ayudarnos a mejorar.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('confirmar-valoracion')), findsNothing);
      expect(
        find.byKey(const ValueKey('deshacer-ultima-valoracion')),
        findsOneWidget,
      );
    });

    testWidgets('estado 3: no me gusta con motivo y comentario', (
      tester,
    ) async {
      final puerto = _Puerto();
      await _abrir(tester, puerto);

      await _tapon(tester, 'valorar-asistente-negativo');
      expect(find.text('¿Qué no te gustó?'), findsOneWidget);
      for (final id in <String>['color', 'estilo', 'prenda', 'repeticion']) {
        expect(find.byKey(ValueKey('motivo-$id')), findsOneWidget, reason: id);
      }
      await _tapon(tester, 'motivo-color');
      await tester.enterText(
        find.byKey(const ValueKey('campo-comentario-valoracion')),
        'El color no combine',
      );
      await tester.pumpAndSettle();
      await _tapon(tester, 'confirmar-valoracion');

      expect(puerto.feedback, 1);
      expect(puerto.ultimaValoracion, -1);
      expect(puerto.ultimoContexto!['motivo'], 'color');
      expect(puerto.ultimoContexto!['comentario'], 'El color no combine');
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
    });

    testWidgets('cancelar no guarda y vuelve al estado 1', (tester) async {
      final puerto = _Puerto();
      await _abrir(tester, puerto);

      await _tapon(tester, 'valorar-asistente-negativo');
      await _tapon(tester, 'motivo-prenda');
      await tester.enterText(
        find.byKey(const ValueKey('campo-comentario-valoracion')),
        'No me convence',
      );
      await tester.pumpAndSettle();
      await _tapon(tester, 'cancelar-valoracion');

      expect(puerto.feedback, 0);
      expect(
        find.byKey(const ValueKey('valoracion-sin-valorar')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('motivo-prenda')), findsNothing);
      final campo = find.byKey(const ValueKey('campo-comentario-valoracion'));
      expect(campo, findsNothing);
    });

    testWidgets('estado 4: no se puede valorar dos veces la misma', (
      tester,
    ) async {
      final puerto = _Puerto();
      await _abrir(tester, puerto);

      await _tapon(tester, 'valorar-asistente-positivo');
      await _tapon(tester, 'confirmar-valoracion');
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);

      // Un repintado no devuelve los botones de valoración.
      await tester.pump();
      expect(
        find.byKey(const ValueKey('valorar-asistente-positivo')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('motivo-color')), findsNothing);
      expect(puerto.feedback, 1);
    });

    testWidgets('deshacer la valoración restaura el estado 1', (tester) async {
      final puerto = _Puerto();
      await _abrir(tester, puerto);

      await _tapon(tester, 'valorar-asistente-positivo');
      await _tapon(tester, 'confirmar-valoracion');
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);

      await _tapon(tester, 'deshacer-ultima-valoracion');
      await _tapon(tester, 'confirmar-deshacer-confirm');

      expect(puerto.undo, 1);
      expect(
        find.byKey(const ValueKey('valoracion-sin-valorar')),
        findsOneWidget,
      );
    });

    testWidgets('estado 5: actualizar sin cambios conserva registrada', (
      tester,
    ) async {
      final puerto = _Puerto();
      await _abrir(tester, puerto);

      await _tapon(tester, 'valorar-asistente-positivo');
      await _tapon(tester, 'confirmar-valoracion');
      await _tapon(tester, 'toggle-por-que');

      // La mismaID ya valorada no se puede volver a valorar.
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('valorar-asistente-negativo')),
        findsNothing,
      );
      expect(puerto.feedback, 1);
    });

    testWidgets('error: reintentar conserva motivo y comentario', (
      tester,
    ) async {
      final puerto = _Puerto(feedbackOk: false);
      await _abrir(tester, puerto);

      await _tapon(tester, 'valorar-asistente-negativo');
      await _tapon(tester, 'motivo-estilo');
      await tester.enterText(
        find.byKey(const ValueKey('campo-comentario-valoracion')),
        'No encaja',
      );
      await tester.pumpAndSettle();
      await _tapon(tester, 'confirmar-valoracion');

      expect(puerto.feedback, 1);
      // «¿Por qué este look?» es la opción discreta del contrato v6.
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('estado-feedback-asistente')),
            )
            .data,
        contains('No pudimos'),
      );
      expect(
        find.byKey(const ValueKey('reintentar-valoracion')),
        findsOneWidget,
      );

      puerto.feedbackOk = true;
      await _tapon(tester, 'reintentar-valoracion');
      expect(puerto.feedback, 2);
      expect(puerto.ultimoContexto!['motivo'], 'estilo');
      expect(puerto.ultimoContexto!['comentario'], 'No encaja');
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
    });

    testWidgets('A/B: las tarjetas y la navegación siguen intactas', (
      tester,
    ) async {
      final puerto = _Puerto();
      await _abrir(tester, puerto);

      expect(
        find.byKey(const ValueKey('explicacion-asistente-ia')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('explicacion-asistente-ia')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('volver-generar-outfit')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('restablecer-preferencias')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('deshacer-ultima-valoracion')),
        findsOneWidget,
      );
    });
  });
}
