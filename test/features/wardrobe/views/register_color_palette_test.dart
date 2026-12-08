import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';
import 'package:stylemate/features/wardrobe/views/register_screen.dart';
import 'package:stylemate/features/wardrobe/widgets/garment_color_view.dart';

const PreparedPhoto _foto = PreparedPhoto(
  localPath: '/tmp/f.jpg',
  storagePath: 'u/f.jpg',
  signedUrl: 'https://firma.invalid/f.jpg',
);

class _Service extends GarmentService {
  int insertCalls = 0;
  String? lastColor;
  String? lastColorId;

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
    return Garment.fromMap(<String, dynamic>{
      'id': 'g-1',
      'photo_path': photoPath,
      'categoria': categoria,
      'created_at': '2026-11-21T10:00:00Z',
    });
  }
}

Future<void> _pump(WidgetTester tester, RegisterViewModel vm) async {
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

/// TASK-125: el color vive en la misma pantalla única del registro.
Future<void> _irAlColor(WidgetTester tester) async {
  await tester.ensureVisible(
    find.byKey(const ValueKey<String>('register-color')),
  );
  await tester.pumpAndSettle();
}

RegisterViewModel _vm([_Service? service]) => RegisterViewModel(
  garmentService: service ?? _Service(),
  uid: 'u',
  photo: _foto,
  photoBytes: Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF]),
);

void main() {
  group('TASK-040/115/128 — selector de color', () {
    testWidgets('«Elegir color» abre la rueda sin campo HEX', (tester) async {
      await _pump(tester, _vm());
      await _irAlColor(tester);

      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-pick')),
      );
      await tester.pumpAndSettle();

      // TASK-136: vuelve la rueda circular de tonalidad.
      expect(
        find.byKey(const ValueKey<String>('register-color-wheel')),
        findsOneWidget,
      );
      // El código HEX no se muestra en ninguna parte.
      expect(
        find.byKey(const ValueKey<String>('register-color-hex')),
        findsNothing,
      );
      expect(find.textContaining('#'), findsNothing);
      // En su lugar hay muestra y nombre legible.
      expect(
        find.byKey(const ValueKey<String>('register-color-wheel-preview')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-color-wheel-name')),
        findsOneWidget,
      );

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('register-color-wheel')),
        findsNothing,
      );
    });

    testWidgets('la rueda elige un color y muestra la tarjeta compacta', (
      tester,
    ) async {
      final vm = _vm();
      await _pump(tester, vm);
      await _irAlColor(tester);

      // No hay sugerencia automática: la usuaria elige el color.
      expect(find.text('Sugerencia automática'), findsNothing);
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-pick')),
      );
      await tester.pumpAndSettle();
      // Tono rojo: a la derecha del centro de la rueda.
      final rueda = tester.getRect(
        find.byKey(const ValueKey<String>('register-color-wheel')),
      );
      await tester.tapAt(rueda.center + Offset(rueda.width / 2 - 8, 0));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-wheel-use')),
      );
      await tester.pumpAndSettle();

      expect(vm.form.colorId, 'rojo');
      expect(
        find.byKey(const ValueKey<String>('register-color-seleccionado')),
        findsOneWidget,
      );
      expect(find.text('Cambiar color'), findsOneWidget);

      // «Cambiar color» reabre la rueda con la tonalidad actual.
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-correct')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('register-color-wheel')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('register-color-wheel-name')),
            )
            .data,
        'Rojo',
      );
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('register-color-seleccionado')),
        findsOneWidget,
      );
    });

    testWidgets('un nombre común como «verde lima» se traduce a color', (
      tester,
    ) async {
      final vm = _vm();
      await _pump(tester, vm);
      await _irAlColor(tester);

      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-custom-toggle')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('register-color-custom')),
        'verde lima',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-custom-use')),
      );
      await tester.pumpAndSettle();

      expect(vm.form.color.toLowerCase(), contains('verde lima'));
      expect(find.text('Cambiar color'), findsOneWidget);
    });

    testWidgets('color personalizado conserva el nombre exacto', (
      tester,
    ) async {
      final vm = _vm();
      await _pump(tester, vm);
      await _irAlColor(tester);

      // El campo personalizado se abre con «Agregar color».
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-custom-toggle')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('register-color-custom')),
        'Rosa pastel',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-custom-use')),
      );
      await tester.pumpAndSettle();

      expect(vm.form.color, contains('Rosa pastel'));
      expect(
        find.byKey(const ValueKey<String>('register-color-seleccionado')),
        findsOneWidget,
      );
      expect(find.text('Rosa pastel'), findsWidgets);
      expect(find.text('Cambiar color'), findsOneWidget);
      // «Cambiar color» reabre la rueda de tonalidad con el color actual.
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-correct')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('register-color-wheel')),
        findsOneWidget,
      );
      expect(find.textContaining('#'), findsNothing);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      // «Quitar color» sigue disponible junto a la tarjeta confirmada.
      expect(
        find.byKey(const ValueKey<String>('register-color-remove')),
        findsOneWidget,
      );
    });
    testWidgets('confirmar texto libre «Verde agua» muestra la tarjeta', (
      tester,
    ) async {
      final vm = _vm();
      await _pump(tester, vm);
      await _irAlColor(tester);

      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-custom-toggle')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('register-color-custom')),
        'Verde agua',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-custom-use')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('register-color-seleccionado')),
        findsOneWidget,
      );
      expect(find.text('Cambiar color'), findsOneWidget);
      expect(find.text('Verde agua'), findsWidgets);
      expect(
        find.byKey(const ValueKey<String>('register-color-custom')),
        findsNothing,
      );
    });

    testWidgets('confirmar color de paleta «Rojo» muestra la tarjeta', (
      tester,
    ) async {
      final vm = _vm();
      await _pump(tester, vm);
      await _irAlColor(tester);

      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-custom-toggle')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('register-color-custom')),
        'Rojo',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-custom-use')),
      );
      await tester.pumpAndSettle();

      expect(vm.form.colorId, 'rojo');
      expect(
        find.byKey(const ValueKey<String>('register-color-seleccionado')),
        findsOneWidget,
      );
      expect(find.text('Cambiar color'), findsOneWidget);
      expect(find.text('Rojo'), findsWidgets);
    });

    testWidgets('texto vacío muestra error y no confirma', (tester) async {
      final vm = _vm();
      await _pump(tester, vm);
      await _irAlColor(tester);

      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-custom-toggle')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-custom-use')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('register-color-custom-error')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('register-color-seleccionado')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('register-color-custom')),
        findsOneWidget,
      );
    });

    testWidgets('el color confirmado persiste al guardar la prenda', (
      tester,
    ) async {
      final service = _Service();
      final vm = _vm(service);
      await _pump(tester, vm);
      await _irAlColor(tester);

      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-custom-toggle')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('register-color-custom')),
        'Verde agua',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-custom-use')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('register-color-seleccionado')),
        findsOneWidget,
      );

      final categoria = find.text('Blusas y tops');
      await tester.ensureVisible(categoria);
      await tester.pumpAndSettle();
      await tester.tap(categoria);
      await tester.pumpAndSettle();

      final guardar = find.byKey(const ValueKey<String>('register-guardar'));
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();

      expect(service.insertCalls, 1);
      expect(service.lastColor, 'Verde agua');
      expect(service.lastColorId, 'verde-agua');
    });

    testWidgets('con teclado abierto, la tarjeta confirmada queda visible', (
      tester,
    ) async {
      final vm = _vm();
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      // Simula el teclado del celular: el área útil se reduce a 480 dp.
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.view.resetViewInsets();
        vm.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: RegisterScreen(viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      final agregar = find.byKey(
        const ValueKey<String>('register-color-custom-toggle'),
      );
      await tester.ensureVisible(agregar);
      await tester.pumpAndSettle();
      await tester.tap(agregar);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('register-color-custom')),
        'Verde agua',
      );
      final usar = find.byKey(
        const ValueKey<String>('register-color-custom-use'),
      );
      await tester.ensureVisible(usar);
      // Con el campo enfocado el cursor parpadea sin parar: no se usa
      // pumpAndSettle hasta que el editor se cierre.
      await tester.pump();
      await tester.tap(usar);
      await tester.pumpAndSettle();

      final tarjeta = tester.getRect(
        find.byKey(const ValueKey<String>('register-color-seleccionado')),
      );
      const visible = Rect.fromLTWH(0, 0, 400, 800 - 320);
      expect(
        tarjeta.top >= visible.top && tarjeta.bottom <= visible.bottom,
        isTrue,
        reason:
            'La tarjeta confirmada queda fuera del área visible con el '
            'teclado abierto: $tarjeta vs $visible',
      );
    });

    Future<void> abrirEditor(WidgetTester tester) async {
      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-custom-toggle')),
      );
      await tester.pumpAndSettle();
    }

    Finder campoColor() =>
        find.byKey(const ValueKey<String>('register-color-custom'));

    Finder botonUsar() =>
        find.byKey(const ValueKey<String>('register-color-custom-use'));

    Finder tarjetaColor() =>
        find.byKey(const ValueKey<String>('register-color-seleccionado'));

    testWidgets('«Listo» del teclado confirma el color', (tester) async {
      final vm = _vm();
      await _pump(tester, vm);
      await _irAlColor(tester);
      await abrirEditor(tester);
      await tester.enterText(campoColor(), 'Verde agua');

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(vm.form.color, 'Verde agua');
      expect(tarjetaColor(), findsOneWidget);
      expect(campoColor(), findsNothing);
    });

    testWidgets('doble disparo (✓ y luego Listo) no borra el color', (
      tester,
    ) async {
      final vm = _vm();
      await _pump(tester, vm);
      await _irAlColor(tester);
      await abrirEditor(tester);
      await tester.enterText(campoColor(), 'Verde agua');

      await tester.tap(botonUsar());
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(vm.form.color, 'Verde agua');
      expect(tarjetaColor(), findsOneWidget);
      expect(campoColor(), findsNothing);
    });

    testWidgets('doble toque rápido en ✓ no borra el color', (tester) async {
      final vm = _vm();
      await _pump(tester, vm);
      await _irAlColor(tester);
      await abrirEditor(tester);
      await tester.enterText(campoColor(), 'Verde agua');

      await tester.tap(botonUsar());
      await tester.tap(botonUsar(), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(vm.form.color, 'Verde agua');
      expect(tarjetaColor(), findsOneWidget);
      expect(campoColor(), findsNothing);
    });

    testWidgets('en modo edición el color escrito también se confirma', (
      tester,
    ) async {
      final vm = RegisterViewModel.forEdit(
        garmentService: _Service(),
        uid: 'u',
        garment: Garment.fromMap(<String, dynamic>{
          'id': 'g-1',
          'photo_path': 'u/g.jpg',
          'categoria': 'calzado',
          'color': 'Azul',
          'color_dominante': 'azul',
          'created_at': '2026-11-21T10:00:00Z',
        }),
      );
      await _pump(tester, vm);
      await _irAlColor(tester);

      await tester.tap(
        find.byKey(const ValueKey<String>('register-color-write')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(campoColor(), 'Verde agua');
      await tester.tap(botonUsar());
      await tester.pumpAndSettle();

      expect(vm.form.color, 'Verde agua');
      expect(vm.form.colorId, 'verde-agua');
      expect(tarjetaColor(), findsOneWidget);
      expect(campoColor(), findsNothing);
    });

    for (final nombre in <String>[
      'Negro',
      'Dorado',
      'Plateado',
      'Verde agua',
      '12345',
    ]) {
      testWidgets('confirmar «$nombre» no rebota ni pide categoría', (
        tester,
      ) async {
        final vm = _vm();
        await _pump(tester, vm);
        await _irAlColor(tester);

        await tester.tap(
          find.byKey(const ValueKey<String>('register-color-custom-toggle')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey<String>('register-color-custom')),
          nombre,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('register-color-custom-use')),
        );
        await tester.pumpAndSettle();

        // Confirmado: tarjeta con bolita + nombre + «Cambiar color».
        expect(
          find.byKey(const ValueKey<String>('register-color-seleccionado')),
          findsOneWidget,
          reason: nombre,
        );
        expect(find.text('Cambiar color'), findsOneWidget, reason: nombre);
        // Sin rebote al editor ni a las acciones iniciales.
        expect(
          find.byKey(const ValueKey<String>('register-color-custom')),
          findsNothing,
          reason: nombre,
        );
        expect(find.text('Elegir color'), findsNothing, reason: nombre);
        expect(find.text('Agregar color'), findsNothing, reason: nombre);
        // Confirmar color no dispara la validación de categoría.
        expect(
          find.byKey(const ValueKey<String>('register-categoria-error')),
          findsNothing,
          reason: nombre,
        );
        // Sin código HEX visible.
        expect(find.textContaining('#'), findsNothing, reason: nombre);
      });
    }

    testWidgets(
      'confirmar color tras intentar guardar sin categoría no rebota',
      (tester) async {
        final vm = _vm();
        await _pump(tester, vm);

        final guardar = find.byKey(const ValueKey<String>('register-guardar'));
        await tester.ensureVisible(guardar);
        await tester.pumpAndSettle();
        await tester.tap(guardar);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('register-categoria-error')),
          findsOneWidget,
        );

        await _irAlColor(tester);
        await tester.tap(
          find.byKey(const ValueKey<String>('register-color-custom-toggle')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey<String>('register-color-custom')),
          'Negro',
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('register-color-custom-use')),
        );
        await tester.pumpAndSettle();

        // El color se confirma y el formulario no se reemplaza por un error.
        expect(
          find.byKey(const ValueKey<String>('register-color-seleccionado')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('register-error')),
          findsNothing,
        );
      },
    );

    testWidgets('la paleta ofrece Negro, Dorado y Plateado', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showGarmentColorPalette(context),
                child: const Text('Abrir paleta'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir paleta'));
      await tester.pumpAndSettle();

      for (final id in <String>['negro', 'dorado', 'plateado']) {
        expect(
          find.byKey(ValueKey<String>('register-color-palette-$id')),
          findsOneWidget,
          reason: id,
        );
      }
    });
  });
}
