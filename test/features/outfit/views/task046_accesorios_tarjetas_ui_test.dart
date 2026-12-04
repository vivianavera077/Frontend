import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

OutfitContext _contexto() {
  final accesorios = <Garment>[
    prendaMotor('ac-1', categoria: 'accesorios', subcategoria: 'reloj'),
    prendaMotor('ac-2', categoria: 'accesorios', subcategoria: 'cadena'),
    prendaMotor('ac-3', categoria: 'accesorios', subcategoria: 'aretes'),
    prendaMotor('ac-4', categoria: 'accesorios', subcategoria: 'pulsera'),
  ];
  return OutfitContext(
    uid: 'u-1',
    fecha: DateTime(2026, 11, 27),
    ocasion: 'universidad',
    clima: 'frio',
    prendasElegibles: <Garment>[
      prendaMotor(
        'top',
        categoria: 'blusas-tops',
        clima: 'frio',
        color: 'blanco',
      ),
      prendaMotor(
        'pantalon',
        categoria: 'pantalones',
        clima: 'frio',
        color: 'azul',
      ),
      prendaMotor(
        'zapatos',
        categoria: 'calzado',
        subcategoria: 'botas',
        clima: 'frio',
        color: 'cafe',
      ),
      ...accesorios,
    ],
    accesoriosElegibles: accesorios,
    incluirAccesorios: true,
    maxAccesorios: 3,
  );
}

void main() {
  testWidgets('TASK-046/P19: tarjetas compactas, quitar individual y resumen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final vm = OutfitResultsViewModel(contexto: _contexto());
    addTearDown(vm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: OutfitResultsScreen(
          argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
          viewModel: vm,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final propuesta = vm.propuestaActual!;
    expect(propuesta.itemsDeRol(RolPrenda.accesorio).length, 3);
    expect(find.text('Cambiar este accesorio'), findsNWidgets(3));
    expect(find.text('Quitar'), findsNWidgets(3));

    // TASK-047: el botón de la tarjeta ya no es un `TextButton.icon` suelto;
    // usa el mismo componente, tipografía, color, icono y padding del botón
    // canónico «Cambiar esta prenda» de `_filaPrenda`.
    final cambiar = find.byKey(const ValueKey('cambiar-prenda-accesorio'));
    expect(cambiar, findsOneWidget);
    final botonCambiar = tester.widget<TextButton>(cambiar);
    expect(botonCambiar.style?.alignment, Alignment.centerLeft);
    expect(botonCambiar.style?.tapTargetSize, MaterialTapTargetSize.padded);
    expect(
      botonCambiar.style?.padding?.resolve(<WidgetState>{}),
      const EdgeInsets.symmetric(horizontal: 6),
    );
    expect(
      botonCambiar.style?.foregroundColor?.resolve(<WidgetState>{}),
      StyleMateTheme.primary,
    );
    final textoCambiar = tester.widget<Text>(
      find.descendant(
        of: cambiar,
        matching: find.text('Cambiar este accesorio'),
      ),
    );
    expect(textoCambiar.style?.fontSize, 12);
    expect(textoCambiar.style?.fontWeight, FontWeight.w500);
    expect(textoCambiar.style?.color, StyleMateTheme.contrast);
    expect(textoCambiar.overflow, isNull);
    final iconoCambiar = tester.widget<Icon>(
      find.descendant(of: cambiar, matching: find.byIcon(Icons.swap_horiz)),
    );
    expect(iconoCambiar.size, 16);
    expect(iconoCambiar.color, StyleMateTheme.primary);

    // «Quitar» conserva su acción y su clave, con la misma altura y
    // tipografía, sin el ancho fijo de 72 que recortaba el texto.
    final quitar = find.byKey(const ValueKey('quitar-accesorio-0'));
    expect(quitar, findsOneWidget);
    expect(tester.getSize(quitar).height, 48);
    final contenedorQuitar = tester.widgetList<SizedBox>(
      find.ancestor(of: quitar, matching: find.byType(SizedBox)),
    );
    expect(
      contenedorQuitar.any((w) => w.height == 48 && w.width == null),
      isTrue,
      reason: 'ya no existe el SizedBox(width: 72) que recortaba «Quitar»',
    );
    final textoQuitar = tester.widget<Text>(
      find.descendant(of: quitar, matching: find.text('Quitar')),
    );
    expect(textoQuitar.style?.fontSize, 12);
    expect(textoQuitar.style?.fontWeight, FontWeight.w500);
    expect(textoQuitar.style?.color, StyleMateTheme.contrast);
    // El motor respeta el tope de tres: no hay resumen mientras no haya
    // más de tres tarjetas en la propuesta.
    expect(find.textContaining('accesorios más'), findsNothing);
    // La cabecera es la única fuente de contexto.
    expect(find.textContaining('Clima:'), findsOneWidget);
    expect(find.textContaining('Ocasión:'), findsOneWidget);
    expect(find.textContaining('Chaqueta:'), findsNothing);

    await tester.tap(find.byKey(const ValueKey<String>('quitar-accesorio-0')));
    await tester.pumpAndSettle();

    expect(vm.propuestaActual!.itemsDeRol(RolPrenda.accesorio).length, 2);
    expect(find.text('Cambiar este accesorio'), findsNWidgets(2));
    expect(find.textContaining('accesorios más'), findsNothing);
  });
}
