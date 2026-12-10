// TASK-125-FE — El registro es una sola pantalla: foto, categoría manual,
// color manual y «Guardar». Estas pruebas antes recorrían las etapas 1-2-3;
// se ajustan al formulario único porque las etapas se retiraron por encargo.

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/subcategoria_catalog.dart';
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

/// La tarjeta de análisis está en la misma pantalla; solo se asegura visible.
Future<void> _irAlColor(WidgetTester tester) async {
  await tester.ensureVisible(
    find.byKey(const ValueKey<String>('register-analisis-color')),
  );
  await tester.pumpAndSettle();
}

/// Escribe rojo en el diálogo de color y lo confirma con «Aceptar».
Future<void> _elegirColor(WidgetTester tester) async {
  await _irAlColor(tester);
  await tester.tap(
    find.byKey(const ValueKey<String>('register-analisis-color')),
  );
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const ValueKey<String>('register-analisis-color-campo')),
    'Rojo',
  );
  await tester.tap(
    find.byKey(const ValueKey<String>('register-analisis-color-aceptar')),
  );
  await tester.pumpAndSettle();
}

/// Escribe la categoría en el diálogo del lápiz y la confirma con «Aceptar».
Future<void> _elegirCategoria(WidgetTester tester, String etiqueta) async {
  final lapiz = find.byKey(
    const ValueKey<String>('register-analisis-categoria'),
  );
  await tester.ensureVisible(lapiz);
  await tester.pumpAndSettle();
  await tester.tap(lapiz);
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const ValueKey<String>('register-analisis-categoria-campo')),
    etiqueta,
  );
  await tester.tap(
    find.byKey(const ValueKey<String>('register-analisis-categoria-aceptar')),
  );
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

      // TASK-161: sin tarjeta de cabecera; la pantalla empieza en la foto.
      expect(find.text('Mi armario'), findsNothing);
      expect(find.text('Añade una nueva prenda a tu closet'), findsNothing);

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
        find.byKey(const ValueKey<String>('register-analisis-categoria')),
        findsOneWidget,
      );
      await _irAlColor(tester);
      expect(
        find.byKey(const ValueKey<String>('register-analisis-color')),
        findsOneWidget,
      );
      expect(find.text('Color:'), findsOneWidget);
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
        expect(vm.form.colorId, 'rojo');
        expect(find.text('Rojo'), findsOneWidget);

        // El lápiz se reabre con el valor actual para corregirlo.
        await tester.tap(
          find.byKey(const ValueKey<String>('register-analisis-color')),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TextFormField>(
                find.byKey(
                  const ValueKey<String>('register-analisis-color-campo'),
                ),
              )
              .initialValue,
          'Rojo',
        );
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(vm.form.colorId, 'rojo');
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
        find.byKey(const ValueKey<String>('register-analisis-color')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-guardar')),
        findsOneWidget,
      );
    });

    testWidgets('color escrito: texto libre y catálogo desde el lápiz', (
      tester,
    ) async {
      final vm = buildVm();
      await pumpScreen(tester, vm);
      await _irAlColor(tester);

      final lapiz = find.byKey(
        const ValueKey<String>('register-analisis-color'),
      );
      final campo = find.byKey(
        const ValueKey<String>('register-analisis-color-campo'),
      );
      final aceptar = find.byKey(
        const ValueKey<String>('register-analisis-color-aceptar'),
      );

      // 1) Cualquier texto no vacío se acepta.
      await tester.tap(lapiz);
      await tester.pumpAndSettle();
      await tester.enterText(campo, '12345');
      await tester.tap(aceptar);
      await tester.pumpAndSettle();
      expect(vm.form.color, '12345');

      // 2) Nombre común del traductor: se resuelve a un color real.
      await tester.tap(lapiz);
      await tester.pumpAndSettle();
      await tester.enterText(campo, 'Rosa pastel');
      await tester.tap(aceptar);
      await tester.pumpAndSettle();
      expect(vm.form.color, contains('Rosa pastel'));

      // 3) Nombre del catálogo: conserva su ID estable.
      await tester.tap(lapiz);
      await tester.pumpAndSettle();
      await tester.enterText(campo, 'Rojo');
      await tester.tap(aceptar);
      await tester.pumpAndSettle();
      expect(vm.form.colorId, 'rojo');
    });

    testWidgets('un HEX escrito se muestra como nombre, nunca como código', (
      tester,
    ) async {
      final vm = buildVm();
      await pumpScreen(tester, vm);
      await _irAlColor(tester);

      await tester.tap(
        find.byKey(const ValueKey<String>('register-analisis-color')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('register-analisis-color-campo')),
        '#0F0',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('register-analisis-color-aceptar')),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('#'), findsNothing);
      expect(vm.form.colorId, isNotNull);
    });

    testWidgets('accesorios: sin chips de subcategoría en la interfaz', (
      tester,
    ) async {
      final vm = buildVm();
      await pumpScreen(tester, vm);
      await _elegirCategoria(tester, 'Accesorios');
      expect(vm.form.categoria, 'accesorios');

      // TASK-193: la subcategoría se retiró de la UI; el catálogo sigue en el
      // modelo pero no se pinta ningún chip ni el grupo de cabello.
      expect(
        find.byKey(const ValueKey<String>('register-subcategoria-accesorios')),
        findsNothing,
      );
      expect(
        find.byKey(
          const ValueKey<String>('register-subcategoria-grupo-cabello'),
        ),
        findsNothing,
      );
      for (final id in <String>[
        ...SubcategoriaCatalog.accesorios,
        SubcategoriaCatalog.grupoCabello,
      ]) {
        expect(
          find.byKey(ValueKey<String>('register-subcategoria-chip-$id')),
          findsNothing,
          reason: id,
        );
      }
    });

    testWidgets('un valor histórico se conserva al guardar sin tocarlo', (
      tester,
    ) async {
      final service = _Service();
      final vm = buildVm(service);
      vm.setCategoria('accesorios');
      vm.setSubcategoria('lazo');
      await pumpScreen(tester, vm);

      // Sin chips visibles, el dato histórico sigue en el formulario.
      expect(
        find.byKey(const ValueKey<String>('register-subcategoria-chip-lazo')),
        findsNothing,
      );
      expect(vm.form.subcategoria, 'lazo');

      final guardar = find.byKey(const ValueKey<String>('register-guardar'));
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();

      expect(service.ultimaSubcategoria, 'lazo');
    });

    testWidgets('guardar sin subcategoría envía null', (tester) async {
      final service = _Service();
      final vm = buildVm(service);
      await pumpScreen(tester, vm);
      await _elegirCategoria(tester, 'Calzado');

      final guardar = find.byKey(const ValueKey<String>('register-guardar'));
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();

      expect(service.ultimaSubcategoria, isNull);
    });
  });
}
