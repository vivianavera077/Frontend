import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/views/crop_screen.dart';
import 'package:stylemate/features/wardrobe/views/garment_detail_screen.dart';

/// TASK-032: M2 comparte la flecha de 48×48 a 8 dp de la SafeArea y con
/// etiqueta accesible, sin alterar la navegación de detalle ni la de recorte.
void main() {
  Garment prenda() => Garment(
    id: 'top-1',
    photoPath: 'u-1/top-1.jpg',
    categoria: 'blusas-tops',
    createdAt: DateTime(2026),
  );

  Future<void> preparar(WidgetTester tester, Widget pantalla) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(theme: StyleMateTheme.light(), home: pantalla),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('detalle de prenda: «Volver al armario» alineado', (
    tester,
  ) async {
    await preparar(tester, GarmentDetailScreen(garment: prenda()));

    final flecha = find.byKey(const ValueKey('volver-detalle-prenda'));
    expect(flecha, findsOneWidget);
    expect(tester.getTopLeft(flecha).dx, 8);
    // El AppBar estira verticalmente el leading a 56 dp; la caja táctil es
    // 48 dp de ancho y ≥48 dp de alto, con el icono centrado.
    expect(tester.getSize(flecha).width, 48);
    expect(tester.getSize(flecha).height, greaterThanOrEqualTo(48));
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.bySemanticsLabel('Volver al armario'),
      ),
      findsOneWidget,
    );
    expect(tester.widget<IconButton>(flecha).tooltip, 'Volver al armario');
  });

  testWidgets('recorte: «Volver al detalle de la prenda» alineado', (
    tester,
  ) async {
    await preparar(
      tester,
      CropScreen(
        bytes: Uint8List.fromList(<int>[1, 2, 3]),
        extension: 'jpg',
        onConfirm: (_) {},
      ),
    );

    final flecha = find.byKey(const ValueKey('crop-cancel-appbar'));
    expect(flecha, findsOneWidget);
    expect(tester.getTopLeft(flecha).dx, 8);
    expect(tester.getSize(flecha).width, 48);
    expect(tester.getSize(flecha).height, greaterThanOrEqualTo(48));
    expect(
      find.bySemanticsLabel('Volver al detalle de la prenda'),
      findsOneWidget,
    );
    expect(
      tester.widget<IconButton>(flecha).tooltip,
      'Volver al detalle de la prenda',
    );
  });
}
