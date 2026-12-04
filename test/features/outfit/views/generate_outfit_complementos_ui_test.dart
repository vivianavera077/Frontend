import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/data/location_provider.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/outfit/views/generate_outfit_screen.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';
import '../support/fakes_clima.dart';

Widget _app(OutfitGenerationViewModel vm) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: GenerateOutfitScreen(viewModel: vm),
);

void main() {
  testWidgets(
    'P18 avisa si el tipo de cartera elegido dejó de estar disponible',
    (tester) async {
      final servicio = FakeOutfitGarmentService([
        prendaCategoria('ca-1', categoria: 'carteras', subcategoria: 'Bolso'),
      ]);
      final armario = WardrobeViewModel(garmentService: servicio, uid: 'u-1');
      await armario.load();
      final vm = OutfitGenerationViewModel(
        uid: 'u-1',
        wardrobe: armario,
        locationProvider: FakeLocation(
          const LocationResult(status: LocationStatus.denegada),
        ),
        weatherFetcher: FakeWeather(null),
      );
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      vm.setIncluirCartera(true);
      vm.setTipoCartera('bolso');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sin-carteras-de-tipo')), findsNothing);

      // La cartera sigue en el armario, pero ahora es de otro tipo real.
      servicio.rows
        ..clear()
        ..add(
          prendaCategoria(
            'ca-1',
            categoria: 'carteras',
            subcategoria: 'Mochila',
          ),
        );
      await armario.load();
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('sin-carteras-de-tipo')),
        findsOneWidget,
      );
      expect(
        find.text(
          'No hay carteras de ese tipo disponibles. Prueba con Cualquiera.',
        ),
        findsOneWidget,
      );
      expect(
        vm.tipoCartera,
        'bolso',
        reason: 'no se rehabilita automáticamente',
      );
      expect(tester.takeException(), isNull);
    },
  );
}
