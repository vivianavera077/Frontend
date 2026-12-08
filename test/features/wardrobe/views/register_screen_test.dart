import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/models/subcategoria_catalog.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';
import 'package:stylemate/features/wardrobe/views/register_screen.dart';

const PreparedPhoto photo = PreparedPhoto(
  localPath: '/tmp/foto.jpg',
  storagePath: 'uid-1/foto.jpg',
  signedUrl: 'https://ejemplo.invalid/foto.jpg',
);

class _TestService extends GarmentService {
  _TestService({this.failTimes = 0});

  int failTimes;
  int insertCalls = 0;
  int updateCalls = 0;

  @override
  Future<List<Garment>> listMine(String uid) async => const <Garment>[];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();

  @override
  Future<Garment> updateGarment({
    required String uid,
    required String id,
    required Map<String, dynamic> campos,
  }) async {
    updateCalls++;
    return Garment.fromMap(<String, dynamic>{
      'id': id,
      'photo_path': 'uid-1/foto.jpg',
      'categoria': 'calzado',
      'created_at': '2026-11-21T10:00:00Z',
    });
  }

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
    insertCalls++;
    if (failTimes > 0) {
      failTimes--;
      throw Exception('network');
    }
    return Garment.fromMap(<String, dynamic>{
      'id': 'g-1',
      'photo_path': photoPath,
      'categoria': categoria,
      'es_favorita': esFavorita,
      'created_at': '2026-11-21T10:00:00Z',
    });
  }
}

Future<void> pumpScreen(WidgetTester tester, RegisterViewModel vm) async {
  // P14B añade metadatos y la tarjeta de color: el formulario es más alto.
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

Future<void> chooseCategory(WidgetTester tester, String label) async {
  // TASK-101: las categorías viven en un carrusel horizontal, no en una fila.
  final chip = find.text(label);
  await tester.ensureVisible(chip);
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

void main() {
  group('P14 — Registrar prenda', () {
    testWidgets(
      'una sola pantalla: catálogo cerrado, color y sin subcategoría',
      (tester) async {
        final vm = RegisterViewModel(
          garmentService: _TestService(),
          uid: 'uid-1',
          photo: photo,
        );
        await pumpScreen(tester, vm);

        // TASK-125: cabecera única con logo y los textos del espacio.
        expect(find.text('Mi armario'), findsOneWidget);
        expect(find.text('Añade una nueva prenda a tu closet'), findsOneWidget);
        // Sin indicador 1-2-3 ni botón «Siguiente».
        expect(find.text('Siguiente'), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('register-continuar')),
          findsNothing,
        );

        expect(
          find.byKey(const ValueKey<String>('register-categoria')),
          findsOneWidget,
        );
        // TASK-109: el aviso de selección manual se retiró de la categoría.
        expect(find.text(WardrobeMessages.manualCategoryNotice), findsNothing);
        // TASK-125: la subcategoría se retiró del formulario.
        expect(
          find.byKey(const ValueKey<String>('register-subcategoria')),
          findsNothing,
        );
        // La tarjeta de color está en la misma pantalla que la categoría.
        expect(
          find.byKey(const ValueKey<String>('register-color')),
          findsOneWidget,
        );
        // El único botón final guarda.
        expect(
          find.byKey(const ValueKey<String>('register-guardar')),
          findsOneWidget,
        );

        // Catálogo cerrado: las 9 etiquetas se muestran agrupadas en chips.
        expect(GarmentFormState.categorias, hasLength(9));
        expect(find.text('Blusas y tops'), findsOneWidget);
        expect(find.text('Accesorios'), findsOneWidget);
        await chooseCategory(tester, 'Calzado');
        expect(vm.form.categoria, 'calzado');
      },
    );

    testWidgets('categoría vacía impide guardar y guía a la categoría', (
      tester,
    ) async {
      final service = _TestService();
      final vm = RegisterViewModel(
        garmentService: service,
        uid: 'uid-1',
        photo: photo,
      );
      await pumpScreen(tester, vm);

      await tester.tap(find.byKey(const ValueKey<String>('register-guardar')));
      await tester.pumpAndSettle();

      // No se crea la prenda y el formulario NO se reemplaza por el error
      // genérico: el aviso vive junto a la sección de categoría.
      expect(service.insertCalls, 0);
      expect(vm.status, RegisterState.form);
      expect(
        find.byKey(const ValueKey<String>('register-error')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('register-categoria-error')),
        findsOneWidget,
      );
      expect(find.text(WardrobeMessages.categoryRequired), findsOneWidget);

      // Se conservan foto, categoría, color y CTA.
      expect(
        find.byKey(const ValueKey<String>('register-categoria')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-color')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-guardar')),
        findsOneWidget,
      );

      // Al elegir la categoría desaparece el aviso y sí guarda.
      await chooseCategory(tester, 'Calzado');
      expect(
        find.byKey(const ValueKey<String>('register-categoria-error')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey<String>('register-guardar')));
      await tester.pumpAndSettle();
      expect(service.insertCalls, 1);
      expect(vm.status, RegisterState.exito);
    });

    testWidgets('en edición, sin categoría no se actualiza y se avisa', (
      tester,
    ) async {
      final service = _TestService();
      final base = Garment.fromMap(<String, dynamic>{
        'id': 'g-1',
        'photo_path': 'uid-1/g.jpg',
        'categoria': 'calzado',
        'created_at': '2026-11-21T10:00:00Z',
      });
      final vm = RegisterViewModel.forEdit(
        garmentService: service,
        uid: 'uid-1',
        garment: base.copyWith(categoria: ''),
      );
      await pumpScreen(tester, vm);

      final guardar = find.byKey(const ValueKey<String>('register-guardar'));
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();

      expect(service.insertCalls, 0);
      expect(service.updateCalls, 0);
      expect(vm.status, RegisterState.form);
      expect(
        find.byKey(const ValueKey<String>('register-categoria-error')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-error')),
        findsNothing,
      );
    });

    testWidgets('guardar con categoría muestra éxito y vincula la foto', (
      tester,
    ) async {
      final service = _TestService();
      final vm = RegisterViewModel(
        garmentService: service,
        uid: 'uid-1',
        photo: photo,
      );
      await pumpScreen(tester, vm);

      await chooseCategory(tester, 'Blusas y tops');
      await tester.tap(find.byKey(const ValueKey<String>('register-guardar')));
      await tester.pumpAndSettle();

      expect(service.insertCalls, 1);
      expect(vm.status, RegisterState.exito);
      expect(find.text('¡Una nueva pieza en tu armario!'), findsOneWidget);
      expect(find.text(WardrobeMessages.registerSuccess), findsOneWidget);
      expect(find.text('Guardar'), findsNothing);
    });

    testWidgets('fallo de inserción ofrece reintentar sin duplicar', (
      tester,
    ) async {
      final service = _TestService(failTimes: 1);
      final vm = RegisterViewModel(
        garmentService: service,
        uid: 'uid-1',
        photo: photo,
      );
      await pumpScreen(tester, vm);

      await chooseCategory(tester, 'Vestidos');
      await tester.tap(find.byKey(const ValueKey<String>('register-guardar')));
      await tester.pumpAndSettle();
      expect(vm.status, RegisterState.error);
      expect(
        find.byKey(const ValueKey<String>('register-error')),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(StyleMateButton, 'Reintentar'));
      await tester.pumpAndSettle();

      expect(vm.status, RegisterState.exito);
      expect(service.insertCalls, 2);
    });
    testWidgets('accesorios: el selector agrupado conserva los IDs', (
      tester,
    ) async {
      final vm = RegisterViewModel(
        garmentService: _TestService(),
        uid: 'uid-1',
        photo: photo,
      );
      await pumpScreen(tester, vm);
      await chooseCategory(tester, 'Accesorios');

      for (final id in <String>[
        SubcategoriaCatalog.reloj,
        SubcategoriaCatalog.cadena,
        SubcategoriaCatalog.aretes,
        SubcategoriaCatalog.pulsera,
        SubcategoriaCatalog.cinturon,
        SubcategoriaCatalog.otroAccesorio,
      ]) {
        expect(
          find.byKey(ValueKey<String>('register-subcategoria-chip-$id')),
          findsWidgets,
          reason: id,
        );
      }
      final grupo = find.byKey(
        const ValueKey<String>('register-subcategoria-grupo-cabello'),
      );
      expect(grupo, findsWidgets);
      // TASK-143: el cabello es una sola opción general, sin chips
      // individuales duplicados.
      for (final id in <String>[
        SubcategoriaCatalog.vincha,
        SubcategoriaCatalog.lazo,
        SubcategoriaCatalog.mono,
        SubcategoriaCatalog.pinza,
        SubcategoriaCatalog.brocheCabello,
        SubcategoriaCatalog.coletero,
      ]) {
        expect(
          find.byKey(ValueKey<String>('register-subcategoria-chip-$id')),
          findsNothing,
          reason: id,
        );
      }
      final grupoVisible = find.text('Cabello');
      await tester.ensureVisible(grupoVisible);
      await tester.tap(grupoVisible);
      await tester.pumpAndSettle();
      expect(vm.form.subcategoria, SubcategoriaCatalog.grupoCabello);
    });
  });
}
