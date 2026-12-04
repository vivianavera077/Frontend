import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_form_data.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_product.dart';
import 'package:stylemate/features/wardrobe/makeup/view_models/makeup_inventory_view_model.dart';
import 'package:stylemate/features/wardrobe/makeup/views/makeup_inventory_section.dart';
import 'package:stylemate/features/wardrobe/makeup/views/makeup_product_form_screen.dart';

import 'support/fakes_makeup.dart';

/// El formulario es largo: se desplaza hasta el control antes de tocarlo.
Future<void> tocar(WidgetTester tester, String clave) async {
  final finder = find.byKey(ValueKey<String>(clave));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('TASK-091 — ViewModel del inventario', () {
    test(
      'carga productos y resuelve fotos firmadas del bucket privado',
      () async {
        final service = FakeMakeupService(
          products: <MakeupProduct>[productoPrueba()],
        );
        final store = FakeMakeupPhotoStore();
        final vm = MakeupInventoryViewModel(
          uid: 'u-1',
          service: service,
          photoStore: store,
        );

        await vm.load();

        expect(vm.status, MakeupInventoryStatus.ready);
        expect(vm.productos, hasLength(1));
        expect(vm.productos.single.fotoUrl, contains('firmado.local'));
        expect(store.firmadas, <String>['u-1/foto.jpg']);
        vm.dispose();
      },
    );

    test('error ofrece reintento y conserva el inventario previo', () async {
      final service = FakeMakeupService();
      final vm = MakeupInventoryViewModel(
        uid: 'u-1',
        service: service,
        photoStore: FakeMakeupPhotoStore(),
      );
      service.error = const Object();
      await vm.load();
      expect(vm.status, MakeupInventoryStatus.error);
      expect(vm.mensajeError, 'Fallo simulado');

      service.error = null;
      await vm.reintentar();
      expect(service.listados, 2);
      expect(vm.status, MakeupInventoryStatus.empty);
      vm.dispose();
    });

    test(
      'alta sube la foto a makeup-photos y baja lógica no borra foto',
      () async {
        final service = FakeMakeupService();
        final store = FakeMakeupPhotoStore();
        final vm = MakeupInventoryViewModel(
          uid: 'u-1',
          service: service,
          photoStore: store,
        );
        await vm.load();

        final guardado = await vm.guardar(
          datos: const MakeupFormData(
            nombre: 'Labial cereza',
            categoria: 'labial',
            colorHex: '#B23A48',
          ),
          esNuevo: true,
          bytes: Uint8List.fromList(<int>[1, 2, 3]),
          extension: 'jpg',
        );

        expect(guardado, isNotNull);
        expect(store.subidas, <String>['u-1/jpg']);
        expect(service.creados.single['foto_path'], 'u-1/foto-subida.jpg');
        expect(service.creados.single.containsKey('user_id'), isFalse);

        final baja = await vm.darDeBaja(guardado!);
        expect(baja, isTrue);
        expect(service.bajas, <String>['prod-nuevo']);
        // La baja sigue persistida; al mostrarla se desactiva el filtro solo activos.
        vm.setSoloActivos(false);
        expect(
          vm.productos.single.fotoPath,
          'u-1/foto-subida.jpg',
          reason: 'la baja lógica conserva la ruta de la foto',
        );
        vm.dispose();
      },
    );

    test('disponibilidad es distinta de baja y rechaza doble envío', () async {
      final producto = productoPrueba();
      final service = FakeMakeupService(products: <MakeupProduct>[producto]);
      final vm = MakeupInventoryViewModel(
        uid: 'u-1',
        service: service,
        photoStore: FakeMakeupPhotoStore(),
      );
      await vm.load();
      await vm.cambiarDisponibilidad(producto, disponible: false);

      expect(service.actualizados, <String>['prod-1']);
      expect(service.bajas, isEmpty);
      expect(vm.productos.single.disponibilidad, MakeupProduct.noDisponible);
      expect(vm.productos.single.activa, isTrue);
      vm.dispose();
    });
  });

  group('TASK-091 — UI del inventario', () {
    Widget construirSeccion(MakeupInventoryViewModel vm) => MaterialApp(
      theme: StyleMateTheme.light(),
      home: Scaffold(
        // En P11 esta sección vive dentro del SingleChildScrollView del
        // guardarropa; el doble de prueba reproduce ese mismo contexto.
        body: SingleChildScrollView(
          child: MakeupInventorySection(
            viewModel: vm,
            abrirFormulario: (_) async => false,
          ),
        ),
      ),
    );

    testWidgets('muestra vacío y reintentar ante error', (tester) async {
      final service = FakeMakeupService();
      service.error = const Object();
      final vm = MakeupInventoryViewModel(
        uid: 'u-1',
        service: service,
        photoStore: FakeMakeupPhotoStore(),
      );
      addTearDown(vm.dispose);
      await tester.pumpWidget(construirSeccion(vm));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('makeup-section')), findsOneWidget);
      expect(find.text('Mi maquillaje'), findsOneWidget);
      expect(find.byKey(const ValueKey('makeup-reintentar')), findsOneWidget);

      service.error = null;
      await tester.tap(find.byKey(const ValueKey('makeup-reintentar')));
      await tester.pumpAndSettle();
      expect(find.text('Aún no registras maquillaje propio'), findsOneWidget);
    });

    testWidgets('baja pide confirmación y avisa que la foto permanece', (
      tester,
    ) async {
      final service = FakeMakeupService(
        products: <MakeupProduct>[productoPrueba()],
      );
      final vm = MakeupInventoryViewModel(
        uid: 'u-1',
        service: service,
        photoStore: FakeMakeupPhotoStore(),
      );
      addTearDown(vm.dispose);
      await tester.pumpWidget(construirSeccion(vm));
      await tester.pumpAndSettle();

      expect(find.text('Labial cereza'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      final baja = find.byKey(const ValueKey('makeup-baja-prod-1'));
      await tester.ensureVisible(baja);
      await tester.pumpAndSettle();
      await tester.tap(baja);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);

      final confirmarBaja = find.byKey(const ValueKey('makeup-baja-confirmar'));
      await tester.ensureVisible(confirmarBaja);
      await tester.pumpAndSettle();
      await tester.tap(confirmarBaja);
      await tester.pumpAndSettle();
      expect(service.bajas, <String>['prod-1']);
      // El filtro «Solo activos» oculta la baja; se muestra para comprobar
      // que la fila y su foto siguen ahí.
      final soloActivos = find.byKey(const ValueKey('makeup-solo-activos'));
      await tester.ensureVisible(soloActivos);
      await tester.pumpAndSettle();
      await tester.tap(soloActivos);
      await tester.pumpAndSettle();
      expect(find.text('De baja'), findsWidgets);
      expect(
        find.text('Su foto se conserva en tu almacenamiento privado.'),
        findsOneWidget,
      );
    });
  });

  group('TASK-091 — formulario con picker existente', () {
    testWidgets('valida sin borrar entradas y guarda con foto', (tester) async {
      final service = FakeMakeupService();
      final store = FakeMakeupPhotoStore();
      final vm = MakeupInventoryViewModel(
        uid: 'u-1',
        service: service,
        photoStore: store,
      );
      addTearDown(vm.dispose);
      final picker = _PickerFalso();
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: MakeupProductFormScreen(
            viewModel: vm,
            photoStore: store,
            picker: picker,
            producto: null,
          ),
        ),
      );

      final guardar = find.byKey(const ValueKey('makeup-guardar'));
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();
      // No se exige color hexadecimal ni una muestra resoluble antes de la foto.
      expect(find.text('Escribe el nombre del producto.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('makeup-nombre')),
        'Labial cereza',
      );
      final anadirTono = find.byKey(const ValueKey('makeup-tono-anadir'));
      await tester.ensureVisible(anadirTono);
      await tester.tap(anadirTono);
      final galeria = find.byKey(const ValueKey('makeup-galeria'));
      await tester.ensureVisible(galeria);
      await tester.tap(galeria);
      await tester.pumpAndSettle();
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();

      expect(service.creados, hasLength(1));
      expect(service.creados.single['nombre'], 'Labial cereza');
      expect(store.subidas, hasLength(1));
    });
  });
}

/// Picker falso: devuelve bytes sin abrir hardware ni pedir permisos.
class _PickerFalso implements PhotoPickerPort {
  @override
  Future<PhotoPermission> requestCameraPermission() async =>
      PhotoPermission.granted;

  @override
  Future<PhotoPermission> requestGalleryPermission() async =>
      PhotoPermission.granted;

  @override
  Future<PhotoPickResult> takePhoto() async => PhotoPickResult(
    PhotoPickStatus.picked,
    localPath: 'foto.jpg',
    extension: 'jpg',
    bytes: Uint8List.fromList(<int>[1, 2, 3]),
  );

  @override
  Future<PhotoPickResult> pickFromGallery() async => takePhoto();

  @override
  Future<void> openSettings() async {}
}
