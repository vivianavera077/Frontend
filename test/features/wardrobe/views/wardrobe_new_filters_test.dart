import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';
import 'package:stylemate/features/wardrobe/views/wardrobe_screen.dart';

class _Service extends GarmentService {
  _Service(this.rows);

  final List<Garment> rows;

  @override
  Future<List<Garment>> listMine(String uid) async => rows;

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();
}

Garment _pieza(String id, String categoria, {String? subcategoria}) => Garment(
  id: id,
  photoPath: 'uid/$id.png',
  categoria: categoria,
  subcategoria: subcategoria,
  photoUrl: 'https://firma.invalid/$id.png',
  createdAt: DateTime(2026),
);

Future<void> _pump(WidgetTester tester, WardrobeViewModel vm) async {
  tester.view.physicalSize = const Size(1200, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    vm.dispose();
  });
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: WardrobeScreen(viewModel: vm),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('P11 expone las nuevas dimensiones y el resumen faldas/shorts', (
    tester,
  ) async {
    final vm = WardrobeViewModel(
      garmentService: _Service(<Garment>[
        _pieza('1', 'faldas'),
        _pieza('2', 'faldas'),
        _pieza('3', 'shorts'),
      ]),
      uid: 'u',
    );
    await _pump(tester, vm);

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
      'Disponibilidad',
      'Subcategoría de calzado',
    ]) {
      expect(find.text(title), findsOneWidget, reason: 'Falta $title');
    }
    // «Favoritas» aparece como título y como etiqueta del chip (TASK-011).
    expect(find.text('Favoritas'), findsNWidgets(2));
    expect(
      find.byKey(const ValueKey<String>('wardrobe-count-faldas-shorts')),
      findsOneWidget,
    );
    expect(find.text('Faldas: 2 · Shorts: 1'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('filter-disponibilidad-lavanderia')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('filter-subcategoriaCalzado-tacones')),
      findsOneWidget,
    );
  });

  testWidgets(
    'filtrar tacones descarta botas y muestra «No encontramos prendas»',
    (tester) async {
      final vm = WardrobeViewModel(
        garmentService: _Service(<Garment>[
          _pieza('b1', 'calzado', subcategoria: 'botas'),
        ]),
        uid: 'u',
      );
      await _pump(tester, vm);

      await tester.tap(
        find.byKey(const ValueKey<String>('wardrobe-filters-tile')),
      );
      await tester.pumpAndSettle();
      final chip = find.byKey(
        const ValueKey<String>('filter-subcategoriaCalzado-tacones'),
      );
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();

      expect(find.text('No encontramos prendas'), findsOneWidget);
      expect(vm.filters.subcategoriaCalzado, <String>{'tacones'});
    },
  );
}
