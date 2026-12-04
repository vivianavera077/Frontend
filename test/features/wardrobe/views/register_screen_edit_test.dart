import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';
import 'package:stylemate/features/wardrobe/views/register_screen.dart';

class _EditService extends GarmentService {
  int updateCalls = 0;
  int insertCalls = 0;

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
    insertCalls++;
    throw StateError('P16 no debe insertar');
  }

  @override
  Future<Garment> updateGarment({
    required String uid,
    required String id,
    required Map<String, dynamic> campos,
  }) async {
    updateCalls++;
    return Garment.fromMap(<String, dynamic>{
      'id': id,
      'photo_path': 'uid-1/g.jpg',
      'categoria': campos['categoria'],
      'es_favorita': campos['es_favorita'] ?? false,
      'created_at': '2026-11-21T10:00:00Z',
    });
  }
}

Garment _garment() => Garment.fromMap(<String, dynamic>{
  'id': 'g-1',
  'photo_path': 'uid-1/g.jpg',
  'categoria': 'calzado',
  'nombre_etiqueta': 'Tenis azules',
  'subcategoria': 'tenis',
  'estilo': 'deportivo',
  'marca': 'Nike',
  'clima': 'templado',
  'ocasiones': <String>['diario'],
  'color_dominante': 'azul',
  'color': 'azul',
  'es_favorita': true,
  'created_at': '2026-11-21T10:00:00Z',
  'activa': true,
});

Future<void> pumpEdit(WidgetTester tester, RegisterViewModel vm) async {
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
      home: RegisterScreen(viewModel: vm),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('P16 — Editar prenda (RF-210)', () {
    testWidgets('precarga metadatos, ID solo lectura y ofrece cambiar foto', (
      tester,
    ) async {
      final vm = RegisterViewModel.forEdit(
        garmentService: _EditService(),
        uid: 'uid-sesion',
        garment: _garment(),
      );
      await pumpEdit(tester, vm);

      expect(find.text('Editar prenda'), findsWidgets);
      expect(
        find.byKey(const ValueKey<String>('edit-garment-id-value')),
        findsOneWidget,
      );
      expect(find.text('g-1'), findsOneWidget);
      expect(find.text('Tenis azules'), findsOneWidget);
      expect(find.text('Nike'), findsOneWidget);
      expect(
        find.widgetWithText(StyleMateButton, 'Cambiar foto'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(StyleMateButton, 'Guardar cambios'),
        findsOneWidget,
      );
      expect(find.widgetWithText(StyleMateButton, 'Guardar'), findsNothing);
    });

    testWidgets('«Conservar la foto actual» aparece tras elegir otra', (
      tester,
    ) async {
      final vm = RegisterViewModel.forEdit(
        garmentService: _EditService(),
        uid: 'uid-sesion',
        garment: _garment(),
      );
      await pumpEdit(tester, vm);

      vm.setNewPhoto(
        const PreparedPhoto(
          localPath: '/tmp/n.png',
          storagePath: 'uid-1/nuevo.png',
          signedUrl: 'https://ejemplo.invalid/nuevo.png',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Foto nueva'), findsOneWidget);
      expect(
        find.widgetWithText(TextButton, 'Conservar la foto actual'),
        findsOneWidget,
      );
      await tester.tap(
        find.widgetWithText(TextButton, 'Conservar la foto actual'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Foto actual'), findsOneWidget);
      expect(vm.newPhoto, isNull);
    });

    testWidgets('guardar actualiza sin registrar una prenda nueva', (
      tester,
    ) async {
      final service = _EditService();
      final vm = RegisterViewModel.forEdit(
        garmentService: service,
        uid: 'uid-sesion',
        garment: _garment(),
      );
      await pumpEdit(tester, vm);

      final guardar = find.byKey(const ValueKey<String>('register-guardar'));
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();

      expect(service.updateCalls, 1);
      expect(service.insertCalls, 0);
      expect(find.text('Cambios guardados'), findsOneWidget);
      expect(
        find.widgetWithText(StyleMateButton, 'Volver al armario'),
        findsOneWidget,
      );
    });
  });
}
