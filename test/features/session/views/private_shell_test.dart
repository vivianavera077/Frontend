import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/session/views/private_shell.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

class _FakeService extends GarmentService {
  int calls = 0;

  @override
  Future<List<Garment>> listMine(String uid) async {
    calls++;
    return <Garment>[];
  }

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();
}

Widget _shell() => MaterialApp(
  theme: StyleMateTheme.light(),
  home: const PrivateShell(wardrobe: Text('armario'), profile: Text('perfil')),
);

void main() {
  testWidgets('el indicador es un halo que no tapa el icono activo', (
    tester,
  ) async {
    await tester.pumpWidget(_shell());

    final NavigationBar bar = tester.widget(find.byType(NavigationBar));
    expect(bar.indicatorColor, StyleMateTheme.secondary);
    // El halo es lavanda claro y no el violeta saturado del icono activo: así
    // el icono sigue visible sobre el indicador (diseño TASK-106/TASK-118).
    expect(bar.indicatorColor, isNot(StyleMateTheme.primary));
    expect(bar.indicatorColor!.computeLuminance(), greaterThan(0.5));

    final destinations = tester.widgetList<NavigationDestination>(
      find.byType(NavigationDestination),
    );
    // TASK-192: Inicio se añade como primer destino sin quitar ninguno.
    expect(destinations.map((d) => d.label).toList(), <String>[
      'Inicio',
      'Armario',
      'Historial',
      'Perfil',
    ]);
  });

  testWidgets('Inicio arranca visible y la barra cambia de pestaña', (
    tester,
  ) async {
    await tester.pumpWidget(_shell());

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(IndexedStack), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-screen')), findsOneWidget);
    // Sin perfil inyectado se informa el marcador acordado, nunca un nombre
    // inventado; el saludo depende de la hora real de ejecución.
    expect(find.textContaining('Sin nombre'), findsOneWidget);
    expect(find.text('armario'), findsNothing);
    expect(find.text('perfil'), findsNothing);

    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();

    expect(find.text('perfil'), findsOneWidget);
    expect(find.text('armario'), findsNothing);
    final NavigationBar bar = tester.widget(find.byType(NavigationBar));
    expect(bar.selectedIndex, 3);

    await tester.tap(find.text('Armario'));
    await tester.pumpAndSettle();

    expect(find.text('armario'), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
  });

  testWidgets('Outfits y Maquillaje ya no son destinos; Perfil al final', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: const PrivateShell(
          wardrobe: Text('armario'),
          history: Text('historial'),
          profile: Text('perfil'),
        ),
      ),
    );

    final destinos = tester.widgetList<NavigationDestination>(
      find.byType(NavigationDestination),
    );
    expect(destinos.map((d) => d.label).toList(), <String>[
      'Inicio',
      'Armario',
      'Historial',
      'Perfil',
    ]);
    expect(find.text('Outfits'), findsNothing);
    expect(find.text('Maquillaje'), findsNothing);
    // Inicio es el primer destino: Historial sigue funcionando en su índice.
    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    expect(find.text('historial'), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );

    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    expect(find.text('perfil'), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      3,
    );
  });

  testWidgets('cambiar de pestaña recarga solo si el inventario está sucio', (
    tester,
  ) async {
    final service = _FakeService();
    final vm = WardrobeViewModel(garmentService: service, uid: 'u-1');
    await vm.load();
    final iniciales = service.calls;

    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: PrivateShell(
          wardrobe: const Text('armario'),
          history: const Text('historial'),
          profile: const Text('perfil'),
          wardrobeViewModel: vm,
        ),
      ),
    );

    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    expect(service.calls, iniciales);

    vm.markInvalido();
    await tester.tap(find.text('Armario'));
    await tester.pumpAndSettle();
    expect(service.calls, iniciales + 1);
    expect(vm.invalido, isFalse);
  });
}
