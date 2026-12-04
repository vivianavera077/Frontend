import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/models/maquillaje.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

final Maquillaje _maquillaje = Maquillaje(
  look: const LookMaquillaje(
    id: 'natural',
    nombre: 'Natural',
    explicacion: 'Look natural para universidad con tus colores claros.',
  ),
  labiales: const <MuestraLabial>[
    MuestraLabial(nombre: 'Nude rosado', color: '#D9A38B'),
  ],
  sombras: const <MuestraSombra>[
    MuestraSombra(nombre: 'Beige cálido', color: '#D7C4A3'),
  ],
  consejo: 'Puedes omitirlo sin afectar tu outfit.',
  general: true,
  reglasVersion: 1,
);

class _PuertoConMaquillaje implements AgentRecommendationPort {
  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    return AgentRecommendation(
      propuestas: <AgentProposal>[
        AgentProposal(
          propuestaIds: const <String>['top', 'pantalon', 'zapatos'],
          explicacion: 'Con tus prendas disponibles.',
        ),
      ],
      maquillaje: _maquillaje,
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

OutfitContext _contexto() => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 28),
  ocasion: 'universidad',
  clima: 'templado',
  incluirMaquillaje: true,
  prendasElegibles: <Garment>[
    prendaMotor('top', categoria: 'blusas-tops', clima: 'templado'),
    prendaMotor('pantalon', categoria: 'pantalones', clima: 'templado'),
    prendaMotor(
      'zapatos',
      categoria: 'calzado',
      subcategoria: 'tenis',
      clima: 'templado',
    ),
  ],
);

Widget _app(OutfitResultsViewModel vm) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: OutfitResultsScreen(
    argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
    viewModel: vm,
  ),
);

/// Bombas acotadas: evita `pumpAndSettle` indefinido si la pantalla mantiene
/// animaciones propias del asistente. Suficiente para el `Future.delayed(0)`
/// de `generar()` y para el `_emit()` de la consulta simulada.
Future<void> _bombas(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 10));
  await tester.pump(const Duration(milliseconds: 10));
}

OutfitResultsViewModel _vm() => OutfitResultsViewModel(
  contexto: _contexto(),
  agentService: _PuertoConMaquillaje(),
);

void main() {
  group('TASK-051 — P19: sección de maquillaje', () {
    testWidgets(
      'muestra look, muestras legibles, consejo y distintivo general',
      (tester) async {
        final vm = _vm();
        addTearDown(vm.dispose);
        await tester.pumpWidget(_app(vm));
        await _bombas(tester);
        await vm.mejorarConAsistente();
        await _bombas(tester);

        expect(vm.propuestaActual!.maquillaje, _maquillaje);
        expect(
          find.byKey(const ValueKey('seccion-maquillaje')),
          findsOneWidget,
        );
        expect(find.text('Natural'), findsWidgets);
        expect(
          find.byKey(const ValueKey('maquillaje-opcional')),
          findsOneWidget,
        );
        expect(
          find.text('Look natural para universidad con tus colores claros.'),
          findsOneWidget,
        );
        expect(find.text('Nude rosado'), findsOneWidget);
        expect(find.text('Beige cálido'), findsOneWidget);
        expect(
          find.text('Puedes omitirlo sin afectar tu outfit.'),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(RegExp('Labial Nude rosado')),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(RegExp('Sombra Beige cálido')),
          findsOneWidget,
        );
        expect(find.textContaining('selfie'), findsNothing);
        expect(find.textContaining('cámara'), findsNothing);
      },
    );

    testWidgets('a 320 dp con fuente ampliada el texto envuelve sin cortarse', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(
        () => tester.platformDispatcher.clearTextScaleFactorTestValue(),
      );
      final vm = _vm();
      addTearDown(vm.dispose);
      await tester.pumpWidget(_app(vm));
      await _bombas(tester);
      await vm.mejorarConAsistente();
      await _bombas(tester);
      expect(tester.takeException(), isNull);

      for (final texto in <String>[
        'Look natural para universidad con tus colores claros.',
        'Nude rosado',
        'Beige cálido',
      ]) {
        final parrafo = tester.renderObject<RenderParagraph>(find.text(texto));
        expect(
          parrafo.size.width,
          lessThanOrEqualTo(parrafo.constraints.maxWidth + 0.5),
          reason: '«$texto» no debe cortarse a 320 dp',
        );
      }
    });

    testWidgets('sin maquillaje conserva el consejo genérico de regresión', (
      tester,
    ) async {
      final vm = OutfitResultsViewModel(contexto: _contexto());
      addTearDown(vm.dispose);
      await tester.pumpWidget(_app(vm));
      await _bombas(tester);

      expect(vm.propuestaActual!.maquillaje, isNull);
      expect(find.byKey(const ValueKey('seccion-maquillaje')), findsNothing);
      expect(find.byKey(const ValueKey('consejo-maquillaje')), findsOneWidget);
    });
  });
}
