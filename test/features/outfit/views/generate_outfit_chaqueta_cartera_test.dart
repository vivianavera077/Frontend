import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/outfit/views/generate_outfit_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';
import '../support/fakes_clima.dart';

Future<OutfitGenerationViewModel> _vm(List<Garment> prendas) async {
  final armario = WardrobeViewModel(
    garmentService: FakeOutfitGarmentService(prendas),
    uid: 'u-1',
  );
  await armario.load();
  return OutfitGenerationViewModel(uid: 'u-1', wardrobe: armario);
}

Widget _app(OutfitGenerationViewModel vm) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: GenerateOutfitScreen(viewModel: vm),
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('TASK-040 — controles de P18', () {
    testWidgets('«Incluir chaqueta» es tri-state con null por defecto', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final vm = await _vm(const <Garment>[]);
      addTearDown(vm.dispose);
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      ChoiceChip chip(String id) => tester.widget<ChoiceChip>(
        find.byKey(ValueKey<String>('chip-chaqueta-opcion-$id')),
      );

      expect(chip('auto').selected, isTrue);
      expect(vm.incluirChaqueta, isNull);

      await _tap(
        tester,
        find.byKey(const ValueKey<String>('chaqueta-opcion-si')),
      );
      expect(vm.incluirChaqueta, isTrue);
      expect(chip('si').selected, isTrue);

      await _tap(
        tester,
        find.byKey(const ValueKey<String>('chaqueta-opcion-no')),
      );
      expect(vm.incluirChaqueta, isFalse);

      await _tap(
        tester,
        find.byKey(const ValueKey<String>('chaqueta-opcion-auto')),
      );
      expect(vm.incluirChaqueta, isNull);
    });

    testWidgets('sin tipos reales se oculta el desplegable, no el toggle', (
      tester,
    ) async {
      final vm = await _vm(<Garment>[
        prendaCategoria('ca-1', categoria: 'carteras'),
      ]);
      addTearDown(vm.dispose);
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      vm.setIncluirCartera(true);
      await tester.pumpAndSettle();

      expect(find.text('Incluir cartera'), findsOneWidget);
      expect(find.byKey(const ValueKey('tipo-cartera')), findsNothing);
      expect(vm.incluirCartera, isTrue);
    });

    testWidgets('con tipos reales el desplegable sigue disponible', (
      tester,
    ) async {
      final vm = await _vm(<Garment>[
        prendaCategoria('ca-1', categoria: 'carteras', subcategoria: 'Bolso'),
      ]);
      addTearDown(vm.dispose);
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      vm.setIncluirCartera(true);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('tipo-cartera')), findsOneWidget);
    });
  });
}
