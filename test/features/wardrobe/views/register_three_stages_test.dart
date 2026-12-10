// TASK-125-FE — El flujo de tres etapas se retiró por encargo (registro en
// una sola pantalla). Este archivo se conserva ajustado para cubrir el
// formulario único: sin indicador 1-2-3, guardado real y layout accesible.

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

class _Servicio extends GarmentService {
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
    return Garment.fromMap(<String, dynamic>{
      'id': 'g-1',
      'photo_path': photoPath,
      'categoria': categoria,
      'created_at': '2026-11-21T10:00:00Z',
    });
  }
}

Future<void> _pump(WidgetTester tester, RegisterViewModel vm) async {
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

Future<void> _elegirCategoria(WidgetTester tester, String etiqueta) async {
  // TASK-190: la categoría se escribe en el diálogo del lápiz.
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

/// Escribe azul en el diálogo de color y lo confirma con «Aceptar».
Future<void> _elegirColor(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const ValueKey<String>('register-analisis-color')),
  );
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const ValueKey<String>('register-analisis-color-campo')),
    'Azul',
  );
  await tester.tap(
    find.byKey(const ValueKey<String>('register-analisis-color-aceptar')),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('TASK-125 — registro de una sola pantalla', () {
    testWidgets('sin indicador 1-2-3 y con guardado real', (tester) async {
      final servicio = _Servicio();
      final vm = RegisterViewModel(
        garmentService: servicio,
        uid: 'u',
        photo: _foto,
      );
      await _pump(tester, vm);

      expect(find.textContaining('Paso 1 de 3'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('register-continuar')),
        findsNothing,
      );
      expect(find.text('¡Una nueva pieza en tu armario!'), findsNothing);

      await _elegirCategoria(tester, 'Blusas y tops');
      await tester.tap(find.byKey(const ValueKey<String>('register-guardar')));
      await tester.pumpAndSettle();

      expect(servicio.insertCalls, 1);
      expect(vm.status, RegisterState.exito);
      expect(find.text('¡Una nueva pieza en tu armario!'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('register-otra-prenda')),
        findsOneWidget,
      );
    });

    testWidgets('320 dp y fuente 200 %: desplaza sin desborde', (tester) async {
      final vm = RegisterViewModel(
        garmentService: _Servicio(),
        uid: 'u',
        photo: _foto,
      );
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        vm.dispose();
      });
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: MediaQueryData(
              size: const Size(320, 800),
              devicePixelRatio: 1.0,
              textScaler: TextScaler.linear(2.0),
            ),
            child: MaterialApp(
              theme: StyleMateTheme.light(),
              home: RegisterScreen(viewModel: vm),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await _elegirCategoria(tester, 'Blusas y tops');
      final guardar = find.byKey(const ValueKey<String>('register-guardar'));
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      expect(guardar, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('la confirmación resume solo categoría y color', (
      tester,
    ) async {
      final vm = RegisterViewModel(
        garmentService: _Servicio(),
        uid: 'u',
        photo: _foto,
      );
      await _pump(tester, vm);

      await _elegirCategoria(tester, 'Vestidos');
      await _elegirColor(tester);
      final guardar = find.byKey(const ValueKey<String>('register-guardar'));
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();

      expect(find.text('Categoría'), findsOneWidget);
      expect(find.text('Vestidos'), findsOneWidget);
      expect(find.text('Color'), findsOneWidget);
      expect(find.text('Azul'), findsOneWidget);
      // TASK-128: el resumen confirmado no expone códigos HEX.
      expect(find.textContaining('#'), findsNothing);
      // Los metadatos retirados no se resumen.
      expect(find.text('Estilo'), findsNothing);
      expect(find.text('Ocasiones'), findsNothing);
      // Sin dato técnico ni de otra cuenta en la confirmación.
      expect(find.textContaining('u/f.jpg'), findsNothing);
      expect(find.textContaining('https://firma.invalid'), findsNothing);
    });
  });
}
