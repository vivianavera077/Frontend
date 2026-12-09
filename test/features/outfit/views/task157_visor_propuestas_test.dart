import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/data/generate_outfit_service.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/outfit/views/generate_outfit_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';
import '../support/fakes_outfit_engine.dart';

class _PuertoCinco implements GenerateOutfitPort {
  int llamadas = 0;

  @override
  Future<GenerateOutfitRespuesta> generar({
    String? clima,
    List<String> estilo = const <String>[],
    Set<String> excluirFirmas = const <String>{},
  }) async {
    llamadas++;
    return GenerateOutfitRespuesta(
      propuestas: <GenerateOutfitPropuesta>[
        for (var i = 0; i < 5; i++)
          GenerateOutfitPropuesta(
            id: 'tanda-$llamadas-prop-$i',
            prendas: <GenerateOutfitPrenda>[
              GenerateOutfitPrenda(garmentId: 'top-1', rol: 'superior'),
              GenerateOutfitPrenda(
                garmentId: 'pantalon-${i + 1}',
                rol: 'inferior',
              ),
              GenerateOutfitPrenda(garmentId: 'z-tenis', rol: 'calzado'),
            ],
          ),
      ],
    );
  }
}

Future<OutfitGenerationViewModel> _vm(_PuertoCinco puerto) async {
  final prendas = <Garment>[
    prendaMotor('top-1', categoria: 'blusas-tops'),
    for (var i = 1; i <= 5; i++)
      prendaMotor('pantalon-$i', categoria: 'pantalones'),
    prendaMotor('z-tenis', categoria: 'calzado', subcategoria: 'tenis'),
  ];
  final wardrobe = WardrobeViewModel(
    garmentService: FakeOutfitGarmentService(prendas),
    uid: 'u-1',
  );
  await wardrobe.load();
  final vm = OutfitGenerationViewModel(
    uid: 'u-1',
    wardrobe: wardrobe,
    generateService: puerto,
  );
  vm.setClima('templado');
  addTearDown(vm.dispose);
  return vm;
}

Future<void> _toca(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('el visor avanza 2..5 sin pedir y la sexta pide otra tanda', (
    tester,
  ) async {
    final puerto = _PuertoCinco();
    final vm = await _vm(puerto);
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: GenerateOutfitScreen(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    // Primer «Generar look»: resumen de la selección. Segundo: petición.
    await _toca(tester, find.widgetWithText(FilledButton, 'Generar look').first);
    await _toca(tester, find.widgetWithText(FilledButton, 'Generar look').first);

    expect(puerto.llamadas, 1);
    expect(find.text('Opción 1 de 5'), findsOneWidget);

    for (var opcion = 2; opcion <= 5; opcion++) {
      await _toca(
        tester,
        find.byKey(const ValueKey<String>('no-me-gusta-remota')),
      );
      expect(find.text('Opción $opcion de 5'), findsOneWidget);
      expect(puerto.llamadas, 1, reason: 'sin petición en la opción $opcion');
    }

    await _toca(
      tester,
      find.byKey(const ValueKey<String>('regenerar-remota')),
    );
    expect(puerto.llamadas, 2, reason: 'la quinta rechazada pide otra tanda');
    expect(find.text('Opción 1 de 5'), findsOneWidget);
  });
}
