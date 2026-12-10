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
  // TASK-190: la categoría se escribe en el diálogo del lápiz de análisis.
  final lapiz = find.byKey(
    const ValueKey<String>('register-analisis-categoria'),
  );
  await tester.ensureVisible(lapiz);
  await tester.pumpAndSettle();
  await tester.tap(lapiz);
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const ValueKey<String>('register-analisis-categoria-campo')),
    label,
  );
  await tester.tap(
    find.byKey(const ValueKey<String>('register-analisis-categoria-aceptar')),
  );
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

        // TASK-161: sin tarjeta de cabecera; la pantalla empieza en la foto.
        expect(find.text('Mi armario'), findsNothing);
        expect(find.text('Añade una nueva prenda a tu closet'), findsNothing);
        // Sin indicador 1-2-3 ni botón «Siguiente».
        expect(find.text('Siguiente'), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('register-continuar')),
          findsNothing,
        );

        expect(
          find.byKey(const ValueKey<String>('register-analisis-categoria')),
          findsOneWidget,
        );
        // TASK-109: el aviso de selección manual se retiró de la categoría.
        expect(find.text(WardrobeMessages.manualCategoryNotice), findsNothing);
        // TASK-125: la subcategoría se retiró del formulario.
        expect(
          find.byKey(const ValueKey<String>('register-subcategoria')),
          findsNothing,
        );
        // La fila de color vive en la misma tarjeta de análisis.
        expect(
          find.byKey(const ValueKey<String>('register-analisis-color')),
          findsOneWidget,
        );
        // El único botón final guarda.
        expect(
          find.byKey(const ValueKey<String>('register-guardar')),
          findsOneWidget,
        );

        // Catálogo cerrado: la hoja del lápiz ofrece las 9 categorías.
        expect(GarmentFormState.categorias, hasLength(9));
        await chooseCategory(tester, 'Calzado');
        expect(vm.form.categoria, 'calzado');
        expect(find.text('Calzado'), findsOneWidget);
      },
    );

    testWidgets('sin foto: marco punteado dorado y texto de detección', (
      tester,
    ) async {
      final vm = RegisterViewModel(
        garmentService: _TestService(),
        uid: 'uid-1',
        photo: const PreparedPhoto(
          localPath: '',
          storagePath: '',
          signedUrl: '',
        ),
      );
      await pumpScreen(tester, vm);

      expect(
        find.text('Sube una foto para detectar categoría y color'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.checkroom_outlined), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('register-tomar-foto')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-galeria')),
        findsOneWidget,
      );
      // TASK-161: no hay cabecera con logo encima del área de foto.
      expect(find.text('Mi armario'), findsNothing);
    });

    testWidgets('320 dp: el formulario se adapta sin desbordes', (
      tester,
    ) async {
      final vm = RegisterViewModel(
        garmentService: _TestService(),
        uid: 'uid-1',
        photo: photo,
      );
      tester.view.physicalSize = const Size(320, 1400);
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

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey<String>('register-guardar')),
        findsOneWidget,
      );
    });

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
        find.byKey(const ValueKey<String>('register-analisis-categoria')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-analisis-color')),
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
    testWidgets('accesorios: la subcategoría ya no se maneja en la interfaz', (
      tester,
    ) async {
      final vm = RegisterViewModel(
        garmentService: _TestService(),
        uid: 'uid-1',
        photo: photo,
      );
      await pumpScreen(tester, vm);
      await chooseCategory(tester, 'Accesorios');
      expect(vm.form.categoria, 'accesorios');

      // TASK-193: sin selector de subcategoría ni chips, tampoco para el
      // cabello. El dato sigue existiendo en el modelo, pero no en la UI.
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
      expect(find.text('Subcategoría'), findsNothing);
      // El resto del formulario (color y guardado) sigue disponible.
      expect(
        find.byKey(const ValueKey<String>('register-analisis-color')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-guardar')),
        findsOneWidget,
      );
    });
  });
}
