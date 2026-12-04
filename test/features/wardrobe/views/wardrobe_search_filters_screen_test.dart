import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';
import 'package:stylemate/features/wardrobe/views/favorite_button.dart';
import 'package:stylemate/features/wardrobe/views/wardrobe_screen.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

class _TwoGarmentsService extends GarmentService {
  int listCalls = 0;

  final List<Garment> rows = <Garment>[
    Garment(
      id: 'g1',
      photoPath: 'uid-1/g1.png',
      categoria: 'blusas-tops',
      nombreEtiqueta: 'Camisa Azul',
      photoUrl: 'https://firma.invalid/g1.png?t=1',
      createdAt: DateTime(2026),
    ),
    Garment(
      id: 'g2',
      photoPath: 'uid-1/g2.png',
      categoria: 'pantalones',
      nombreEtiqueta: 'Pantalón Negro',
      photoUrl: 'https://firma.invalid/g2.png?t=2',
      createdAt: DateTime(2026),
    ),
  ];

  @override
  Future<List<Garment>> listMine(String uid) async {
    listCalls++;
    return rows;
  }

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();
}

class _FakeDetailScreen extends StatelessWidget {
  const _FakeDetailScreen();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: Text('P15')));
}

Future<void> pumpWardrobe(
  WidgetTester tester, {
  required WardrobeViewModel viewModel,
  void Function(Object?)? onDetail,
}) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    viewModel.dispose();
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: WardrobeScreen(viewModel: viewModel),
      onGenerateRoute: (settings) {
        if (settings.name == WardrobeRoutes.garmentDetail) {
          onDetail?.call(settings.arguments);
          return MaterialPageRoute<bool>(
            settings: settings,
            builder: (_) => const _FakeDetailScreen(),
          );
        }
        return null;
      },
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('TASK-011 P11B — búsqueda y filtros sobre el armario listo', () {
    testWidgets('barra, X y sin resultados no recargan la lista', (
      tester,
    ) async {
      final service = _TwoGarmentsService();
      final vm = WardrobeViewModel(garmentService: service, uid: 'uid-1');
      await pumpWardrobe(tester, viewModel: vm);
      final callsBefore = service.listCalls;

      expect(
        find.byKey(const ValueKey<String>('wardrobe-search-field')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('wardrobe-filters-tile')),
        findsOneWidget,
      );
      expect(find.byType(FavoriteButton), findsNWidgets(2));
      expect(find.text('No encontramos prendas'), findsNothing);

      await tester.enterText(
        find.byKey(const ValueKey<String>('wardrobe-search-field')),
        'zzz',
      );
      await tester.pumpAndSettle();
      expect(find.text('No encontramos prendas'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('wardrobe-clear-search-filters')),
        findsOneWidget,
      );
      expect(service.listCalls, callsBefore);

      await tester.tap(
        find.byKey(const ValueKey<String>('wardrobe-search-clear')),
      );
      await tester.pumpAndSettle();
      expect(find.text('No encontramos prendas'), findsNothing);
      expect(find.byType(FavoriteButton), findsNWidgets(2));
      expect(service.listCalls, callsBefore);
    });

    testWidgets('panel con seis dimensiones, chips y limpiar filtros', (
      tester,
    ) async {
      final service = _TwoGarmentsService();
      final vm = WardrobeViewModel(garmentService: service, uid: 'uid-1');
      await pumpWardrobe(tester, viewModel: vm);
      final callsBefore = service.listCalls;

      await tester.tap(
        find.byKey(const ValueKey<String>('wardrobe-filters-tile')),
      );
      await tester.pumpAndSettle();
      for (final title in <String>[
        'Categoría',
        'Color',
        'Estilo',
        'Clima',
        'Ocasión',
      ]) {
        expect(find.text(title), findsOneWidget);
      }
      expect(find.text('Favoritas'), findsNWidgets(2));

      await tester.tap(
        find.byKey(const ValueKey<String>('filter-categoria-blusas-tops')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Filtros activos'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('active-chip-categoria-blusas-tops')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('wardrobe-clear-filters')),
        findsOneWidget,
      );
      expect(find.byType(FavoriteButton), findsNWidgets(1));

      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('wardrobe-clear-filters')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('wardrobe-clear-filters')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('active-chip-categoria-blusas-tops')),
        findsNothing,
      );
      expect(find.byType(FavoriteButton), findsNWidgets(2));
      expect(service.listCalls, callsBefore);
    });

    testWidgets('color personalizado genera un chip activo', (tester) async {
      final vm = WardrobeViewModel(
        garmentService: _TwoGarmentsService(),
        uid: 'uid-1',
      );
      await pumpWardrobe(tester, viewModel: vm);
      await tester.tap(
        find.byKey(const ValueKey<String>('wardrobe-filters-tile')),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('wardrobe-custom-color-field')),
        'Verde Botella',
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('wardrobe-custom-color-add')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('wardrobe-custom-color-add')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('active-chip-color-Verde Botella')),
        findsOneWidget,
      );
    });

    testWidgets('«Ver detalles» pasa el Garment original con photoUrl', (
      tester,
    ) async {
      final service = _TwoGarmentsService();
      Object? captured;
      final vm = WardrobeViewModel(garmentService: service, uid: 'uid-1');
      await pumpWardrobe(
        tester,
        viewModel: vm,
        onDetail: (args) => captured = args,
      );

      await tester.enterText(
        find.byKey(const ValueKey<String>('wardrobe-search-field')),
        'negro',
      );
      await tester.pumpAndSettle();
      expect(find.byType(FavoriteButton), findsNWidgets(1));

      await tester.tap(find.byKey(const ValueKey<String>('garment-detail-g2')));
      await tester.pumpAndSettle();
      expect(captured, same(service.rows[1]));
      expect(
        (captured! as Garment).photoUrl,
        'https://firma.invalid/g2.png?t=2',
      );
    });
  });
}
