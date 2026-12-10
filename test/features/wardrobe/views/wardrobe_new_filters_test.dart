// TASK-160: el panel de filtros de capturas anteriores (`wardrobe-filters-tile`)
// ya no existe. Se conserva cobertura real del filtrado vigente: la hoja de
// filtros de Mi armario y el estado del ViewModel que la alimenta.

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

/// Chip dentro de la hoja de filtros (la fila principal también tiene chips).
Finder _chipEnHoja(String id) => find
    .descendant(
      of: find.byType(BottomSheet),
      matching: find.byKey(ValueKey<String>('wardrobe-category-chip-$id')),
    )
    .first;

void main() {
  testWidgets('la hoja de filtros combina categorías y «Todo» las quita', (
    tester,
  ) async {
    final vm = WardrobeViewModel(
      garmentService: _Service(<Garment>[
        _pieza('1', 'faldas'),
        _pieza('2', 'shorts'),
        _pieza('3', 'calzado'),
      ]),
      uid: 'u',
    );
    await _pump(tester, vm);

    await tester.tap(
      find.byKey(const ValueKey<String>('wardrobe-filter-button')),
    );
    await tester.pumpAndSettle();

    for (final id in <String>['faldas', 'shorts']) {
      await tester.ensureVisible(_chipEnHoja(id));
      await tester.pumpAndSettle();
      await tester.tap(_chipEnHoja(id));
      await tester.pumpAndSettle();
    }
    // OR intra-dimensión: ambas categorías activas y dos prendas visibles.
    expect(vm.filters.categorias, <String>{'faldas', 'shorts'});
    expect(vm.visibleGarments, hasLength(2));

    await tester.ensureVisible(_chipEnHoja('todo'));
    await tester.pumpAndSettle();
    await tester.tap(_chipEnHoja('todo'));
    await tester.pumpAndSettle();
    expect(vm.filters.categorias, isEmpty);
    expect(vm.visibleGarments, hasLength(3));
  });

  testWidgets('una categoría sin coincidencias muestra el estado vacío', (
    tester,
  ) async {
    final vm = WardrobeViewModel(
      garmentService: _Service(<Garment>[
        _pieza('b1', 'calzado', subcategoria: 'botas'),
      ]),
      uid: 'u',
    );
    await _pump(tester, vm);

    await tester.tap(
      find.byKey(const ValueKey<String>('wardrobe-filter-button')),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(_chipEnHoja('blusas-tops'));
    await tester.pumpAndSettle();
    await tester.tap(_chipEnHoja('blusas-tops'));
    await tester.pumpAndSettle();

    expect(find.text('No encontramos prendas'), findsOneWidget);
    expect(vm.filters.categorias, contains('blusas-tops'));
  });
}
