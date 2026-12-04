import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/views/crop_screen.dart';

import '../support/fakes_outfit_engine.dart';

Uint8List _foto() {
  final image = img.Image(width: 40, height: 20);
  img.fill(image, color: img.ColorRgb8(120, 80, 180));
  return Uint8List.fromList(img.encodePng(image));
}

OutfitContext _contextoConDosAccesorios() {
  final accesorios = <Garment>[
    prendaMotor(
      'reloj',
      categoria: 'accesorios',
      subcategoria: 'reloj',
    ).copyWith(nombreEtiqueta: 'Reloj'),
    prendaMotor(
      'cadena',
      categoria: 'accesorios',
      subcategoria: 'cadena',
    ).copyWith(nombreEtiqueta: 'Cadena'),
  ];
  return OutfitContext(
    uid: 'u-1',
    fecha: DateTime(2026, 11, 27),
    ocasion: 'universidad',
    clima: 'templado',
    prendasElegibles: <Garment>[
      prendaMotor('top', categoria: 'blusas-tops'),
      prendaMotor('pantalon', categoria: 'pantalones'),
      prendaMotor('zapatos', categoria: 'calzado', subcategoria: 'tenis'),
      ...accesorios,
    ],
    anclaId: 'top',
    incluirAccesorios: true,
    accesoriosElegibles: accesorios,
    maxAccesorios: 2,
  );
}

void main() {
  group('TASK-042 ajuste: etiquetas del editor de fotos', () {
    testWidgets('una sola etiqueta «Restablecer» y «Reiniciar encuadre»', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: CropScreen(
            bytes: _foto(),
            extension: 'png',
            onConfirm: (_) {},
            useIsolate: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Usar foto'), findsOneWidget);
      expect(find.text('Confirmar'), findsNothing);
      expect(find.text('Restablecer'), findsOneWidget);
      expect(find.text('Reiniciar encuadre'), findsOneWidget);
      expect(find.byKey(const ValueKey('crop-confirm')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('crop-restore-original')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('crop-reset')), findsOneWidget);
    });
  });

  group('TASK-042 ajuste: foco por instancia en P19', () {
    testWidgets('cambiar un accesorio devuelve el foco a esa instancia', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final contexto = _contextoConDosAccesorios();
      final vm = OutfitResultsViewModel(contexto: contexto);
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: OutfitResultsScreen(
            argumentos: OutfitResultadosArgumentos(contexto: contexto),
            viewModel: vm,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final primero = find.byKey(const ValueKey('cambiar-prenda-accesorio'));
      final segundo = find.byKey(const ValueKey('cambiar-prenda-accesorio-1'));
      final calzado = find.byKey(const ValueKey('cambiar-prenda-calzado'));
      expect(primero, findsOneWidget);
      expect(segundo, findsOneWidget);
      expect(calzado, findsOneWidget);

      final nodoPrimero = tester.widget<TextButton>(primero).focusNode!;
      final nodoSegundo = tester.widget<TextButton>(segundo).focusNode!;
      final nodoCalzado = tester.widget<TextButton>(calzado).focusNode!;
      expect(nodoSegundo, isNot(same(nodoPrimero)));
      expect(nodoSegundo, isNot(same(nodoCalzado)));

      await tester.ensureVisible(segundo);
      await tester.tap(segundo);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('selector-cancelar')));
      await tester.pumpAndSettle();

      expect(tester.binding.focusManager.primaryFocus, same(nodoSegundo));
    });
  });
}
