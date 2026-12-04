import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';
import 'package:stylemate/features/wardrobe/views/register_screen.dart';

const PreparedPhoto _foto = PreparedPhoto(
  localPath: '/tmp/f.jpg',
  storagePath: 'u/f.jpg',
  signedUrl: 'https://firma.invalid/f.jpg',
);

class _Service extends GarmentService {
  @override
  Future<List<Garment>> listMine(String uid) async => const <Garment>[];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();
}

Future<void> _pump(WidgetTester tester, RegisterViewModel vm) async {
  tester.view.physicalSize = const Size(1200, 4200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    vm.dispose();
  });
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: RegisterScreen(viewModel: vm),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('TASK-040 — P14 ocasiones canónicas', () {
    testWidgets('muestra exactamente las seis ocasiones del DERCAS', (
      tester,
    ) async {
      final vm = RegisterViewModel(
        garmentService: _Service(),
        uid: 'u',
        photo: _foto,
      );
      await _pump(tester, vm);

      expect(
        find.byKey(const ValueKey<String>('register-ocasiones')),
        findsOneWidget,
      );
      for (final opcion in GenerationOptions.ocasiones) {
        expect(find.text(opcion.etiqueta), findsOneWidget);
        expect(
          find.byKey(ValueKey<String>('register-ocasiones-chip-${opcion.id}')),
          findsOneWidget,
        );
      }
      expect(find.text('Diario'), findsNothing);
      expect(find.text('Deporte'), findsNothing);
      // Sin campo de texto libre: no se pueden crear ocasiones nuevas.
      expect(
        find.byKey(const ValueKey<String>('register-ocasiones-input')),
        findsNothing,
      );
    });

    testWidgets('elegir salida casual guarda el ID canónico', (tester) async {
      final vm = RegisterViewModel(
        garmentService: _Service(),
        uid: 'u',
        photo: _foto,
      );
      await _pump(tester, vm);

      await tester.tap(
        find.byKey(
          const ValueKey<String>('register-ocasiones-chip-salida_casual'),
        ),
      );
      await tester.pumpAndSettle();

      expect(vm.form.ocasiones, <String>{'salida_casual'});
      expect(vm.form.ocasionesValue, <String>['salida_casual']);
    });

    testWidgets('alias histórico aparece seleccionado sin reescribirse', (
      tester,
    ) async {
      final original = Garment.fromMap(<String, dynamic>{
        'id': 'g-1',
        'photo_path': 'u/g.jpg',
        'categoria': 'blusas-tops',
        'ocasiones': <String>['diario'],
        'created_at': '2026-11-21T10:00:00Z',
      });
      final vm = RegisterViewModel.forEdit(
        garmentService: _Service(),
        uid: 'u',
        garment: original,
      );
      await _pump(tester, vm);

      expect(vm.ocasionSeleccionada('salida_casual'), isTrue);
      expect(vm.form.ocasiones, <String>{'diario'});

      await tester.tap(
        find.byKey(
          const ValueKey<String>('register-ocasiones-chip-salida_casual'),
        ),
      );
      await tester.pumpAndSettle();
      expect(vm.form.ocasiones, isEmpty);
      expect(original.ocasiones, <String>['diario']);
    });
  });
}
