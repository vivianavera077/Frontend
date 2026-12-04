import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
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

Garment _pieza(String id, List<String> ocasiones) => Garment(
  id: id,
  photoPath: 'u/$id.jpg',
  categoria: 'blusas-tops',
  nombreEtiqueta: 'Prenda $id',
  ocasiones: ocasiones,
  createdAt: DateTime(2026),
);

Future<void> _pump(WidgetTester tester, WardrobeViewModel vm) async {
  tester.view.physicalSize = const Size(1200, 3200);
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
  group('TASK-040 — filtros de ocasión', () {
    testWidgets('ofrece los seis IDs canónicos con etiqueta legible', (
      tester,
    ) async {
      final vm = WardrobeViewModel(
        garmentService: _Service(<Garment>[
          _pieza('x', const <String>['trabajo']),
        ]),
        uid: 'u',
      );
      await _pump(tester, vm);
      await tester.tap(
        find.byKey(const ValueKey<String>('wardrobe-filters-tile')),
      );
      await tester.pumpAndSettle();

      for (final opcion in GenerationOptions.ocasiones) {
        expect(
          find.byKey(ValueKey<String>('filter-ocasion-${opcion.id}')),
          findsOneWidget,
          reason: opcion.id,
        );
      }
      expect(
        find.byKey(const ValueKey<String>('filter-ocasion-diario')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('filter-ocasion-deporte')),
        findsNothing,
      );
    });

    testWidgets('«Salida casual» alcanza una prenda con alias diario', (
      tester,
    ) async {
      final original = _pieza('a', const <String>['diario']);
      final vm = WardrobeViewModel(
        garmentService: _Service(<Garment>[original]),
        uid: 'u',
      );
      await _pump(tester, vm);
      await tester.tap(
        find.byKey(const ValueKey<String>('wardrobe-filters-tile')),
      );
      await tester.pumpAndSettle();

      // TASK-044: el panel de filtros incluye el nuevo grupo de estampado y
      // subtipos; el chip puede quedar fuera de la vista y debe hacerse visible.
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('filter-ocasion-salida_casual')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('filter-ocasion-salida_casual')),
      );
      await tester.pumpAndSettle();

      expect(vm.visibleGarments, hasLength(1));
      // Un solo chip activo, con etiqueta canónica; el dato no se reescribió.
      expect(find.text('Salida casual'), findsWidgets);
      expect(original.ocasiones, <String>['diario']);
      expect(vm.filters.ocasiones, contains('salida_casual'));
      expect(vm.filters.ocasiones, contains('diario'));

      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('filter-ocasion-salida_casual')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('filter-ocasion-salida_casual')),
      );
      await tester.pumpAndSettle();
      expect(vm.filters.ocasiones, isEmpty);
    });
  });
}
