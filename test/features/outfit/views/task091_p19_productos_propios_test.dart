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

Maquillaje _maquillaje(String origen) => Maquillaje(
  look: const LookMaquillaje(
    id: 'natural',
    nombre: 'Natural',
    explicacion: 'Look acorde a tu outfit.',
  ),
  labiales: const <MuestraLabial>[
    MuestraLabial(nombre: 'Nude', color: '#D9A38B'),
  ],
  sombras: const <MuestraSombra>[
    MuestraSombra(nombre: 'Beige', color: '#D7C4A3'),
  ],
  origen: origen,
  productos: origen == 'propios'
      ? const <ProductoMaquillajeRecomendado>[
          ProductoMaquillajeRecomendado(
            id: 'prod-1',
            nombre: 'Labial cereza',
            categoria: 'labial',
            colorHex: '#B23A48',
            tonos: <String>['Cereza'],
            fotoPath: 'u-1/foto.jpg',
          ),
        ]
      : const <ProductoMaquillajeRecomendado>[],
);

class _Puerto implements AgentRecommendationPort {
  _Puerto(this.maquillaje, this.contextoVisto);

  final Maquillaje maquillaje;
  Map<String, dynamic>? contextoVisto;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    contextoVisto = contexto;
    return AgentRecommendation(
      propuestas: <AgentProposal>[
        AgentProposal(
          propuestaIds: const <String>['top', 'pantalon', 'zapatos'],
          explicacion: 'Con tus prendas reales.',
        ),
      ],
      maquillaje: maquillaje,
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
  fecha: DateTime(2026, 11, 30),
  ocasion: 'universidad',
  clima: 'templado',
  incluirMaquillaje: true,
  usarMaquillajePropio: true,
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
    argumentos: OutfitResultadosArgumentos(contexto: _contexto()),
    viewModel: vm,
  ),
);

Future<void> _bombas(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 10));
  await tester.pump(const Duration(milliseconds: 10));
}

void main() {
  group('TASK-091 — P19 con contrato v7', () {
    testWidgets('origen propios muestra foto, nombre y tono del producto', (
      tester,
    ) async {
      final puerto = _Puerto(_maquillaje('propios'), null);
      final vm = OutfitResultsViewModel(
        contexto: _contexto(),
        agentService: puerto,
        resolverFotoMaquillaje: (path) async => 'https://firmado.local/foto',
      );
      addTearDown(vm.dispose);
      await tester.pumpWidget(_app(vm));
      await _bombas(tester);
      await vm.mejorarConAsistente();
      await _bombas(tester);

      expect(
        find.byKey(const ValueKey('maquillaje-productos-propios')),
        findsOneWidget,
      );
      expect(find.text('Tus productos'), findsOneWidget);
      expect(find.text('Labial cereza'), findsOneWidget);
      expect(find.text('Cereza'), findsWidgets);
      expect(
        find.byKey(const ValueKey('maquillaje-origen-general')),
        findsNothing,
      );
      expect(find.textContaining('selfie'), findsNothing);
      expect(puerto.contextoVisto!['usarMaquillajePropio'], isTrue);
      expect(
        vm.maquillajeFotoUrls['u-1/foto.jpg'],
        'https://firmado.local/foto',
      );
    });

    testWidgets('origen general etiqueta la guía sin productos propios', (
      tester,
    ) async {
      final vm = OutfitResultsViewModel(
        contexto: _contexto(),
        agentService: _Puerto(_maquillaje('general'), null),
      );
      addTearDown(vm.dispose);
      await tester.pumpWidget(_app(vm));
      await _bombas(tester);
      await vm.mejorarConAsistente();
      await _bombas(tester);

      expect(
        find.byKey(const ValueKey('maquillaje-origen-general')),
        findsOneWidget,
      );
      expect(find.text('Guía cromática general'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('maquillaje-productos-propios')),
        findsNothing,
      );
      expect(find.text('Labial cereza'), findsNothing);
    });

    testWidgets('a 320 dp con fuente ampliada no hay desbordamiento', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

      final vm = OutfitResultsViewModel(
        contexto: _contexto(),
        agentService: _Puerto(_maquillaje('propios'), null),
      );
      addTearDown(vm.dispose);
      await tester.pumpWidget(_app(vm));
      await _bombas(tester);
      await vm.mejorarConAsistente();
      await _bombas(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
