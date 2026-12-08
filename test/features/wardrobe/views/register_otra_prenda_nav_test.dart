import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';
import 'package:stylemate/features/wardrobe/views/register_screen.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

const PreparedPhoto _fotoInicial = PreparedPhoto(
  localPath: '/tmp/primera.jpg',
  storagePath: 'u/primera.jpg',
  signedUrl: 'https://firma.invalid/primera.jpg',
);

const PreparedPhoto _fotoNueva = PreparedPhoto(
  localPath: '/tmp/nueva.jpg',
  storagePath: 'u/nueva.jpg',
  signedUrl: 'https://firma.invalid/nueva.jpg',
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

class _Galeria extends StatelessWidget {
  const _Galeria();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(
        key: const ValueKey<String>('elegir-foto'),
        onPressed: () => Navigator.of(context).pop<PreparedPhoto>(_fotoNueva),
        child: const Text('Elegir foto'),
      ),
    ),
  );
}

/// TASK-125: el guardado ocurre en la misma pantalla del registro.
Future<void> irAGuardar(WidgetTester tester) async {
  await tester.ensureVisible(
    find.byKey(const ValueKey<String>('register-guardar')),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('«Registrar otra prenda» abre cámara/galería directamente y '
      'sustituye la ruta por un formulario limpio', (tester) async {
    tester.view.physicalSize = const Size(1200, 4200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final primero = RegisterViewModel(
      garmentService: _Service(),
      uid: 'u',
      photo: _fotoInicial,
    );
    RegisterViewModel? segundo;
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        navigatorKey: GlobalKey<NavigatorState>(),
        home: RegisterScreen(viewModel: primero),
        onGenerateRoute: (settings) {
          if (settings.name == WardrobeRoutes.gallery) {
            return MaterialPageRoute<PreparedPhoto>(
              settings: settings,
              builder: (_) => const _Galeria(),
            );
          }
          if (settings.name == WardrobeRoutes.register) {
            final foto = settings.arguments as PreparedPhoto;
            segundo = RegisterViewModel(
              garmentService: _Service(),
              uid: 'u',
              photo: foto,
            );
            return MaterialPageRoute<bool>(
              settings: settings,
              builder: (_) => RegisterScreen(viewModel: segundo!),
            );
          }
          return null;
        },
      ),
    );
    await tester.pumpAndSettle();
    addTearDown(() {
      primero.dispose();
      segundo?.dispose();
    });

    // Guardar primero para llegar al estado de éxito.
    final categoria = find.text('Blusas y tops');
    await tester.ensureVisible(categoria);
    await tester.tap(categoria);
    await tester.pumpAndSettle();
    await irAGuardar(tester);
    await tester.tap(find.byKey(const ValueKey<String>('register-guardar')));
    await tester.pumpAndSettle();
    expect(primero.status, RegisterState.exito);

    // «Añadir otra prenda»: no hay hoja intermedia; se abre directamente
    // cámara o galería como opciones dentro del flujo.
    await tester.tap(
      find.byKey(const ValueKey<String>('register-otra-prenda')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cámara'), findsOneWidget);
    expect(find.text('Galería'), findsOneWidget);

    await tester.tap(find.text('Galería'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('elegir-foto')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('elegir-foto')));
    await tester.pumpAndSettle();

    // Sin rutas duplicadas: solo queda una pantalla de registro.
    expect(find.byType(RegisterScreen), findsOneWidget);
    expect(segundo, isNotNull);
    expect(segundo!.photo.storagePath, 'u/nueva.jpg');
    expect(segundo!.form.categoria, isEmpty);
    expect(segundo!.form.ocasiones, isEmpty);
    expect(segundo!.form.color, isEmpty);
    expect(segundo!.status, RegisterState.form);
    expect(segundo!.registeredGarment, isNull);
  });
}
