import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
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

Container _swatch(WidgetTester tester, String id) => tester.widget<Container>(
  find.byKey(ValueKey<String>('register-color-swatch-$id')),
);

void main() {
  group('TASK-040 — paleta manual visible', () {
    testWidgets('muestras circulares uniformes sin contorno negro', (
      tester,
    ) async {
      final vm = RegisterViewModel(
        garmentService: _Service(),
        uid: 'u',
        photo: _foto,
        photoBytes: Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF]),
      );
      await _pump(tester, vm);

      for (final id in <String>['negro', 'blanco', 'beige', 'morado']) {
        final swatch = _swatch(tester, id);
        final decoration = swatch.decoration! as BoxDecoration;
        expect(decoration.shape, BoxShape.circle, reason: id);
        final size = tester.getSize(
          find.byKey(ValueKey<String>('register-color-swatch-$id')),
        );
        // TASK-044: el chip comparte estilo con todos los catálogos; la
        // muestra conserva su forma circular y tamaño uniforme del tema.
        expect(size.width, inInclusiveRange(14, 26), reason: id);
        expect(size.height, inInclusiveRange(14, 26), reason: id);
        expect(
          decoration.border?.top.color,
          isNot(StyleMateTheme.contrast),
          reason: 'sin contorno negro en $id',
        );
      }
    });

    testWidgets('selección usa borde violeta y tarjeta compacta', (
      tester,
    ) async {
      final vm = RegisterViewModel(
        garmentService: _Service(),
        uid: 'u',
        photo: _foto,
        photoBytes: Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF]),
      );
      await _pump(tester, vm);

      // TASK-044: no hay sugerencia automática: la usuaria elige el color.
      expect(find.text('Sugerencia automática'), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey<String>('chip-register-color-chip-azul')),
      );
      await tester.pumpAndSettle();

      expect(vm.form.colorId, 'azul');
      expect(
        find.byKey(const ValueKey<String>('register-color-seleccionado')),
        findsOneWidget,
      );
      expect(find.text('Cambiar color'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-correct')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('register-color-palette')),
        findsOneWidget,
      );
      final chip = tester.widget<ChoiceChip>(
        find.byKey(const ValueKey<String>('chip-register-color-chip-azul')),
      );
      // «Cambiar color» abre la paleta conservando la selección actual.
      expect(chip.selected, isTrue);
    });

    testWidgets('color personalizado conserva el nombre exacto', (
      tester,
    ) async {
      final vm = RegisterViewModel(
        garmentService: _Service(),
        uid: 'u',
        photo: _foto,
        photoBytes: Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF]),
      );
      await _pump(tester, vm);

      await tester.enterText(
        find.byKey(const ValueKey<String>('register-color-custom')),
        'Rosa pastel',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-custom-use')),
      );
      await tester.pumpAndSettle();

      expect(vm.form.color, 'Rosa pastel');
      expect(
        find.byKey(const ValueKey<String>('register-color-seleccionado')),
        findsOneWidget,
      );
      expect(find.text('Rosa pastel'), findsWidgets);
      expect(find.text('Cambiar color'), findsOneWidget);
      // «Quitar color» vive dentro del editor que abre «Cambiar color».
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-correct')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('register-color-remove')),
        findsOneWidget,
      );
    });
  });
}
