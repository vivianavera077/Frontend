import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/data/location_provider.dart';
import 'package:stylemate/features/outfit/data/weather_service.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/outfit/views/generate_outfit_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';
import '../support/fakes_clima.dart';

Future<OutfitGenerationViewModel> _vm({
  required FakeLocation ubicacion,
  required FakeWeather clima,
  List<Garment> prendas = const [],
}) async {
  final armario = WardrobeViewModel(
    garmentService: FakeOutfitGarmentService(prendas),
    uid: 'u-1',
  );
  await armario.load();
  return OutfitGenerationViewModel(
    uid: 'u-1',
    wardrobe: armario,
    locationProvider: ubicacion,
    weatherFetcher: clima,
  );
}

Widget _app(OutfitGenerationViewModel vm) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: GenerateOutfitScreen(viewModel: vm),
);

/// La pantalla hace scroll: sin `ensureVisible` el tap cae fuera del viewport.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('P18B muestra opciones y atribución sin pedir permiso al abrir', (
    tester,
  ) async {
    final ubicacion = FakeLocation(
      const LocationResult(status: LocationStatus.denegada),
    );
    final vm = await _vm(ubicacion: ubicacion, clima: FakeWeather(null));
    await tester.pumpWidget(_app(vm));

    expect(find.text('Usar mi ubicación'), findsOneWidget);
    expect(find.text('Datos: Open-Meteo'), findsOneWidget);
    // TASK-051 añadió el interruptor opcional de maquillaje a los dos
    // históricos (accesorios y cartera): P18 abre con tres switches.
    expect(find.byType(Switch), findsNWidgets(3));
    expect(ubicacion.llamadas, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('denegación muestra mensaje breve y no bloquea el formulario', (
    tester,
  ) async {
    final ubicacion = FakeLocation(
      const LocationResult(status: LocationStatus.denegada),
    );
    final vm = await _vm(ubicacion: ubicacion, clima: FakeWeather(null));
    await tester.pumpWidget(_app(vm));

    await _tap(tester, find.byKey(const ValueKey('usar-mi-ubicacion')));

    expect(ubicacion.llamadas, 1);
    expect(find.textContaining('No pudimos obtener el clima'), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);
    expect(vm.estadoClima, EstadoClima.error);
    expect(find.text('Buscar opciones'), findsOneWidget);
  });

  testWidgets('sugerencia se confirma desde la interfaz', (tester) async {
    final vm = await _vm(
      ubicacion: FakeLocation(
        LocationResult(
          status: LocationStatus.autorizada,
          latitud: 1,
          longitud: 2,
        ),
      ),
      clima: FakeWeather(
        const WeatherReading(temperatura: 18, precipitacion: 0, codigoWmo: 2),
      ),
    );
    await tester.pumpWidget(_app(vm));

    await _tap(tester, find.byKey(const ValueKey('usar-mi-ubicacion')));
    expect(
      find.textContaining('Sugerencia para tu zona: Templado'),
      findsOneWidget,
    );

    await _tap(tester, find.byKey(const ValueKey('confirmar-clima')));
    expect(vm.clima, 'templado');
    expect(find.textContaining('Sugerencia para tu zona'), findsNothing);
  });

  testWidgets('switches son independientes y objetivo táctil >= 48', (
    tester,
  ) async {
    final vm = await _vm(
      ubicacion: FakeLocation(
        const LocationResult(status: LocationStatus.denegada),
      ),
      clima: FakeWeather(null),
      prendas: [
        prendaCategoria('ac-1', categoria: 'accesorios'),
        prendaCategoria('ca-1', categoria: 'carteras', subcategoria: 'Bolso'),
      ],
    );
    await tester.pumpWidget(_app(vm));

    final switches = find.byType(Switch);
    final filas = find.byType(SwitchListTile);
    // El objetivo táctil real es la fila completa, no solo el pulgar.
    expect(tester.getSize(filas.at(0)).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(filas.at(0)).width, greaterThanOrEqualTo(48));
    expect(
      tester.getSize(find.byKey(const ValueKey('usar-mi-ubicacion'))).height,
      greaterThanOrEqualTo(48),
    );

    await _tap(tester, switches.at(0));
    expect(vm.incluirAccesorios, isTrue);
    expect(vm.incluirCartera, isFalse);

    await _tap(tester, switches.at(1));
    expect(vm.incluirAccesorios, isTrue);
    expect(vm.incluirCartera, isTrue);
    expect(find.byKey(const ValueKey('tipo-cartera')), findsOneWidget);

    vm.setOcasion('cita');
    vm.setClima('templado');
    await _tap(tester, find.widgetWithText(FilledButton, 'Buscar opciones'));
    expect(find.text('Incluidos'), findsOneWidget);
    expect(find.text('Incluida'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
