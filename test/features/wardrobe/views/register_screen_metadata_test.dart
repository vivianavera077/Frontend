import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';
import 'package:stylemate/features/wardrobe/views/register_screen.dart';

const PreparedPhoto photo = PreparedPhoto(
  localPath: '/tmp/foto.jpg',
  storagePath: 'uid-1/foto.jpg',
  signedUrl: 'https://ejemplo.invalid/foto.jpg',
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

  @override
  Future<Garment> insertGarment({
    required String uid,
    required String photoPath,
    required String categoria,
    String? color,
    String? estilo,
    String? marca,
    bool esFavorita = false,
    String? nombreEtiqueta,
    String? subcategoria,
    String? clima,
    List<String>? ocasiones,
    String? colorId,
  }) async => Garment.fromMap(<String, dynamic>{
    'id': 'g-1',
    'photo_path': photoPath,
    'categoria': categoria,
    'created_at': '2026-11-21T10:00:00Z',
  });
}

Future<void> pumpScreen(WidgetTester tester, RegisterViewModel vm) async {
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
      home: RegisterScreen(viewModel: vm),
    ),
  );
  await tester.pumpAndSettle();
}

RegisterViewModel buildVm() => RegisterViewModel(
  garmentService: _Service(),
  uid: 'uid-1',
  photo: photo,
  photoBytes: Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF]),
);

void main() {
  group('P14B — metadatos y color dominante', () {
    testWidgets('muestra los campos nuevos como opcionales', (tester) async {
      final vm = buildVm();
      await pumpScreen(tester, vm);

      expect(
        find.byKey(const ValueKey<String>('register-nombre')),
        findsOneWidget,
      );
      expect(
        find.text(
          'Solo la categoría es obligatoria; los demás datos '
          'puedes dejarlos para después.',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-estilo')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-clima')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-ocasiones')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-color')),
        findsOneWidget,
      );
      // TASK-085: se retira el texto redundante de corrección de color; el
      // título ya dice «Color de la prenda» y la selección es manual.
      expect(
        find.text('Elige tú el color. Corregirlo no modifica tu foto.'),
        findsNothing,
      );
      expect(find.text('Color de la prenda (opcional)'), findsOneWidget);
    });

    testWidgets(
      'TASK-044: el color se elige a mano, sin sugerencia automática',
      (tester) async {
        final vm = buildVm();
        await pumpScreen(tester, vm);

        expect(find.text('Sugerencia automática'), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('register-color-confirm')),
          findsNothing,
        );

        await tester.tap(
          find.byKey(const ValueKey<String>('register-color-chip-azul')),
        );
        await tester.pumpAndSettle();
        expect(vm.form.colorDominante, 'azul');
        expect(find.text('Cambiar color'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('register-color-correct')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('register-color-palette')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('chip-register-color-chip-rojo')),
          findsOneWidget,
        );
      },
    );

    testWidgets('TASK-044: sin sugerencia, el formulario manual sigue activo', (
      tester,
    ) async {
      final vm = buildVm();
      await pumpScreen(tester, vm);

      // La pantalla nunca invoca el puerto: no hay sugerencia ni estado de
      // fallo que bloquee; la paleta y Guardar permanecen disponibles.
      expect(vm.form.colorId, isNull);
      expect(vm.form.color, isEmpty);
      expect(
        find.byKey(const ValueKey<String>('register-color-confirm')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('register-color-palette')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-guardar')),
        findsOneWidget,
      );
    });

    testWidgets('color personalizado: usar, error breve y quitar', (
      tester,
    ) async {
      final vm = buildVm();
      await pumpScreen(tester, vm);

      final field = find.byKey(const ValueKey<String>('register-color-custom'));
      final use = find.byKey(
        const ValueKey<String>('register-color-custom-use'),
      );
      final remove = find.byKey(
        const ValueKey<String>('register-color-remove'),
      );
      expect(field, findsOneWidget);
      expect(use, findsOneWidget);
      expect(remove, findsNothing);

      await tester.enterText(field, '123');
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(find.text(WardrobeMessages.customColorInvalid), findsOneWidget);
      expect(vm.form.color, isEmpty);
      expect(remove, findsNothing);

      await tester.enterText(field, 'Rosa pastel');
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(vm.form.color, 'Rosa pastel');
      expect(vm.form.colorId, 'rosa-pastel');
      expect(find.text(WardrobeMessages.customColorInvalid), findsNothing);
      // «Quitar color» aparece al volver a abrir el editor de color.
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-correct')),
      );
      await tester.pumpAndSettle();
      expect(remove, findsOneWidget);

      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(vm.form.colorValue, isNull);
      expect(remove, findsNothing);
    });
  });
}
