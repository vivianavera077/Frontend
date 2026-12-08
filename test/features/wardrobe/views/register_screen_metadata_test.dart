// TASK-125-FE — El registro es una sola pantalla: foto, categoría manual,
// color manual y «Guardar». Estas pruebas antes recorrían las etapas 1-2-3;
// se ajustan al formulario único porque las etapas se retiraron por encargo.

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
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
  String? ultimaSubcategoria;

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
  }) async {
    ultimaSubcategoria = subcategoria;
    return Garment.fromMap(<String, dynamic>{
      'id': 'g-1',
      'photo_path': photoPath,
      'categoria': categoria,
      'created_at': '2026-11-21T10:00:00Z',
    });
  }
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

/// El color está en la misma pantalla; solo se asegura que sea visible.
Future<void> _irAlColor(WidgetTester tester) async {
  await tester.ensureVisible(
    find.byKey(const ValueKey<String>('register-color')),
  );
  await tester.pumpAndSettle();
}

/// Elige un color desde la rueda de tonalidad (sin HEX).
Future<void> _elegirColor(WidgetTester tester) async {
  await _irAlColor(tester);
  await tester.tap(find.byKey(const ValueKey<String>('register-color-pick')));
  await tester.pumpAndSettle();
  final rueda = tester.getRect(
    find.byKey(const ValueKey<String>('register-color-wheel')),
  );
  await tester.tapAt(rueda.center + Offset(rueda.width / 2 - 8, 0));
  await tester.pumpAndSettle();
  await tester.tap(
    find.byKey(const ValueKey<String>('register-color-wheel-use')),
  );
  await tester.pumpAndSettle();
}

/// Elige una categoría por su etiqueta visible.
Future<void> _elegirCategoria(WidgetTester tester, String etiqueta) async {
  final chip = find.text(etiqueta);
  await tester.ensureVisible(chip);
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

RegisterViewModel buildVm([GarmentService? service]) => RegisterViewModel(
  garmentService: service ?? _Service(),
  uid: 'uid-1',
  photo: photo,
  photoBytes: Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF]),
);

void main() {
  group('TASK-125 — registro en una sola pantalla', () {
    testWidgets('conserva foto, categoría manual y color; retira el resto', (
      tester,
    ) async {
      final vm = buildVm();
      await pumpScreen(tester, vm);

      // Cabecera única.
      expect(find.text('Mi armario'), findsOneWidget);
      expect(find.text('Añade una nueva prenda a tu closet'), findsOneWidget);

      // Foto con cámara y galería.
      expect(
        find.byKey(const ValueKey<String>('register-tomar-foto')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-galeria')),
        findsOneWidget,
      );
      // Categoría y color manuales.
      expect(
        find.byKey(const ValueKey<String>('register-categoria')),
        findsOneWidget,
      );
      await _irAlColor(tester);
      expect(
        find.byKey(const ValueKey<String>('register-color')),
        findsOneWidget,
      );
      expect(find.text('Color de la prenda'), findsOneWidget);
      // TASK-085: sin texto redundante de corrección de color.
      expect(
        find.text('Elige tú el color. Corregirlo no modifica tu foto.'),
        findsNothing,
      );
      // Campos y etapas retirados.
      for (final key in <String>[
        'register-nombre',
        'register-marca',
        'register-subcategoria',
        'register-estilo',
        'register-clima',
        'register-ocasiones',
        'register-continuar',
        'register-atras',
      ]) {
        expect(
          find.byKey(ValueKey<String>(key)),
          findsNothing,
          reason: '$key ya no pertenece al registro de una pantalla',
        );
      }
      expect(find.text('Siguiente'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('register-guardar')),
        findsOneWidget,
      );
    });

    testWidgets(
      'TASK-044: el color se elige a mano, sin sugerencia automática',
      (tester) async {
        final vm = buildVm();
        await pumpScreen(tester, vm);
        await _irAlColor(tester);

        expect(find.text('Sugerencia automática'), findsNothing);

        await _elegirColor(tester);
        await tester.pumpAndSettle();
        expect(vm.form.colorId, 'rojo');
        expect(find.text('Cambiar color'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('register-color-correct')),
        );
        await tester.pumpAndSettle();
        // «Cambiar color» reabre la rueda; al cancelar se conserva la tarjeta.
        expect(
          find.byKey(const ValueKey<String>('register-color-wheel')),
          findsOneWidget,
        );
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('register-color-seleccionado')),
          findsOneWidget,
        );
      },
    );

    testWidgets('TASK-044: sin sugerencia, el formulario manual sigue activo', (
      tester,
    ) async {
      final vm = buildVm();
      await pumpScreen(tester, vm);
      await _irAlColor(tester);

      // La pantalla nunca invoca el puerto: no hay sugerencia ni estado de
      // fallo que bloquee; la paleta y Guardar permanecen disponibles.
      expect(vm.form.colorId, isNull);
      expect(vm.form.color, isEmpty);
      expect(
        find.byKey(const ValueKey<String>('register-color-pick')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-guardar')),
        findsOneWidget,
      );
    });

    testWidgets('color escrito: texto libre, catálogo, cierre y quitar', (
      tester,
    ) async {
      final vm = buildVm();
      await pumpScreen(tester, vm);
      await _irAlColor(tester);

      final field = find.byKey(const ValueKey<String>('register-color-custom'));
      final use = find.byKey(
        const ValueKey<String>('register-color-custom-use'),
      );
      final toggle = find.byKey(
        const ValueKey<String>('register-color-custom-toggle'),
      );
      final remove = find.byKey(
        const ValueKey<String>('register-color-remove'),
      );

      // 1) TASK-128: cualquier texto no vacío se acepta, sin rebotar.
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(field, findsOneWidget);
      await tester.enterText(field, '12345');
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(vm.form.color, '12345');
      expect(field, findsNothing);
      expect(find.text('Cambiar color'), findsOneWidget);
      // «Escribir color» reabre el editor manual con el valor actual.
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-write')),
      );
      await tester.pumpAndSettle();
      expect(field, findsOneWidget);

      // 2) Nombre común del traductor: se resuelve a un color real.
      await tester.enterText(field, 'Rosa pastel');
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(vm.form.color, contains('Rosa pastel'));
      expect(field, findsNothing);
      expect(find.text('Cambiar color'), findsOneWidget);

      // 3) «Cambiar color» abre la rueda; al cancelar se conserva el color.
      await tester.tap(find.text('Cambiar color'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('register-color-wheel')),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      // 4) Nombre del catálogo desde el editor: conserva su ID estable.
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-write')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(field, 'Rojo');
      await tester.tap(use);
      await tester.pumpAndSettle();
      expect(vm.form.colorId, 'rojo');
      expect(field, findsNothing);

      // 5) «Quitar color» limpia y devuelve las acciones iniciales.
      expect(remove, findsOneWidget);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(vm.form.colorValue, isNull);
      expect(field, findsNothing);
      expect(remove, findsNothing);
      expect(find.text('Agregar color'), findsOneWidget);
    });

    testWidgets('HEX de 3 dígitos con «#» se normaliza y se agrega', (
      tester,
    ) async {
      final vm = buildVm();
      await pumpScreen(tester, vm);
      await _irAlColor(tester);

      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-custom-toggle')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('register-color-custom')),
        '#0F0',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-custom-use')),
      );
      await tester.pumpAndSettle();

      expect(vm.form.colorId, isNotNull);
      expect(
        find.byKey(const ValueKey<String>('register-color-custom')),
        findsNothing,
      );
    });

    testWidgets('accesorios: multi-selección con pulsera y cabello único', (
      tester,
    ) async {
      final vm = buildVm();
      await pumpScreen(tester, vm);
      await _elegirCategoria(tester, 'Accesorios');

      // Pulsera ya existe en el catálogo y ahora se muestra.
      final pulsera = find.byKey(
        const ValueKey<String>('register-subcategoria-chip-pulsera'),
      );
      expect(pulsera, findsWidgets);

      for (final id in <String>['aretes', 'cadena', 'pulsera']) {
        await tester.tap(
          find.byKey(ValueKey<String>('register-subcategoria-chip-$id')).first,
        );
        await tester.pumpAndSettle();
      }
      expect(vm.form.subcategoria, 'aretes,cadena,pulsera');

      // Deseleccionar una sola conserva las demás.
      await tester.tap(
        find
            .byKey(const ValueKey<String>('register-subcategoria-chip-cadena'))
            .first,
      );
      await tester.pumpAndSettle();
      expect(vm.form.subcategoria, 'aretes,pulsera');

      // Cabello: una sola opción general, sin chips individuales.
      for (final id in <String>[
        'vincha',
        'lazo',
        'mono',
        'pinza',
        'broche_cabello',
        'coletero',
      ]) {
        expect(
          find.byKey(ValueKey<String>('register-subcategoria-chip-$id')),
          findsNothing,
          reason: id,
        );
      }
      final cabello = find.byKey(
        const ValueKey<String>('register-subcategoria-grupo-cabello'),
      );
      await tester.tap(cabello.first);
      await tester.pumpAndSettle();
      expect(vm.form.subcategoria, 'aretes,pulsera,cabello');
      // Es una sola pieza: volver a tocarlo lo quita.
      await tester.tap(cabello.first);
      await tester.pumpAndSettle();
      expect(vm.form.subcategoria, 'aretes,pulsera');
    });

    testWidgets('accesorios: un valor histórico de un solo ID se conserva', (
      tester,
    ) async {
      final vm = buildVm();
      vm.setCategoria('accesorios');
      vm.setSubcategoria('lazo');
      await pumpScreen(tester, vm);

      final cabello = tester.widget<StyleMateCatalogChip>(
        find
            .byKey(
              const ValueKey<String>('register-subcategoria-grupo-cabello'),
            )
            .first,
      );
      expect(cabello.selected, isTrue);
      expect(
        find.byKey(const ValueKey<String>('register-subcategoria-chip-lazo')),
        findsNothing,
      );
      expect(vm.form.subcategoria, 'lazo');
    });

    testWidgets('guardar conserva la subcategoría múltiple', (tester) async {
      final service = _Service();
      final vm = buildVm(service);
      await pumpScreen(tester, vm);
      await _elegirCategoria(tester, 'Accesorios');
      for (final id in <String>['aretes', 'cadena', 'pulsera']) {
        await tester.tap(
          find.byKey(ValueKey<String>('register-subcategoria-chip-$id')).first,
        );
        await tester.pumpAndSettle();
      }

      final guardar = find.byKey(const ValueKey<String>('register-guardar'));
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();

      expect(service.ultimaSubcategoria, 'aretes,cadena,pulsera');
    });
  });
}
