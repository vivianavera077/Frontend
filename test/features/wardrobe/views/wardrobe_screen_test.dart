import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';
import 'package:stylemate/features/wardrobe/views/wardrobe_screen.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

/// Servicio sin red: no hay filas en `garments` (CRUD = lote posterior).
class _EmptyGarmentService extends GarmentService {
  int listCalls = 0;

  @override
  Future<List<Garment>> listMine(String uid) async {
    listCalls++;
    return const <Garment>[];
  }

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();
}

/// Servicio con una prenda para comprobar el estado «ready».
class _OneGarmentService extends GarmentService {
  @override
  Future<List<Garment>> listMine(String uid) async => <Garment>[
    Garment.fromMap(<String, dynamic>{
      'id': 'g-1',
      'photo_path': 'uid-1/g-1.png',
      'categoria': 'blusas-tops',
      'es_favorita': false,
      'created_at': '2026-11-21T10:00:00Z',
    }),
  ];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();
}

/// Ruta falsa que simula el retorno de cámara/galería con una foto preparada.
class _FakePhotoReturnScreen extends StatelessWidget {
  const _FakePhotoReturnScreen({required this.photo});

  final PreparedPhoto photo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          key: ValueKey<String>('return-${photo.storagePath}'),
          onPressed: () => Navigator.of(context).pop<PreparedPhoto>(photo),
          child: Text('Devolver ${photo.storagePath}'),
        ),
      ),
    );
  }
}

/// P14 falso: permite confirmar o cancelar para comprobar ambas salidas.
class _FakeRegisterScreen extends StatelessWidget {
  const _FakeRegisterScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              key: const ValueKey<String>('fake-register-ok'),
              onPressed: () => Navigator.of(context).pop<bool>(true),
              child: const Text('Registrar'),
            ),
            TextButton(
              key: const ValueKey<String>('fake-register-cancel'),
              onPressed: () => Navigator.of(context).pop<bool>(false),
              child: const Text('Cancelar'),
            ),
          ],
        ),
      ),
    );
  }
}

PreparedPhoto _photo(int n) => PreparedPhoto(
  localPath: '/tmp/foto$n.png',
  storagePath: 'uid-1/foto$n.png',
  signedUrl: 'https://ejemplo.invalid/foto$n.png',
);

Future<void> pumpWardrobe(
  WidgetTester tester, {
  required WardrobeViewModel viewModel,
  required List<PreparedPhoto> photosToReturn,
  void Function(Object? arguments)? onRegister,
}) async {
  final queue = List<PreparedPhoto>.from(photosToReturn);
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    viewModel.dispose();
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: WardrobeScreen(viewModel: viewModel),
      onGenerateRoute: (settings) {
        if (settings.name == WardrobeRoutes.camera ||
            settings.name == WardrobeRoutes.gallery) {
          final photo = queue.removeAt(0);
          return MaterialPageRoute<PreparedPhoto>(
            settings: settings,
            builder: (_) => _FakePhotoReturnScreen(photo: photo),
          );
        }
        if (settings.name == WardrobeRoutes.register) {
          onRegister?.call(settings.arguments);
          return MaterialPageRoute<bool>(
            settings: settings,
            builder: (_) => const _FakeRegisterScreen(),
          );
        }
        return null;
      },
    ),
  );
  await tester.pumpAndSettle();
}

/// Pulsa «+ Añadir prenda», elige galería y devuelve la foto: deja la
/// navegación situada en P14 (flujo unificado, sin formulario intermedio).
Future<void> pickPhoto(WidgetTester tester, PreparedPhoto photo) async {
  await tester.tap(find.widgetWithText(StyleMateButton, '+ Añadir prenda'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Elegir de la galería'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey<String>('return-${photo.storagePath}')));
  await tester.pumpAndSettle();
}

Future<void> confirmRegister(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey<String>('fake-register-ok')));
  await tester.pumpAndSettle();
}

Future<void> cancelRegister(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey<String>('fake-register-cancel')));
  await tester.pumpAndSettle();
}

WardrobeViewModel newViewModel() =>
    WardrobeViewModel(garmentService: _EmptyGarmentService(), uid: 'uid-1');

void main() {
  group('TASK-008 UX — botón «+ Añadir prenda» y flujo foto → P14', () {
    testWidgets('el botón está visible con el armario vacío', (tester) async {
      await pumpWardrobe(
        tester,
        viewModel: newViewModel(),
        photosToReturn: const <PreparedPhoto>[],
      );

      expect(find.text('Tu armario está vacío'), findsOneWidget);
      expect(
        find.widgetWithText(StyleMateButton, '+ Añadir prenda'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(StyleMateButton, 'Agregar prenda'),
        findsNothing,
      );
    });

    testWidgets('el botón sigue visible cuando hay prendas', (tester) async {
      await pumpWardrobe(
        tester,
        viewModel: WardrobeViewModel(
          garmentService: _OneGarmentService(),
          uid: 'uid-1',
        ),
        photosToReturn: const <PreparedPhoto>[],
      );

      expect(find.text('Tu armario está vacío'), findsNothing);
      expect(find.text('blusas-tops'), findsWidgets);
      expect(
        find.widgetWithText(StyleMateButton, '+ Añadir prenda'),
        findsOneWidget,
      );
    });

    testWidgets('la foto confirmada abre P14 y al guardar no queda pendiente', (
      tester,
    ) async {
      final service = _EmptyGarmentService();
      final photo = _photo(1);
      Object? capturedArgs;
      await pumpWardrobe(
        tester,
        viewModel: WardrobeViewModel(garmentService: service, uid: 'uid-1'),
        photosToReturn: <PreparedPhoto>[photo],
        onRegister: (args) => capturedArgs = args,
      );
      final callsBefore = service.listCalls;

      await pickPhoto(tester, photo);

      expect(
        find.byKey(const ValueKey<String>('fake-register-ok')),
        findsOneWidget,
      );
      expect(capturedArgs, same(photo));
      expect(
        find.byKey(const ValueKey<String>('pending-uid-1/foto1.png')),
        findsNothing,
      );

      await confirmRegister(tester);

      expect(
        find.byKey(const ValueKey<String>('fake-register-ok')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('pending-uid-1/foto1.png')),
        findsNothing,
      );
      expect(service.listCalls, greaterThan(callsBefore));
    });

    testWidgets('cancelar P14 conserva la foto pendiente sin duplicarla', (
      tester,
    ) async {
      final photo = _photo(1);
      await pumpWardrobe(
        tester,
        viewModel: newViewModel(),
        photosToReturn: <PreparedPhoto>[photo, photo],
      );

      await pickPhoto(tester, photo);
      await cancelRegister(tester);
      expect(
        find.byKey(const ValueKey<String>('pending-uid-1/foto1.png')),
        findsOneWidget,
      );
      expect(find.text('Pendiente'), findsOneWidget);

      // Elegir la misma ruta de Storage otra vez no crea una segunda entrada.
      await pickPhoto(tester, photo);
      await cancelRegister(tester);
      expect(
        find.byKey(const ValueKey<String>('pending-uid-1/foto1.png')),
        findsOneWidget,
      );
      expect(find.text('Pendiente'), findsOneWidget);
      expect(find.text('Aún sin prenda registrada'), findsOneWidget);
    });

    testWidgets(
      'descartar quita solo esa foto y avisa que el objeto permanece',
      (tester) async {
        final first = _photo(1);
        final second = _photo(2);
        await pumpWardrobe(
          tester,
          viewModel: newViewModel(),
          photosToReturn: <PreparedPhoto>[first, second],
        );
        await pickPhoto(tester, first);
        await cancelRegister(tester);
        await pickPhoto(tester, second);
        await cancelRegister(tester);

        await tester.tap(
          find.byKey(const ValueKey<String>('discard-uid-1/foto1.png')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('pending-uid-1/foto1.png')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('pending-uid-1/foto2.png')),
          findsOneWidget,
        );
        expect(find.text('Pendiente'), findsOneWidget);
        expect(
          find.textContaining('permanece en tu almacenamiento privado'),
          findsOneWidget,
        );
      },
    );

    testWidgets('retomar una pendiente la registra, la retira y recarga', (
      tester,
    ) async {
      final service = _EmptyGarmentService();
      await pumpWardrobe(
        tester,
        viewModel: WardrobeViewModel(garmentService: service, uid: 'uid-1'),
        photosToReturn: <PreparedPhoto>[_photo(1)],
      );
      await pickPhoto(tester, _photo(1));
      await cancelRegister(tester);
      final callsBefore = service.listCalls;

      await tester.tap(
        find.byKey(const ValueKey<String>('register-uid-1/foto1.png')),
      );
      await tester.pumpAndSettle();
      await confirmRegister(tester);

      expect(
        find.byKey(const ValueKey<String>('pending-uid-1/foto1.png')),
        findsNothing,
      );
      expect(service.listCalls, greaterThan(callsBefore));
    });
  });
}
