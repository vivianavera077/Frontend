import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/data/location_provider.dart';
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
  return OutfitGenerationViewModel(
    uid: 'u-1',
    wardrobe: armario,
    locationProvider: FakeLocation(
      const LocationResult(status: LocationStatus.denegada),
    ),
    weatherFetcher: FakeWeather(null),
  );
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
  testWidgets('P18: el tope de accesorios nace en uno y puede subir a tres', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final vm = await _vm(<Garment>[
      prendaCategoria('ac-1', categoria: 'accesorios', subcategoria: 'Reloj'),
    ]);
    addTearDown(vm.dispose);
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('accesorios-max-1')), findsNothing);
    expect(vm.maxAccesorios, 1);

    await _tap(tester, find.text('Incluir accesorios'));
    expect(find.byKey(const ValueKey('accesorios-max-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('accesorios-max-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('accesorios-max-3')), findsOneWidget);

    ChoiceChip chip(String id) => tester.widget<ChoiceChip>(
      find.byKey(ValueKey<String>('chip-accesorios-max-$id')),
    );
    expect(chip('1').selected, isTrue);
    await _tap(tester, find.byKey(const ValueKey('accesorios-max-3')));
    expect(vm.maxAccesorios, 3);
    expect(chip('3').selected, isTrue);
    expect(vm.contexto.maxAccesorios, 3);
  });
}
