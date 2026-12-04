import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/outfit/views/generate_outfit_screen.dart';
import 'package:stylemate/features/session/views/private_shell.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';

/// Observador mínimo para comprobar que la flecha no apila ni duplica rutas.
class _ObservadorP18 extends NavigatorObserver {
  final List<String> pushes = <String>[];
  final List<String> pops = <String>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushes.add(route.settings.name ?? 'sin-nombre');
    super.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pops.add(route.settings.name ?? 'sin-nombre');
    super.didPop(route, previousRoute);
  }
}

Future<OutfitGenerationViewModel> _cargado() async {
  final service = FakeOutfitGarmentService([prendaDePrueba('a')]);
  final wardrobe = WardrobeViewModel(garmentService: service, uid: 'u-1');
  await wardrobe.load();
  return OutfitGenerationViewModel(uid: 'u-1', wardrobe: wardrobe);
}

Widget _app(OutfitGenerationViewModel viewModel) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: GenerateOutfitScreen(viewModel: viewModel),
);

Future<void> _elegir(WidgetTester tester, String id) async {
  final etiquetaOcasion = GenerationOptions.etiquetaOcasion(id);
  final etiqueta = etiquetaOcasion.isEmpty
      ? GenerationOptions.etiquetaClima(id)
      : etiquetaOcasion;
  // El ID vive en la key y en el callback; no se muestra en la tarjeta.
  final chip = find.descendant(
    of: find.byKey(ValueKey<String>(id)),
    matching: find.byType(ChoiceChip),
  );
  expect(chip, findsOneWidget);
  expect(find.text('id: $id'), findsNothing);
  expect(
    find.descendant(of: chip, matching: find.text(etiqueta)),
    findsOneWidget,
  );
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('botón nace deshabilitado y la fecha es opcional', (
    tester,
  ) async {
    final vm = await _cargado();
    await tester.pumpWidget(_app(vm));

    final FilledButton boton = tester.widget(
      find.widgetWithText(FilledButton, 'Buscar opciones'),
    );
    expect(boton.onPressed, isNull);
    expect(
      find.text('Elige una ocasión y un clima para continuar.'),
      findsOneWidget,
    );
    expect(find.text('Elegir fecha'), findsOneWidget);
    // TASK-046: los tres chips de chaqueta usan el mismo StyleMateCatalogChip
    // (ocasión 6 + clima 4 + chaqueta 3 = 13 opciones de catálogo).
    expect(find.byType(ChoiceChip), findsNWidgets(13));
  });

  testWidgets('selección habilita el botón y conserva la fecha', (
    tester,
  ) async {
    final vm = await _cargado();
    await tester.pumpWidget(_app(vm));

    await _elegir(tester, 'trabajo');
    final FilledButton soloOcasion = tester.widget(
      find.widgetWithText(FilledButton, 'Buscar opciones'),
    );
    expect(soloOcasion.onPressed, isNull);

    await _elegir(tester, 'frio');
    final FilledButton listo = tester.widget(
      find.widgetWithText(FilledButton, 'Buscar opciones'),
    );
    expect(listo.onPressed, isNotNull);
    expect(
      find.text('Listo: puedes buscar opciones con tu selección.'),
      findsOneWidget,
    );
    expect(vm.contexto.ocasion, 'trabajo');
    expect(vm.contexto.clima, 'frio');
  });

  testWidgets('al buscar muestra solo el aviso honesto, sin outfits', (
    tester,
  ) async {
    final vm = await _cargado();
    await tester.pumpWidget(_app(vm));
    await _elegir(tester, 'cita');
    await _elegir(tester, 'templado');
    final buscar = find.widgetWithText(FilledButton, 'Buscar opciones');
    await tester.ensureVisible(buscar);
    await tester.pumpAndSettle();
    await tester.tap(buscar);
    await tester.pumpAndSettle();

    // TASK-023/Fase A: se retiran los dos recuadros que repetían «Tu selección»;
    // la tarjeta y sus filas siguen presentes, sin texto duplicado.
    expect(
      find.text(
        'Tu selección está lista. Elige el tipo de calzado y genera tus propuestas.',
      ),
      findsNothing,
    );
    expect(
      find.text(
        'Solo usamos prendas tuyas, activas y disponibles. Generar no guarda ni cambia tu armario.',
      ),
      findsNothing,
    );
    expect(
      find.text(
        'Generar, guardar y planificar son acciones distintas: esta pantalla solo preparó tu selección.',
      ),
      findsNothing,
    );
    expect(find.text('Tu selección'), findsOneWidget);
    expect(find.text('Cita'), findsOneWidget);
    expect(find.text('Templado'), findsOneWidget);
    // La selección sigue editable; no se crearon tarjetas de prendas.
    expect(
      find.widgetWithText(FilledButton, 'Editar selección'),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Editar selección'));
    await tester.pumpAndSettle();
    expect(vm.mostrarEstadoMotor, isFalse);
    expect(find.text('Buscar opciones'), findsOneWidget);
  });

  testWidgets('accesibilidad: etiquetas Semantics y targets de 48 px', (
    tester,
  ) async {
    final vm = await _cargado();
    await tester.pumpWidget(_app(vm));

    expect(find.bySemanticsLabel('Ocasión: Universidad'), findsOneWidget);
    expect(find.bySemanticsLabel('Clima: Frío'), findsOneWidget);
    expect(find.textContaining('id:'), findsNothing);
    final chips = find.bySemanticsLabel('Ocasión: Universidad');
    expect(tester.getSize(chips).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(chips).width, greaterThanOrEqualTo(48));
    expect(
      tester
          .getSize(find.widgetWithText(FilledButton, 'Buscar opciones'))
          .height,
      greaterThanOrEqualTo(48),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('el calendario abre localizado sobre la fecha ya elegida', (
    tester,
  ) async {
    final vm = await _cargado();
    vm.setFecha(DateTime(2026, 12, 25));
    // Misma configuración que `main.dart`: sin estos delegates el picker de
    // `material_ui` no encuentra las cadenas en español y queda en blanco.
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('es'), Locale('en')],
        locale: const Locale('es'),
        home: GenerateOutfitScreen(viewModel: vm),
      ),
    );

    final fechaBoton = find.text('25/12/2026');
    await tester.ensureVisible(fechaBoton);
    await tester.pumpAndSettle();
    await tester.tap(fechaBoton);
    await tester.pumpAndSettle();

    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);
    // El mes mostrado es el de la fecha elegida, no el de hoy.
    expect(find.textContaining('diciembre'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('P18 integra Outfits antes de Perfil, que sigue al final', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: const PrivateShell(
          wardrobe: Text('armario'),
          profile: Text('perfil'),
          outfits: Text('outfits'),
        ),
      ),
    );

    final destinos = tester.widgetList<NavigationDestination>(
      find.byType(NavigationDestination),
    );
    expect(destinos.map((destino) => destino.label).toList(), <String>[
      'Armario',
      'Outfits',
      'Perfil',
    ]);
    await tester.tap(find.text('Outfits'));
    await tester.pumpAndSettle();
    expect(find.text('outfits'), findsOneWidget);
    expect(find.text('armario'), findsNothing);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(find.text('perfil'), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );
  });

  testWidgets('TASK-023: flecha de P18 como ruta hace pop sin duplicar rutas', (
    tester,
  ) async {
    final vm = await _cargado();
    final observador = _ObservadorP18();
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        navigatorObservers: <NavigatorObserver>[observador],
        home: const Scaffold(body: Text('origen-real')),
        onGenerateRoute: (settings) {
          if (settings.name != 'p18') {
            return null;
          }
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => GenerateOutfitScreen(viewModel: vm),
          );
        },
      ),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pushNamed('p18');
    await tester.pumpAndSettle();

    final flecha = find.byKey(const ValueKey('volver-generar-outfit'));
    expect(flecha, findsOneWidget);
    expect(find.bySemanticsLabel('Volver'), findsWidgets);
    expect(tester.getSize(flecha).width, 48);
    expect(tester.getSize(flecha).height, 48);
    expect(observador.pushes, <String>['/', 'p18']);

    await tester.tap(flecha);
    await tester.pumpAndSettle();

    expect(find.text('origen-real'), findsOneWidget);
    expect(observador.pops, <String>['p18']);
    expect(observador.pushes, <String>['/', 'p18']);
    expect(vm.ocasion, isNull);
  });

  testWidgets(
    'TASK-032: P18 como pestaña no tiene flecha y vuelve por NavigationBar',
    (tester) async {
      final vm = await _cargado();
      vm.setOcasion('trabajo');
      final observador = _ObservadorP18();
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          navigatorObservers: <NavigatorObserver>[observador],
          home: PrivateShell(
            wardrobe: const Text('armario'),
            profile: const Text('perfil'),
            outfits: GenerateOutfitScreen(viewModel: vm),
          ),
        ),
      );

      await tester.tap(find.text('Outfits'));
      await tester.pumpAndSettle();
      // TASK-032: como pestaña del shell NO hay flecha; el retorno lo hace la
      // NavigationBar, sin apilar rutas ni duplicar P18.
      final flecha = find.byKey(const ValueKey('volver-generar-outfit'));
      expect(flecha, findsNothing);
      expect(find.bySemanticsLabel('Ir a Mi armario'), findsNothing);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
      expect(observador.pushes, <String>['/']);

      await tester.tap(find.text('Armario'));
      await tester.pumpAndSettle();

      expect(find.text('armario'), findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );
      expect(observador.pushes, <String>['/']);
      expect(observador.pops, isEmpty);
      expect(vm.ocasion, 'trabajo');
      await tester.tap(find.text('Outfits'));
      await tester.pumpAndSettle();
      expect(find.text('Trabajo'), findsWidgets);
    },
  );
}
