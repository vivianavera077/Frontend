import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/views/crop_screen.dart';

Uint8List _photo() {
  final image = img.Image(width: 80, height: 40);
  img.fill(image, color: img.ColorRgb8(120, 80, 180));
  return Uint8List.fromList(img.encodePng(image));
}

Future<void> _pump(
  WidgetTester tester, {
  required ValueChanged<Uint8List> onConfirm,
  required VoidCallback onCancel,
  ValueChanged<Uint8List>? onRestoreOriginal,
  Uint8List? bytes,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: CropScreen(
        bytes: bytes ?? _photo(),
        extension: 'png',
        onConfirm: onConfirm,
        onCancel: onCancel,
        onRestoreOriginal: onRestoreOriginal,
        useIsolate: false,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'muestra encuadre inicial, esquinas y cuatro acciones accesibles',
    (tester) async {
      await _pump(tester, onConfirm: (_) {}, onCancel: () {});

      expect(
        find.byKey(const ValueKey<String>('crop-confirm')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('crop-restore-original')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('crop-reset')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('crop-cancel')), findsOneWidget);
      for (final name in <String>['nw', 'ne', 'sw', 'se']) {
        expect(
          find.byKey(ValueKey<String>('crop-handle-$name')),
          findsOneWidget,
        );
      }
      // TASK-046: rótulos accesibles en español, nunca nw/ne/sw/se.
      for (final etiqueta in <String>[
        'Ajustar esquina superior izquierda',
        'Ajustar esquina superior derecha',
        'Ajustar esquina inferior izquierda',
        'Ajustar esquina inferior derecha',
      ]) {
        expect(find.bySemanticsLabel(etiqueta), findsOneWidget);
      }
      expect(find.bySemanticsLabel('Ajustar esquina nw'), findsNothing);
      expect(find.text('Encuadre: 100% × 100%'), findsOneWidget);
    },
  );

  testWidgets('Restablecer recupera el rect inicial tras arrastrar', (
    tester,
  ) async {
    await _pump(tester, onConfirm: (_) {}, onCancel: () {});

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('crop-handle-nw')),
    );
    await tester.dragFrom(
      tester.getCenter(find.byKey(const ValueKey<String>('crop-handle-nw'))),
      const Offset(40, 20),
    );
    await tester.pumpAndSettle();
    expect(find.text('Encuadre: 100% × 100%'), findsNothing);

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('crop-reset')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('crop-reset')));
    await tester.pumpAndSettle();
    expect(find.text('Encuadre: 100% × 100%'), findsOneWidget);
  });

  testWidgets('Cancelar no confirma ni devuelve bytes', (tester) async {
    var cancels = 0;
    Uint8List? confirmed;
    await _pump(
      tester,
      onConfirm: (bytes) => confirmed = bytes,
      onCancel: () => cancels++,
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('crop-cancel')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('crop-cancel')));
    await tester.pumpAndSettle();
    expect(cancels, 1);
    expect(confirmed, isNull);
  });

  testWidgets('Confirmar devuelve los bytes recortados', (tester) async {
    Uint8List? confirmed;
    await _pump(
      tester,
      onConfirm: (bytes) => confirmed = bytes,
      onCancel: () {},
    );

    await tester.tap(find.byKey(const ValueKey<String>('crop-confirm')));
    // El indicador de carga es animado: se bombea un frame, no `pumpAndSettle`.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(confirmed, isNotNull);
    expect(confirmed!.isNotEmpty, isTrue);
  });

  testWidgets('Recuperar original devuelve los bytes intactos y no cancela', (
    tester,
  ) async {
    final original = _photo();
    Uint8List? restored;
    var cancels = 0;
    await _pump(
      tester,
      bytes: original,
      onConfirm: (_) => fail('Recuperar original no debe confirmar el recorte'),
      onCancel: () => cancels++,
      onRestoreOriginal: (bytes) => restored = bytes,
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('crop-handle-nw')),
    );
    await tester.dragFrom(
      tester.getCenter(find.byKey(const ValueKey<String>('crop-handle-nw'))),
      const Offset(40, 20),
    );
    await tester.pumpAndSettle();
    expect(find.text('Encuadre: 100% × 100%'), findsNothing);

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('crop-restore-original')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('crop-restore-original')),
    );
    await tester.pumpAndSettle();

    expect(cancels, 0);
    expect(restored, isNotNull);
    expect(restored, equals(original));
  });

  testWidgets('Confirmar con Isolate devuelve bytes en la ruta de producción', (
    tester,
  ) async {
    Uint8List? confirmed;
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: CropScreen(
          bytes: _photo(),
          extension: 'png',
          onConfirm: (bytes) => confirmed = bytes,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('crop-confirm')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('crop-confirm')));

    // El Isolate se resuelve con eventos reales: `runAsync` drena el bucle.
    await tester.runAsync(() async {
      for (var i = 0; i < 100 && confirmed == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pump();

    expect(confirmed, isNotNull);
    expect(confirmed!.isNotEmpty, isTrue);
  });
}
