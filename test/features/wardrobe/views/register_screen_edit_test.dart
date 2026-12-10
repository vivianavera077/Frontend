// TASK-125-FE (ajuste) — En «Editar prenda» se ve la prenda y se cambian
// foto, categoría y color. «Guardar» queda al final del formulario.
// Las etapas 1-2-3 se retiraron: estas pruebas ya no las recorren.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';
import 'package:stylemate/features/wardrobe/views/register_screen.dart';

class _EditService extends GarmentService {
  int updateCalls = 0;
  int insertCalls = 0;
  Map<String, dynamic>? ultimosCampos;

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
    ultimosCampos = campos;
    return Garment.fromMap(<String, dynamic>{
      'id': id,
      'photo_path': 'uid-1/g.jpg',
      'categoria': campos['categoria'],
      'color': campos['color'],
      'color_dominante': campos['color_dominante'],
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

/// Escribe rojo en el diálogo de color y lo confirma con «Aceptar».
Future<void> _elegirRojo(WidgetTester tester) async {
  await tester.ensureVisible(
    find.byKey(const ValueKey<String>('register-analisis-color')),
  );
  await tester.pumpAndSettle();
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

void main() {
  group('P16 — Editar prenda (RF-210)', () {
    testWidgets('muestra la prenda con foto, categoría y color editables', (
      tester,
    ) async {
      final vm = RegisterViewModel.forEdit(
        garmentService: _EditService(),
        uid: 'uid-sesion',
        garment: _garment(),
      );
      await pumpEdit(tester, vm);

      expect(find.text('Editar prenda'), findsWidgets);
      // TASK-108: el ID interno ya no se muestra al usuario.
      expect(
        find.byKey(const ValueKey<String>('edit-garment-id-value')),
        findsNothing,
      );
      expect(
        find.widgetWithText(StyleMateButton, 'Cambiar foto'),
        findsOneWidget,
      );
      // Categoría por chips y tarjeta de color, igual que en el registro.
      expect(
        find.byKey(const ValueKey<String>('register-analisis-categoria')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-analisis-color')),
        findsOneWidget,
      );
      // El resto del formulario no se muestra.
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
        expect(find.byKey(ValueKey<String>(key)), findsNothing, reason: key);
      }
      // TASK-193: la subcategoría ya no se muestra al editar.
      expect(find.text('Subcategoría'), findsNothing);
      // «Guardar» dentro del formulario, después de color y categoría.
      final guardar = find.byKey(const ValueKey<String>('register-guardar'));
      expect(guardar, findsOneWidget);
      expect(
        tester.getTopLeft(guardar).dy,
        greaterThan(
          tester
              .getTopLeft(
                find.byKey(const ValueKey<String>('register-analisis-color')),
              )
              .dy,
        ),
      );
      expect(
        tester.getTopLeft(guardar).dy,
        greaterThan(
          tester
              .getTopLeft(
                find.byKey(
                  const ValueKey<String>('register-analisis-categoria'),
                ),
              )
              .dy,
        ),
      );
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

    testWidgets('categoría y color se actualizan y viajan en el UPDATE', (
      tester,
    ) async {
      final service = _EditService();
      final vm = RegisterViewModel.forEdit(
        garmentService: service,
        uid: 'uid-sesion',
        garment: _garment(),
      );
      await pumpEdit(tester, vm);

      // Cambia la categoría por error de elección: lápiz + diálogo de texto.
      final lapiz = find.byKey(
        const ValueKey<String>('register-analisis-categoria'),
      );
      await tester.ensureVisible(lapiz);
      await tester.pumpAndSettle();
      await tester.tap(lapiz);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('register-analisis-categoria-campo')),
        'Faldas',
      );
      await tester.tap(
        find.byKey(
          const ValueKey<String>('register-analisis-categoria-aceptar'),
        ),
      );
      await tester.pumpAndSettle();
      expect(vm.form.categoria, 'faldas');

      await _elegirRojo(tester);
      expect(vm.form.colorId, 'rojo');

      final guardar = find.byKey(const ValueKey<String>('register-guardar'));
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();

      expect(service.updateCalls, 1);
      expect(service.insertCalls, 0);
      expect(service.ultimosCampos?['categoria'], 'faldas');
      expect(service.ultimosCampos?['color'], 'Rojo');
      expect(service.ultimosCampos?['color_dominante'], 'rojo');
      expect(find.text('Cambios guardados'), findsOneWidget);
      expect(
        find.widgetWithText(StyleMateButton, 'Volver al armario'),
        findsOneWidget,
      );
    });

    testWidgets('en edición, escribir un color libre lo aplica y persiste', (
      tester,
    ) async {
      final service = _EditService();
      final vm = RegisterViewModel.forEdit(
        garmentService: service,
        uid: 'uid-sesion',
        garment: _garment(),
      );
      await pumpEdit(tester, vm);

      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('register-analisis-color')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('register-analisis-color')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('register-analisis-color-campo')),
        'Verde agua',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('register-analisis-color-aceptar')),
      );
      await tester.pumpAndSettle();

      expect(vm.form.color, 'Verde agua');
      expect(vm.form.colorId, 'verde-agua');
      expect(find.textContaining('#'), findsNothing);

      final guardar = find.byKey(const ValueKey<String>('register-guardar'));
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();

      expect(service.updateCalls, 1);
      expect(service.insertCalls, 0);
      expect(service.ultimosCampos?['color'], 'Verde agua');
      expect(service.ultimosCampos?['color_dominante'], 'verde-agua');
      // TASK-193: la subcategoría histórica («tenis») no se muestra ni se
      // toca; el UPDATE la conserva tal cual.
      expect(service.ultimosCampos?['subcategoria'], 'tenis');
    });
  });
}
