import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/generate_outfit_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';
import '../support/fakes_outfit_engine.dart';

Future<OutfitGenerationViewModel> _vm() async {
  final armario = WardrobeViewModel(
    garmentService: FakeOutfitGarmentService(const <Garment>[]),
    uid: 'u-1',
  );
  await armario.load();
  return OutfitGenerationViewModel(uid: 'u-1', wardrobe: armario);
}

class _PuertoSinMaquillaje implements AgentRecommendationPort {
  Map<String, dynamic>? contextoRecibido;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    contextoRecibido = contexto;
    return AgentRecommendation(
      propuestas: <AgentProposal>[
        AgentProposal(propuestaIds: const <String>['g-top']),
      ],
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

void main() {
  group('TASK-051 — P18: incluir sugerencia de maquillaje', () {
    test('contexto nace apagado, se activa y copyWith lo preserva', () async {
      final contexto = OutfitContext(
        uid: 'u-1',
        prendasElegibles: const <Garment>[],
      );
      expect(contexto.incluirMaquillaje, isFalse);
      expect(contexto.toPayload()['incluirMaquillaje'], isFalse);

      final activado = contexto.copyWith(incluirMaquillaje: true);
      expect(activado.incluirMaquillaje, isTrue);
      expect(contexto.incluirMaquillaje, isFalse, reason: 'no muta');

      final vm = await _vm();
      addTearDown(vm.dispose);
      expect(vm.incluirMaquillaje, isFalse);
      vm.setIncluirMaquillaje(true);
      expect(vm.contexto.incluirMaquillaje, isTrue);
      expect(vm.contexto.toPayload()['incluirMaquillaje'], isTrue);
      expect(vm.incluirAccesorios, isFalse);
      expect(vm.incluirCartera, isFalse);
      expect(vm.incluirChaqueta, isNull);
    });

    testWidgets(
      'interruptor visible, desactivado por defecto e independiente',
      (tester) async {
        final vm = await _vm();
        addTearDown(vm.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: StyleMateTheme.light(),
            home: GenerateOutfitScreen(viewModel: vm),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Incluir sugerencia de maquillaje'), findsOneWidget);
        final interruptor = find.byKey(const ValueKey('incluir-maquillaje'));
        expect(interruptor, findsOneWidget);
        // TASK-150: el interruptor vive dentro de StyleMateToggleRow, que
        // envuelve el SwitchListTile; la clave se conserva en el call site.
        SwitchListTile switchDe(Finder fila) => tester.widget<SwitchListTile>(
          find.descendant(of: fila, matching: find.byType(SwitchListTile)),
        );
        expect(switchDe(interruptor).value, isFalse);

        await tester.ensureVisible(interruptor);
        await tester.tap(interruptor);
        await tester.pumpAndSettle();
        expect(vm.incluirMaquillaje, isTrue);
        expect(switchDe(interruptor).value, isTrue);
        expect(vm.incluirAccesorios, isFalse);
        expect(vm.incluirCartera, isFalse);
        expect(vm.contexto.toPayload()['incluirMaquillaje'], isTrue);
      },
    );

    test(
      'el contexto enviado al agente lleva la señal y ningún dato biométrico',
      () async {
        final puerto = _PuertoSinMaquillaje();
        final prendas = <Garment>[
          prendaMotor('g-top', categoria: 'blusas-tops'),
          prendaMotor('g-pantalon', categoria: 'pantalones'),
          prendaMotor('g-zapato', categoria: 'calzado', subcategoria: 'tenis'),
        ];
        final contexto = OutfitContext(
          uid: 'u-1',
          fecha: DateTime(2026, 11, 22),
          ocasion: 'universidad',
          clima: 'templado',
          prendasElegibles: prendas,
          incluirMaquillaje: true,
        );
        final vm = OutfitResultsViewModel(
          contexto: contexto,
          agentService: puerto,
        );
        addTearDown(vm.dispose);
        await vm.generar();
        await vm.mejorarConAsistente();

        expect(puerto.contextoRecibido, isNotNull);
        expect(puerto.contextoRecibido!['incluirMaquillaje'], isTrue);
        final texto = puerto.contextoRecibido.toString().toLowerCase();
        expect(texto, isNot(contains('tonopiel')));
        expect(texto, isNot(contains('tono_piel')));
        expect(texto, isNot(contains('selfie')));
      },
    );
  });
}
