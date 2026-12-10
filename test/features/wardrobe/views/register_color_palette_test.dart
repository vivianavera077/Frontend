// TASK-168: la IA propone categoría y color; los lápices permiten corregirlos
// y la detección nunca bloquea el guardado.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/garment_analysis.dart';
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
  int insertCalls = 0;
  String? lastColor;
  String? lastColorId;
  String? lastCategoria;
  String? lastNombreEtiqueta;
  Map<String, dynamic>? lastCampos;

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
    lastColor = color;
    lastColorId = colorId;
    lastCategoria = categoria;
    lastNombreEtiqueta = nombreEtiqueta;
    return Garment.fromMap(<String, dynamic>{
      'id': 'g-1',
      'photo_path': photoPath,
      'categoria': categoria,
      'created_at': '2026-11-21T10:00:00Z',
    });
  }

  @override
  Future<Garment> updateGarment({
    required String uid,
    required String id,
    required Map<String, dynamic> campos,
  }) async {
    lastCampos = campos;
    return Garment.fromMap(<String, dynamic>{
      'id': id,
      'photo_path': 'u/f.jpg',
      'categoria': 'calzado',
      'created_at': '2026-11-21T10:00:00Z',
    });
  }
}

class _AnalizadorFijo implements GarmentAnalysisPort {
  _AnalizadorFijo(this.resultado, {this.completar});

  final GarmentAnalysis resultado;
  final Completer<void>? completar;
  int llamadas = 0;

  @override
  Future<GarmentAnalysis> analyze({
    required String imagePath,
    required Uint8List bytes,
  }) async {
    llamadas++;
    if (completar != null) {
      await completar!.future;
    }
    return resultado;
  }
}

class _AnalizadorQueFalla implements GarmentAnalysisPort {
  @override
  Future<GarmentAnalysis> analyze({
    required String imagePath,
    required Uint8List bytes,
  }) async => throw StateError('sin IA');
}

Future<void> _pump(
  WidgetTester tester,
  RegisterViewModel vm, {
  GarmentAnalysisPort? analisis,
}) async {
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
      home: RegisterScreen(
        viewModel: vm,
        analysis: analisis ?? _AnalizadorFijo(const GarmentAnalysis()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

RegisterViewModel _vm([_Service? service]) => RegisterViewModel(
  garmentService: service ?? _Service(),
  uid: 'u',
  photo: _foto,
  photoBytes: Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF]),
);

Finder _fila(String clave) => find.byKey(ValueKey<String>(clave));

/// TASK-190: escribe una categoría en el diálogo del lápiz y confirma.
Future<void> _escribirCategoria(WidgetTester tester, String texto) async {
  await tester.tap(_fila('register-analisis-categoria'));
  await tester.pumpAndSettle();
  await tester.enterText(_fila('register-analisis-categoria-campo'), texto);
  await tester.tap(_fila('register-analisis-categoria-aceptar'));
  await tester.pumpAndSettle();
}

/// TASK-180: replica la estructura real de `main.dart`. La raíz de la app
/// depende de `MediaQuery` (allí, `reduceMotion`) y el builder de la ruta crea
/// el `RegisterViewModel` en cada reconstrucción. El teclado cambia
/// `MediaQuery`, la ruta se reconstruye y, si la pantalla no conserva su
/// ViewModel, el formulario se reinicia.
class _RaizComoMain extends StatefulWidget {
  const _RaizComoMain({required this.analisis});

  final GarmentAnalysisPort analisis;

  @override
  State<_RaizComoMain> createState() => _RaizComoMainState();
}

class _RaizComoMainState extends State<_RaizComoMain> {
  @override
  Widget build(BuildContext context) {
    // Como main.dart: la raíz depende de MediaQuery (teclado).
    MediaQuery.maybeOf(context);
    return MaterialApp(
      theme: StyleMateTheme.light(),
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => RegisterScreen(
          viewModel: RegisterViewModel(
            garmentService: _Service(),
            uid: 'u',
            photo: _foto,
            photoBytes: Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF]),
          ),
          analysis: widget.analisis,
        ),
      ),
    );
  }
}

Future<void> _pumpRaiz(
  WidgetTester tester,
  GarmentAnalysisPort analisis,
) async {
  tester.view.physicalSize = const Size(1200, 4200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetViewInsets();
  });
  await tester.pumpWidget(_RaizComoMain(analisis: analisis));
  await tester.pumpAndSettle();
}

void main() {
  group('TASK-168 — análisis automático de la prenda', () {
    testWidgets('muestra «Analizando…» y luego categoría y color', (
      tester,
    ) async {
      final completar = Completer<void>();
      final analizador = _AnalizadorFijo(
        const GarmentAnalysis(categoria: 'pantalones', color: 'Rojo'),
        completar: completar,
      );
      final vm = _vm();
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
          home: RegisterScreen(viewModel: vm, analysis: analizador),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('✨ Analizando prenda con IA...'), findsOneWidget);
      expect(analizador.llamadas, 1);

      completar.complete();
      await tester.pumpAndSettle();

      expect(find.text('✨ Analizando prenda con IA...'), findsNothing);
      expect(vm.form.categoria, 'pantalones');
      expect(vm.form.color, 'Rojo');
      expect(find.text('Categoría:'), findsOneWidget);
      expect(find.text('Pantalones'), findsOneWidget);
      expect(find.text('Color:'), findsOneWidget);
      expect(find.text('Rojo'), findsOneWidget);
      // Los selectores anteriores ya no están en la pantalla.
      expect(_fila('register-categoria'), findsNothing);
      expect(_fila('register-color'), findsNothing);
    });

    testWidgets('el lápiz de categoría abre el diálogo y actualiza la fila', (
      tester,
    ) async {
      final vm = _vm();
      await _pump(tester, vm);

      await tester.tap(_fila('register-analisis-categoria'));
      await tester.pumpAndSettle();
      expect(find.text('Categoría de la prenda'), findsOneWidget);
      expect(_fila('register-analisis-categoria-campo'), findsOneWidget);

      await tester.enterText(
        _fila('register-analisis-categoria-campo'),
        '  VÉSTIDOS ',
      );
      await tester.tap(_fila('register-analisis-categoria-aceptar'));
      await tester.pumpAndSettle();

      expect(vm.form.categoria, 'vestidos');
      expect(find.text('Vestidos'), findsOneWidget);
    });

    testWidgets('TASK-190: «Zapatos» se mapea al ID real calzado', (
      tester,
    ) async {
      final vm = _vm();
      await _pump(tester, vm);

      await _escribirCategoria(tester, 'Zapatos');

      expect(vm.form.categoria, 'calzado');
      expect(find.text('Calzado'), findsOneWidget);
    });

    testWidgets(
      'TASK-190: categoría inválida conserva la anterior y muestra el error',
      (tester) async {
        final vm = _vm();
        await _pump(
          tester,
          vm,
          analisis: _AnalizadorFijo(
            const GarmentAnalysis(categoria: 'pantalones'),
          ),
        );
        expect(vm.form.categoria, 'pantalones');

        await _escribirCategoria(tester, 'Sombreros');

        expect(vm.form.categoria, 'pantalones');
        expect(find.text('Categoría inválida'), findsOneWidget);
        expect(find.text('Pantalones'), findsOneWidget);
      },
    );

    testWidgets('el lápiz de color abre el diálogo y actualiza la fila', (
      tester,
    ) async {
      final vm = _vm();
      await _pump(tester, vm);

      await tester.tap(_fila('register-analisis-color'));
      await tester.pumpAndSettle();
      await tester.enterText(
        _fila('register-analisis-color-campo'),
        'Verde agua',
      );
      await tester.tap(_fila('register-analisis-color-aceptar'));
      await tester.pumpAndSettle();

      expect(vm.form.color, 'Verde agua');
      expect(vm.form.colorId, 'verde-agua');
      expect(find.text('Verde agua'), findsOneWidget);
      expect(find.textContaining('#'), findsNothing);
    });

    testWidgets(
      'TASK-180: aceptar un color manual tras la detección conserva la categoría',
      (tester) async {
        final vm = _vm();
        await _pump(
          tester,
          vm,
          analisis: _AnalizadorFijo(
            const GarmentAnalysis(categoria: 'pantalones', color: 'Rojo'),
          ),
        );
        expect(vm.form.categoria, 'pantalones');
        expect(vm.form.color, 'Rojo');

        await tester.tap(_fila('register-analisis-color'));
        await tester.pumpAndSettle();
        await tester.enterText(
          _fila('register-analisis-color-campo'),
          'verde oliva',
        );
        await tester.tap(_fila('register-analisis-color-aceptar'));
        await tester.pumpAndSettle();

        expect(vm.form.categoria, 'pantalones');
        expect(vm.form.color, 'verde oliva');
      },
    );

    testWidgets(
      'TASK-180: el teclado no reinicia el formulario ni descarta el color',
      (tester) async {
        await _pumpRaiz(
          tester,
          _AnalizadorFijo(
            const GarmentAnalysis(categoria: 'pantalones', color: 'Rojo'),
          ),
        );
        expect(find.text('Pantalones'), findsOneWidget);
        expect(find.text('Rojo'), findsOneWidget);

        await tester.tap(_fila('register-analisis-color'));
        await tester.pumpAndSettle();
        // Al enfocar el campo aparece el teclado: MediaQuery cambia y la ruta
        // se reconstruye, como en el dispositivo.
        tester.view.viewInsets = const FakeViewPadding(bottom: 600);
        await tester.pumpAndSettle();

        await tester.enterText(
          _fila('register-analisis-color-campo'),
          'verde oliva',
        );
        await tester.tap(_fila('register-analisis-color-aceptar'));
        await tester.pumpAndSettle();

        expect(find.text('Pantalones'), findsOneWidget);
        expect(find.text('verde oliva'), findsOneWidget);

        // Al ocultarse el teclado tampoco se pierde lo aceptado.
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(find.text('Pantalones'), findsOneWidget);
        expect(find.text('verde oliva'), findsOneWidget);
      },
    );

    testWidgets('TASK-180: un color vacío limpia solo el color', (
      tester,
    ) async {
      final vm = _vm();
      await _pump(
        tester,
        vm,
        analisis: _AnalizadorFijo(
          const GarmentAnalysis(categoria: 'pantalones', color: 'Rojo'),
        ),
      );
      expect(vm.form.categoria, 'pantalones');
      expect(vm.form.color, 'Rojo');

      await tester.tap(_fila('register-analisis-color'));
      await tester.pumpAndSettle();
      await tester.enterText(_fila('register-analisis-color-campo'), '');
      await tester.tap(_fila('register-analisis-color-aceptar'));
      await tester.pumpAndSettle();

      expect(vm.form.categoria, 'pantalones');
      expect(vm.form.color, isEmpty);
      expect(vm.form.colorId, isNull);
      expect(find.text('Pantalones'), findsOneWidget);
    });

    testWidgets('TASK-180: etiqueta visible, editable y persistida', (
      tester,
    ) async {
      final service = _Service();
      final vm = _vm(service);
      await _pump(tester, vm);

      final campo = _fila('register-etiqueta-campo');
      expect(campo, findsOneWidget);
      expect(find.text('Etiqueta (opcional)'), findsOneWidget);
      expect(tester.widget<TextField>(campo).maxLength, 60);

      await tester.enterText(campo, 'Blusa playera');
      await tester.pumpAndSettle();
      expect(vm.form.nombreEtiqueta, 'Blusa playera');

      await _escribirCategoria(tester, 'Blusas y tops');

      final guardar = _fila('register-guardar');
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();

      expect(service.insertCalls, 1);
      expect(service.lastNombreEtiqueta, 'Blusa playera');
    });

    testWidgets('TASK-180: etiqueta vacía se guarda como null', (tester) async {
      final service = _Service();
      final vm = _vm(service);
      await _pump(tester, vm);

      await _escribirCategoria(tester, 'Vestidos');

      final guardar = _fila('register-guardar');
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();

      expect(service.insertCalls, 1);
      expect(service.lastNombreEtiqueta, isNull);
    });

    testWidgets('TASK-180: la etiqueta existente se muestra al editar', (
      tester,
    ) async {
      final service = _Service();
      final garment = Garment.fromMap(<String, dynamic>{
        'id': 'g-1',
        'photo_path': 'u/g.jpg',
        'categoria': 'calzado',
        'nombre_etiqueta': 'Tenis azules',
        'created_at': '2026-11-21T10:00:00Z',
      });
      final vm = RegisterViewModel.forEdit(
        garmentService: service,
        uid: 'u',
        garment: garment,
      );
      await _pump(tester, vm);

      final campo = tester.widget<TextField>(_fila('register-etiqueta-campo'));
      expect(campo.controller?.text, 'Tenis azules');

      final guardar = _fila('register-guardar');
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();

      expect(service.lastCampos?['nombre_etiqueta'], 'Tenis azules');
    });

    testWidgets('si la IA falla, los lápices fijan los valores', (
      tester,
    ) async {
      final vm = _vm();
      await _pump(tester, vm, analisis: _AnalizadorQueFalla());

      expect(find.text('✨ Analizando prenda con IA...'), findsNothing);
      expect(find.text('Sin definir'), findsNWidgets(2));

      await tester.tap(_fila('register-analisis-categoria'));
      await tester.pumpAndSettle();
      await tester.enterText(
        _fila('register-analisis-categoria-campo'),
        'Calzado',
      );
      await tester.tap(_fila('register-analisis-categoria-aceptar'));
      await tester.pumpAndSettle();

      await tester.tap(_fila('register-analisis-color'));
      await tester.pumpAndSettle();
      await tester.enterText(_fila('register-analisis-color-campo'), 'Negro');
      await tester.tap(_fila('register-analisis-color-aceptar'));
      await tester.pumpAndSettle();

      expect(vm.form.categoria, 'calzado');
      expect(vm.form.color, 'Negro');
    });

    testWidgets('lo confirmado persiste al guardar la prenda', (tester) async {
      final service = _Service();
      final vm = _vm(service);
      await _pump(
        tester,
        vm,
        analisis: _AnalizadorFijo(
          const GarmentAnalysis(categoria: 'pantalones', color: 'Rojo'),
        ),
      );

      final guardar = _fila('register-guardar');
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();

      expect(service.insertCalls, 1);
      expect(service.lastCategoria, 'pantalones');
      expect(service.lastColor, 'Rojo');
      expect(service.lastColorId, 'rojo');
    });

    testWidgets('TASK-190: se guarda lo editado a mano, no lo detectado', (
      tester,
    ) async {
      final service = _Service();
      final vm = _vm(service);
      await _pump(
        tester,
        vm,
        analisis: _AnalizadorFijo(
          const GarmentAnalysis(categoria: 'vestidos', color: 'Rojo'),
        ),
      );
      expect(vm.form.categoria, 'vestidos');
      expect(vm.form.color, 'Rojo');

      await _escribirCategoria(tester, 'Pantalones');
      await tester.tap(_fila('register-analisis-color'));
      await tester.pumpAndSettle();
      await tester.enterText(
        _fila('register-analisis-color-campo'),
        'Azul marino',
      );
      await tester.tap(_fila('register-analisis-color-aceptar'));
      await tester.pumpAndSettle();

      final guardar = _fila('register-guardar');
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();

      expect(service.insertCalls, 1);
      expect(service.lastCategoria, 'pantalones');
      expect(service.lastColor, 'Azul marino');
      expect(service.lastColorId, 'azul-marino');
    });
  });
}
