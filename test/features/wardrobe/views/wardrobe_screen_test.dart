import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';
import 'package:stylemate/features/wardrobe/views/wardrobe_screen.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

/// Servicio sin red: no hay filas en `garments` (CRUD = lote posterior).
class _EmptyGarmentService extends GarmentService {
  int listCalls = 0;
  final List<String> removedPaths = <String>[];

  @override
  Future<List<Garment>> listMine(String uid) async {
    listCalls++;
    return const <Garment>[];
  }

  @override
  Future<void> removeStoredPhoto(String path) async {
    removedPaths.add(path);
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

Future<void> pumpWardrobe(
  WidgetTester tester, {
  required WardrobeViewModel viewModel,
  List<PreparedPhoto> photosToReturn = const <PreparedPhoto>[],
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

/// Pulsa «+ Añadir prenda», que ahora abre directamente la pantalla de
/// registro (P14), donde ya está la elección de cámara o galería.
Future<void> pickPhoto(WidgetTester tester, [PreparedPhoto? photo]) async {
  await tester.tap(find.byKey(const ValueKey<String>('wardrobe-add-fab')));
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
        find.byKey(const ValueKey<String>('wardrobe-add-fab')),
        findsOneWidget,
      );
      expect(find.text('Agregar prenda'), findsNothing);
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
        find.byKey(const ValueKey<String>('wardrobe-add-fab')),
        findsOneWidget,
      );
    });

    testWidgets(
      'abre pantalla de registro al tocar el FAB y al guardar recarga',
      (tester) async {
        final service = _EmptyGarmentService();
        Object? capturedArgs;
        await pumpWardrobe(
          tester,
          viewModel: WardrobeViewModel(garmentService: service, uid: 'uid-1'),
          onRegister: (args) => capturedArgs = args,
        );
        final callsBefore = service.listCalls;

        await pickPhoto(tester);

        expect(
          find.byKey(const ValueKey<String>('fake-register-ok')),
          findsOneWidget,
        );
        expect(capturedArgs, isNull);

        await confirmRegister(tester);

        expect(
          find.byKey(const ValueKey<String>('fake-register-ok')),
          findsNothing,
        );
        expect(service.listCalls, greaterThan(callsBefore));
      },
    );

    testWidgets('cancelar registro vuelve a la pantalla sin dejar pendiente', (
      tester,
    ) async {
      await pumpWardrobe(tester, viewModel: newViewModel());

      await pickPhoto(tester);
      await cancelRegister(tester);

      expect(
        find.byKey(const ValueKey<String>('fake-register-ok')),
        findsNothing,
      );
    });

    testWidgets(
      'descartar desde pantalla de registro solo cancela esa acción',
      (tester) async {
        await pumpWardrobe(tester, viewModel: newViewModel());

        await pickPhoto(tester);
        await cancelRegister(tester);

        expect(
          find.byKey(const ValueKey<String>('fake-register-ok')),
          findsNothing,
        );
        expect(find.text('Tu armario está vacío'), findsOneWidget);
      },
    );

    testWidgets('volver a tocar el FAB vuelve a abrir el registro', (
      tester,
    ) async {
      final service = _EmptyGarmentService();
      await pumpWardrobe(
        tester,
        viewModel: WardrobeViewModel(garmentService: service, uid: 'uid-1'),
      );

      await pickPhoto(tester);
      await cancelRegister(tester);
      await pickPhoto(tester);
      await confirmRegister(tester);

      expect(
        find.byKey(const ValueKey<String>('fake-register-ok')),
        findsNothing,
      );
      expect(service.listCalls, greaterThan(0));
    });
  });

  group('TASK-149 — armario arriba', () {
    testWidgets('el contenido queda arriba con el armario vacío', (
      tester,
    ) async {
      await pumpWardrobe(tester, viewModel: newViewModel());

      // Sin centrado vertical: el encabezado arranca en el padding superior.
      expect(tester.getTopLeft(find.text('Mi armario')).dy, lessThan(160));
    });
  });

  group('TASK-137 — visor de foto en Mi armario', () {
    Future<void> pumpConPrenda(WidgetTester tester) async {
      await pumpWardrobe(
        tester,
        viewModel: WardrobeViewModel(
          garmentService: _OneGarmentService(),
          uid: 'uid-1',
        ),
      );
    }

    Finder foto() => find.byKey(const ValueKey<String>('garment-photo-g-1'));

    testWidgets('tocar la foto abre el visor y la X vuelve al armario', (
      tester,
    ) async {
      await pumpConPrenda(tester);
      expect(foto(), findsOneWidget);

      await tester.tap(foto());
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('visor-foto-prenda')),
        findsOneWidget,
      );
      expect(find.byTooltip('Cerrar'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('visor-foto-cerrar')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('visor-foto-prenda')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('garment-card-g-1')),
        findsOneWidget,
      );
    });

    testWidgets('el gesto atrás cierra el visor sin romper la navegación', (
      tester,
    ) async {
      await pumpConPrenda(tester);
      await tester.tap(foto());
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('visor-foto-prenda')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('garment-card-g-1')),
        findsOneWidget,
      );
    });

    testWidgets('deslizar hacia abajo cierra el visor', (tester) async {
      await pumpConPrenda(tester);
      await tester.tap(foto());
      await tester.pumpAndSettle();

      await tester.drag(
        find.byKey(const ValueKey<String>('visor-foto-prenda')),
        const Offset(0, 180),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('visor-foto-prenda')),
        findsNothing,
      );
    });

    testWidgets('la tarjeta conserva sus acciones', (tester) async {
      await pumpConPrenda(tester);

      await tester.tap(find.byKey(const ValueKey<String>('garment-menu-g-1')));
      await tester.pumpAndSettle();

      expect(find.text('Ver detalle'), findsOneWidget);
      expect(find.text('Editar'), findsOneWidget);
      expect(find.text('Cambiar disponibilidad'), findsOneWidget);
      expect(find.text('Dar de baja'), findsOneWidget);
    });
  });

  group('TASK-142 — miniatura completa de la prenda', () {
    testWidgets('la foto de la tarjeta usa contain sobre fondo neutro', (
      tester,
    ) async {
      await pumpWardrobe(
        tester,
        viewModel: WardrobeViewModel(
          garmentService: _OneGarmentService(),
          uid: 'uid-1',
        ),
      );

      final tarjeta = find.byKey(const ValueKey<String>('garment-card-g-1'));
      final foto = tester.widget<StyleMatePhoto>(
        find
            .descendant(of: tarjeta, matching: find.byType(StyleMatePhoto))
            .first,
      );
      expect(foto.fit, BoxFit.contain);
      expect(foto.backgroundColor, const Color(0xFFF7F4FA));
    });
  });

  group('TASK-141 — registro incompleto pendiente', () {
    const pendiente = PendingPhoto(
      storagePath: 'uid-1/pendiente.png',
      signedUrl: 'https://firma.invalid/pendiente.png',
    );

    Future<void> sembrarPendiente() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      expect(await const PendingPhotoStore().add(pendiente), isTrue);
    }

    testWidgets('aparece la tarjeta compacta con minifoto y dos acciones', (
      tester,
    ) async {
      await sembrarPendiente();
      await pumpWardrobe(tester, viewModel: newViewModel());

      expect(
        find.byKey(ValueKey<String>('pending-${pendiente.storagePath}')),
        findsOneWidget,
      );
      expect(find.text('Registro incompleto'), findsOneWidget);
      expect(find.text('Continuar registro'), findsOneWidget);
      expect(find.text('Descartar'), findsOneWidget);
      // Ya no está el bloque largo explicativo anterior.
      expect(
        find.textContaining('permanece en tu almacenamiento privado'),
        findsNothing,
      );
    });

    testWidgets('«Continuar registro» abre el registro con esa foto', (
      tester,
    ) async {
      await sembrarPendiente();
      PreparedPhoto? recibida;
      await pumpWardrobe(
        tester,
        viewModel: newViewModel(),
        onRegister: (argumentos) =>
            recibida = argumentos is PreparedPhoto ? argumentos : null,
      );

      await tester.tap(find.text('Continuar registro'));
      await tester.pumpAndSettle();

      expect(recibida, isNotNull);
      expect(recibida!.storagePath, pendiente.storagePath);
      expect(recibida!.signedUrl, pendiente.signedUrl);
    });

    testWidgets('«Descartar» borra el pendiente y no reaparece al recargar', (
      tester,
    ) async {
      await sembrarPendiente();
      final service = _EmptyGarmentService();
      await pumpWardrobe(
        tester,
        viewModel: WardrobeViewModel(garmentService: service, uid: 'uid-1'),
      );
      expect(find.text('Continuar registro'), findsOneWidget);

      await tester.tap(find.text('Descartar'));
      await tester.pumpAndSettle();

      expect(find.text('Continuar registro'), findsNothing);
      // Se intentó borrar el objeto real de Storage.
      expect(service.removedPaths, <String>[pendiente.storagePath]);

      // Recarga equivalente a reabrir la app sobre el mismo almacenamiento.
      await tester.pumpWidget(const SizedBox());
      await pumpWardrobe(tester, viewModel: newViewModel());
      expect(find.text('Continuar registro'), findsNothing);
    });
  });
}
