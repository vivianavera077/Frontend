import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/assistant/views/assistant_chat_sheet.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';
import 'package:stylemate/features/wardrobe/views/wardrobe_screen.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';
import 'package:stylemate/features/wardrobe/widgets/garment_color_view.dart';
import 'package:stylemate/features/wardrobe/widgets/perchero_del_dia.dart';
import 'package:stylemate/features/wardrobe/widgets/wardrobe_header.dart';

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

/// Servicio con tres prendas: dos disponibles y una en lavandería.
class _TresPrendasService extends GarmentService {
  @override
  Future<List<Garment>> listMine(String uid) async => <Garment>[
    Garment.fromMap(<String, dynamic>{
      'id': 'g-1',
      'photo_path': 'uid-1/g-1.png',
      'categoria': 'blusas-tops',
      'nombre_etiqueta': 'Blusa',
      'color': 'rojo',
      'created_at': '2026-11-21T10:00:00Z',
    }),
    Garment.fromMap(<String, dynamic>{
      'id': 'g-2',
      'photo_path': 'uid-1/g-2.png',
      'categoria': 'pantalones',
      'nombre_etiqueta': 'Pantalón',
      'created_at': '2026-11-21T10:00:00Z',
    }),
    Garment.fromMap(<String, dynamic>{
      'id': 'g-3',
      'photo_path': 'uid-1/g-3.png',
      'categoria': 'calzado',
      'nombre_etiqueta': 'Tenis',
      'disponibilidad': 'lavanderia',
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

/// Servicio con una prenda de color libre escrito por la usuaria, sin ID de
/// catálogo (TASK-202).
class _ColorLibreService extends GarmentService {
  @override
  Future<List<Garment>> listMine(String uid) async => <Garment>[
    Garment.fromMap(<String, dynamic>{
      'id': 'g-libre',
      'photo_path': 'uid-1/g-libre.png',
      'categoria': 'blusas-tops',
      'nombre_etiqueta': 'Blusa libre',
      'color': 'verde agua y naranja',
      'created_at': '2026-12-10T10:00:00Z',
    }),
  ];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();
}

/// Servicio con dos prendas para comprobar el chip «Favoritos» (TASK-203).
class _FavoritasService extends GarmentService {
  @override
  Future<List<Garment>> listMine(String uid) async => <Garment>[
    Garment.fromMap(<String, dynamic>{
      'id': 'g-fav',
      'photo_path': 'uid-1/g-fav.png',
      'categoria': 'blusas-tops',
      'nombre_etiqueta': 'Favorita',
      'es_favorita': true,
      'created_at': '2026-11-21T10:00:00Z',
    }),
    Garment.fromMap(<String, dynamic>{
      'id': 'g-otra',
      'photo_path': 'uid-1/g-otra.png',
      'categoria': 'pantalones',
      'nombre_etiqueta': 'Otra',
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
      expect(foto.backgroundColor, StyleMateColors.oldMoneyPhotoBackground);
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

  group('TASK-159 — rediseño de Mi armario', () {
    Future<WardrobeViewModel> pumpTres(WidgetTester tester) async {
      final vm = WardrobeViewModel(
        garmentService: _TresPrendasService(),
        uid: 'uid-1',
      );
      await pumpWardrobe(tester, viewModel: vm);
      return vm;
    }

    testWidgets('encabezado: logo oficial, título, subtítulo y contador', (
      tester,
    ) async {
      await pumpTres(tester);

      // TASK-200: mismo logo oficial de 84 y sin wordmark «StyleMate».
      final logo = tester.widget<StyleMateLogo>(find.byType(StyleMateLogo));
      expect(logo.width, 84);
      expect(find.text('StyleMate'), findsNothing);
      expect(find.text('Mi armario'), findsOneWidget);
      expect(find.text('Estilista IA'), findsOneWidget);
      expect(find.text('3 prendas · 2 disponibles'), findsOneWidget);
    });

    testWidgets('contador: solo el total cuando todas están disponibles', (
      tester,
    ) async {
      await pumpWardrobe(
        tester,
        viewModel: WardrobeViewModel(
          garmentService: _OneGarmentService(),
          uid: 'uid-1',
        ),
      );

      expect(find.text('1 prenda'), findsOneWidget);
    });

    testWidgets('buscador con lupa y sin filtro duplicado; los chips filtran', (
      tester,
    ) async {
      final vm = await pumpTres(tester);

      expect(find.byIcon(Icons.search), findsOneWidget);
      // TASK-203: el icono de filtro se retiró del buscador; los chips ya
      // filtran el armario.
      expect(
        find.byKey(const ValueKey<String>('wardrobe-filter-button')),
        findsNothing,
      );

      // Los chips de categoría siguen aplicando el filtro real.
      final chip = find
          .byKey(const ValueKey<String>('wardrobe-category-chip-calzado'))
          .first;
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(vm.filters.categorias, contains('calzado'));
    });

    testWidgets('chip seleccionado dorado con texto oscuro', (tester) async {
      await pumpTres(tester);

      final chipFinder = find
          .byKey(const ValueKey<String>('wardrobe-category-chip-calzado'))
          .first;
      await tester.ensureVisible(chipFinder);
      await tester.pumpAndSettle();
      await tester.tap(chipFinder);
      await tester.pumpAndSettle();

      final chip = tester.widget<FilterChip>(chipFinder);
      expect(chip.selected, isTrue);
      expect(chip.selectedColor, StyleMateColors.oldMoneyGold);
      expect(chip.labelStyle?.color, StyleMateColors.oldMoneyText);
    });

    testWidgets('tarjeta: chip sobre la foto, nombre en negrita y color', (
      tester,
    ) async {
      await pumpTres(tester);

      final tarjeta = find.byKey(const ValueKey<String>('garment-card-g-1'));
      final foto = tester.getRect(
        find.descendant(of: tarjeta, matching: find.byType(StyleMatePhoto)),
      );
      // TASK-173: el chip de estado sigue sobre la foto; el menú de 3 puntos
      // ya no vive allí, sino junto al nombre en la zona inferior.
      final chip = tester.getRect(
        find.byKey(const ValueKey<String>('garment-availability-g-1')),
      );
      final menu = tester.getRect(
        find.byKey(const ValueKey<String>('garment-menu-g-1')),
      );
      expect(foto.contains(chip.center), isTrue);
      expect(foto.contains(menu.center), isFalse);
      expect(find.text('Disponible'), findsWidgets);

      final nombre = tester.widget<Text>(
        find.descendant(of: tarjeta, matching: find.text('Blusa')),
      );
      expect(nombre.style?.fontWeight, FontWeight.w700);
    });

    testWidgets('FAB dorado abajo a la derecha', (tester) async {
      await pumpTres(tester);

      final fab = tester.widget<FloatingActionButton>(
        find.byKey(const ValueKey<String>('wardrobe-add-fab')),
      );
      expect(fab.backgroundColor, StyleMateColors.oldMoneyGold);
      final rect = tester.getRect(
        find.byKey(const ValueKey<String>('wardrobe-add-fab')),
      );
      expect(rect.right, greaterThan(600));
      expect(rect.bottom, greaterThan(2000));
    });
  });

  group('TASK-173 — reubicación de acciones en la tarjeta', () {
    testWidgets(
      'chip arriba a la izquierda, corazón arriba a la derecha y menú junto '
      'al nombre',
      (tester) async {
        await pumpWardrobe(
          tester,
          viewModel: WardrobeViewModel(
            garmentService: _OneGarmentService(),
            uid: 'uid-1',
          ),
        );

        final tarjeta = find.byKey(const ValueKey<String>('garment-card-g-1'));
        final foto = tester.getRect(
          find.descendant(of: tarjeta, matching: find.byType(StyleMatePhoto)),
        );
        final chip = tester.getRect(
          find.byKey(const ValueKey<String>('garment-availability-g-1')),
        );
        final menu = tester.getRect(
          find.byKey(const ValueKey<String>('garment-menu-g-1')),
        );
        final corazon = tester.getRect(
          find.byKey(const ValueKey<String>('favorite-toggle')),
        );
        final nombre = tester.getRect(
          find.descendant(of: tarjeta, matching: find.text('blusas-tops')),
        );

        // Chip: esquina superior izquierda y sobre la foto.
        expect(chip.center.dx, lessThan(foto.center.dx));
        expect(chip.center.dy, lessThan(foto.center.dy));
        expect(foto.contains(chip.center), isTrue);
        // Corazón: arriba a la derecha; el chip no lo invade.
        expect(corazon.center.dx, greaterThan(foto.center.dx));
        expect(corazon.center.dy, lessThan(foto.center.dy));
        expect(chip.right, lessThan(corazon.left));
        // Menú: fuera de la foto, junto al nombre y dentro de la tarjeta.
        expect(foto.contains(menu.center), isFalse);
        expect(menu.center.dy, greaterThan(foto.bottom));
        expect(menu.center.dy, closeTo(nombre.center.dy, nombre.height));
        expect(tester.getRect(tarjeta).contains(menu.center), isTrue);
      },
    );
  });

  group('TASK-176 — Old Money, perchero del día y Estilista IA', () {
    Future<WardrobeViewModel> pumpTres(WidgetTester tester) async {
      final vm = WardrobeViewModel(
        garmentService: _TresPrendasService(),
        uid: 'uid-1',
      );
      await pumpWardrobe(tester, viewModel: vm);
      return vm;
    }

    testWidgets('el perchero del día está visible con prendas reales', (
      tester,
    ) async {
      await pumpTres(tester);

      expect(find.byType(PercheroDelDia), findsOneWidget);
      expect(find.text('Perchero del día'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('perchero-card-0')),
        findsOneWidget,
      );
      // TASK-203: ya no son datos mock: muestra las prendas del armario.
      expect(find.text('Blazer de lino'), findsNothing);
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('perchero-nombre-0')),
            )
            .data,
        'Blusa',
      );
    });

    testWidgets('la píldora Estilista IA abre el asistente existente', (
      tester,
    ) async {
      await pumpTres(tester);

      await tester.tap(
        find.byKey(const ValueKey<String>('wardrobe-estilista-ia')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('asistente-cerrar')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey<String>('asistente-cerrar')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('asistente-cerrar')),
        findsNothing,
      );
    });
  });

  group('TASK-178 — chip y hoja con tipografía de la app y Old Money', () {
    Finder chipDe(String id) =>
        find.byKey(ValueKey<String>('garment-availability-$id'));

    Future<void> pumpTres(WidgetTester tester) async {
      await pumpWardrobe(
        tester,
        viewModel: WardrobeViewModel(
          garmentService: _TresPrendasService(),
          uid: 'uid-1',
        ),
      );
    }

    testWidgets(
      'chip disponible: tipografía de la app, fondo dorado suave y check',
      (tester) async {
        await pumpTres(tester);

        final chip = chipDe('g-1');
        final decoracion =
            tester.widget<Container>(chip).decoration! as BoxDecoration;
        expect(decoracion.color, StyleMateColors.oldMoneyGoldSoft);
        expect(decoracion.border, isNotNull);

        final etiqueta = tester.widget<Text>(
          find.descendant(of: chip, matching: find.text('Disponible')),
        );
        expect(etiqueta.style?.fontFamily, StyleMateTheme.kFontFamily);
        expect(etiqueta.style?.color, StyleMateColors.oldMoneyText);
        expect(
          find.descendant(of: chip, matching: find.byIcon(Icons.check)),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'chip no disponible: fondo oscuro, texto crema e icono de lavandería',
      (tester) async {
        await pumpTres(tester);

        final chip = chipDe('g-3');
        final decoracion =
            tester.widget<Container>(chip).decoration! as BoxDecoration;
        expect(decoracion.color, StyleMateColors.oldMoneyText);

        final etiqueta = tester.widget<Text>(
          find.descendant(of: chip, matching: find.text('En lavandería')),
        );
        expect(etiqueta.style?.fontFamily, StyleMateTheme.kFontFamily);
        expect(etiqueta.style?.color, StyleMateColors.oldMoneyCream);
        expect(
          find.descendant(
            of: chip,
            matching: find.byIcon(Icons.local_laundry_service_outlined),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'menú de 3 puntos y hoja: 4 acciones, tipografía de la app y Old Money',
      (tester) async {
        await pumpWardrobe(
          tester,
          viewModel: WardrobeViewModel(
            garmentService: _OneGarmentService(),
            uid: 'uid-1',
          ),
        );

        final menu = find.byKey(const ValueKey<String>('garment-menu-g-1'));
        final iconoMenu = tester.widget<Icon>(
          find.descendant(of: menu, matching: find.byType(Icon)),
        );
        expect(iconoMenu.color, StyleMateColors.oldMoneyText);

        await tester.tap(menu);
        await tester.pumpAndSettle();

        final hoja = find.byType(BottomSheet);
        expect(hoja, findsOneWidget);
        expect(
          tester.widget<BottomSheet>(hoja).backgroundColor,
          StyleMateColors.oldMoneyCream,
        );

        // Mismas 4 acciones, mismo texto y orden.
        for (final texto in <String>[
          'Ver detalle',
          'Editar',
          'Cambiar disponibilidad',
          'Dar de baja',
        ]) {
          final titulo = find.descendant(of: hoja, matching: find.text(texto));
          expect(titulo, findsOneWidget);
          expect(
            tester.widget<Text>(titulo).style?.fontFamily,
            StyleMateTheme.kFontFamily,
          );
        }

        // Iconos dorados; «Dar de baja» conserva el color destructivo.
        for (final icono in <IconData>[
          Icons.visibility_outlined,
          Icons.edit_outlined,
          Icons.sync_outlined,
        ]) {
          expect(
            tester
                .widget<Icon>(
                  find.descendant(of: hoja, matching: find.byIcon(icono)),
                )
                .color,
            StyleMateColors.oldMoneyGold,
          );
        }
        expect(
          tester
              .widget<Icon>(
                find.descendant(
                  of: hoja,
                  matching: find.byIcon(Icons.delete_outline),
                ),
              )
              .color,
          StyleMateColors.destructive,
        );
        expect(
          tester
              .widget<Text>(
                find.descendant(of: hoja, matching: find.text('Dar de baja')),
              )
              .style
              ?.color,
          StyleMateColors.destructive,
        );

        // Separadores con el token Old Money.
        final separadores = tester.widgetList<Divider>(
          find.descendant(of: hoja, matching: find.byType(Divider)),
        );
        expect(separadores, isNotEmpty);
        expect(
          separadores.every(
            (separador) => separador.color == StyleMateColors.oldMoneyLine,
          ),
          isTrue,
        );
      },
    );
  });

  group('TASK-177 — Playfair Display real en los títulos de Mi armario', () {
    testWidgets(
      '«Mi armario» y «Perchero del día» usan la familia incluida en el APK',
      (tester) async {
        await pumpWardrobe(
          tester,
          viewModel: WardrobeViewModel(
            garmentService: _TresPrendasService(),
            uid: 'uid-1',
          ),
        );

        // La familia declarada es la fuente empaquetada, no una del sistema.
        expect(StyleMateTypography.fontDisplay, 'PlayfairDisplay');

        final titulo = tester.widget<Text>(find.text('Mi armario'));
        expect(titulo.style?.fontFamily, StyleMateTypography.fontDisplay);
        // Conserva tamaño y peso del rediseño anterior.
        expect(titulo.style?.fontSize, 34);
        expect(titulo.style?.fontWeight, FontWeight.w600);

        final perchero = tester.widget<Text>(find.text('Perchero del día'));
        expect(perchero.style?.fontFamily, StyleMateTypography.fontDisplay);
        expect(perchero.style?.fontSize, 21);
        expect(perchero.style?.fontWeight, FontWeight.w600);
      },
    );
  });

  group('TASK-199 — píldora Estilista IA como en Inicio', () {
    Finder pildora() =>
        find.byKey(const ValueKey<String>('wardrobe-estilista-ia'));

    Future<void> pumpTres(WidgetTester tester) => pumpWardrobe(
      tester,
      viewModel: WardrobeViewModel(
        garmentService: _TresPrendasService(),
        uid: 'uid-1',
      ),
    );

    testWidgets(
      'comparte color, borde, icono, texto, tipografía y padding con Inicio',
      (tester) async {
        await pumpTres(tester);

        final pill = pildora();
        expect(pill, findsOneWidget);

        final material = tester.widget<Material>(
          find.ancestor(of: pill, matching: find.byType(Material)).first,
        );
        expect(material.color, StyleMateColors.oldMoneyGoldSoft);
        final shape = material.shape! as StadiumBorder;
        expect(
          shape.side.color,
          StyleMateColors.oldMoneyGold.withValues(alpha: 0.7),
        );

        final icono = tester.widget<Icon>(
          find.descendant(of: pill, matching: find.byIcon(Icons.auto_awesome)),
        );
        expect(icono.size, 16);
        expect(icono.color, StyleMateColors.oldMoneyText);

        // El texto ya no lleva emoji y usa la tipografía de la app.
        expect(find.textContaining('✨'), findsNothing);
        final texto = tester.widget<Text>(
          find.descendant(of: pill, matching: find.text('Estilista IA')),
        );
        expect(texto.style?.fontSize, 12.5);
        expect(texto.style?.fontWeight, FontWeight.w600);
        expect(texto.style?.color, StyleMateColors.oldMoneyText);

        final padding = tester.widget<Padding>(
          find.descendant(of: pill, matching: find.byType(Padding)),
        );
        expect(
          padding.padding,
          const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        );

        // Área táctil mínima aunque la píldora visual sea compacta.
        expect(tester.getSize(pill).height, greaterThanOrEqualTo(44));
      },
    );

    testWidgets('no desborda a 320 dp con fuente ampliada', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: WardrobeHeader(
              total: 3,
              disponibles: 2,
              onAbrirEstilista: () {},
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(pildora(), findsOneWidget);
    });
  });

  group('TASK-202 — bolita de color de la tarjeta del armario', () {
    /// La bolita es el único Container circular de la tarjeta.
    Color swatchDe(WidgetTester tester, String id) {
      final contenedor = tester.widget<Container>(
        find.descendant(
          of: find.byKey(ValueKey<String>('garment-card-$id')),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Container &&
                widget.decoration is BoxDecoration &&
                (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
          ),
        ),
      );
      return (contenedor.decoration! as BoxDecoration).color!;
    }

    testWidgets(
      'un color libre usa la misma muestra que el registro y no el morado',
      (tester) async {
        await pumpWardrobe(
          tester,
          viewModel: WardrobeViewModel(
            garmentService: _ColorLibreService(),
            uid: 'uid-1',
          ),
        );

        // El texto aparece en la tarjeta del armario y también en el perchero;
        // aquí se comprueba el de la cuadrícula.
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('garment-card-g-libre')),
            matching: find.text('verde agua y naranja'),
          ),
          findsOneWidget,
        );

        final bolita = swatchDe(tester, 'g-libre');
        expect(bolita, muestraColorPrenda('verde agua y naranja', null));
        expect(bolita, isNot(const Color(0xFF4A148C)));
      },
    );
  });

  group('TASK-203 — perchero real, favoritos y sin filtro duplicado', () {
    testWidgets('«Favoritos» activa y desactiva la dimensión real', (
      tester,
    ) async {
      final vm = WardrobeViewModel(
        garmentService: _FavoritasService(),
        uid: 'uid-1',
      );
      await pumpWardrobe(tester, viewModel: vm);

      final favorita = find.byKey(const ValueKey<String>('garment-card-g-fav'));
      final otra = find.byKey(const ValueKey<String>('garment-card-g-otra'));
      expect(favorita, findsOneWidget);
      expect(otra, findsOneWidget);

      final chip = find.byKey(
        const ValueKey<String>('wardrobe-favoritos-chip'),
      );
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();

      // Filtro real de la ViewModel y cuadrícula solo con favoritas.
      expect(vm.filters.favoritas, isTrue);
      expect(favorita, findsOneWidget);
      expect(otra, findsNothing);
      // Estado visual seleccionado inequívoco.
      final seleccionado = tester.widget<FilterChip>(chip);
      expect(seleccionado.selected, isTrue);
      expect(seleccionado.selectedColor, StyleMateColors.oldMoneyGold);

      await tester.tap(chip);
      await tester.pumpAndSettle();

      expect(vm.filters.favoritas, isNull);
      expect(favorita, findsOneWidget);
      expect(otra, findsOneWidget);
      expect(tester.widget<FilterChip>(chip).selected, isFalse);
    });

    testWidgets('«Usar hoy» abre el asistente con la prenda como ancla', (
      tester,
    ) async {
      await pumpWardrobe(
        tester,
        viewModel: WardrobeViewModel(
          garmentService: _TresPrendasService(),
          uid: 'uid-1',
        ),
      );

      final boton = find.byKey(const ValueKey<String>('perchero-usar-hoy-0'));
      await tester.ensureVisible(boton);
      await tester.pumpAndSettle();
      await tester.tap(boton);
      await tester.pumpAndSettle();

      // La hoja real recibe la prenda elegida como ancla (RF-317).
      final hoja = tester.widget<AssistantChatSheet>(
        find.byType(AssistantChatSheet),
      );
      expect(hoja.ancla?.id, 'g-1');
      expect(
        find.byKey(const ValueKey<String>('asistente-cerrar')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey<String>('asistente-cerrar')));
      await tester.pumpAndSettle();
    });

    testWidgets('320 dp sin desbordes en Mi armario', (tester) async {
      final vm = WardrobeViewModel(
        garmentService: _TresPrendasService(),
        uid: 'uid-1',
      );
      await pumpWardrobe(tester, viewModel: vm);

      tester.view.physicalSize = const Size(320, 800);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}
