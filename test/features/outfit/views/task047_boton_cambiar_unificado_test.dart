import 'package:flutter/rendering.dart' show RenderParagraph;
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

/// TASK-047/P19: inventario mínimo con una prenda principal, un accesorio y
/// una cartera reales. No se inventa ninguna pieza ni se toca el agente.
OutfitContext _contextoConComplementos() {
  final accesorios = <Garment>[
    prendaMotor('ac-1', categoria: 'accesorios', subcategoria: 'reloj'),
  ];
  final carteras = <Garment>[
    prendaMotor('car-1', categoria: 'carteras', subcategoria: 'tote'),
  ];
  return OutfitContext(
    uid: 'u-1',
    fecha: DateTime(2026, 11, 28),
    ocasion: 'universidad',
    clima: 'templado',
    prendasElegibles: <Garment>[
      prendaMotor(
        'top',
        categoria: 'blusas-tops',
        clima: 'templado',
        color: 'blanco',
      ),
      prendaMotor(
        'pantalon',
        categoria: 'pantalones',
        clima: 'templado',
        color: 'azul',
      ),
      prendaMotor(
        'zapatos',
        categoria: 'calzado',
        subcategoria: 'tenis',
        clima: 'templado',
        color: 'cafe',
      ),
      ...accesorios,
      ...carteras,
    ],
    accesoriosElegibles: accesorios,
    carterasElegibles: carteras,
    incluirAccesorios: true,
    incluirCartera: true,
    maxAccesorios: 1,
  );
}

Widget _app(OutfitResultsViewModel vm) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: OutfitResultsScreen(
    argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
    viewModel: vm,
  ),
);

Future<OutfitResultsViewModel> _pantallaEstrecha(WidgetTester tester) async {
  tester.view.physicalSize = const Size(320, 720);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  final vm = OutfitResultsViewModel(contexto: _contextoConComplementos());
  addTearDown(vm.dispose);
  await tester.pumpWidget(_app(vm));
  await tester.pumpAndSettle();
  return vm;
}

ButtonStyle _estiloDe(WidgetTester tester, Finder boton) =>
    tester.widget<TextButton>(boton).style!;

Text _textoDe(WidgetTester tester, Finder boton, String etiqueta) => tester
    .widget<Text>(find.descendant(of: boton, matching: find.text(etiqueta)));

Icon _iconoDe(WidgetTester tester, Finder boton) => tester.widget<Icon>(
  find.descendant(of: boton, matching: find.byType(Icon)),
);

/// QA: comprueba de verdad que el texto cabe en el ancho disponible. Con
/// `softWrap:false` un `Text` puede informar un ancho mayor que su constraints
/// y recortarse en silencio; con `softWrap:true` debe ajustarse a él.
void _sinCorte(WidgetTester tester, Finder boton, String etiqueta) {
  final texto = _textoDe(tester, boton, etiqueta);
  expect(texto.softWrap, isTrue, reason: 'la etiqueta debe poder envolverse');
  expect(texto.maxLines, 2);
  expect(texto.overflow, isNull);
  final parrafo = tester.renderObject<RenderParagraph>(
    find.descendant(of: boton, matching: find.text(etiqueta)),
  );
  expect(parrafo.constraints.maxWidth, isNot(double.infinity));
  expect(
    parrafo.size.width,
    lessThanOrEqualTo(parrafo.constraints.maxWidth + 0.5),
    reason: 'el ancho del texto no debe superar el disponible en la tarjeta',
  );
}

void _etiquetaSemantica(WidgetTester tester, Finder boton, String esperado) {
  final semantica = tester.widget<Semantics>(
    find.ancestor(of: boton, matching: find.byType(Semantics)).first,
  );
  expect(semantica.properties.button, isTrue);
  expect(semantica.properties.label, esperado);
}

void _mismoBoton(WidgetTester tester, Finder a, Finder b, String etiqueta) {
  final botonA = tester.widget<TextButton>(a);
  final botonB = tester.widget<TextButton>(b);
  expect(botonB.style?.alignment, botonA.style?.alignment);
  expect(botonB.style?.alignment, Alignment.centerLeft);
  expect(botonB.style?.tapTargetSize, botonA.style?.tapTargetSize);
  expect(botonB.style?.tapTargetSize, MaterialTapTargetSize.padded);
  expect(
    _estiloDe(tester, b).padding?.resolve(<WidgetState>{}),
    _estiloDe(tester, a).padding?.resolve(<WidgetState>{}),
  );
  expect(
    _estiloDe(tester, b).padding?.resolve(<WidgetState>{}),
    const EdgeInsets.symmetric(horizontal: 6),
  );
  expect(
    _estiloDe(tester, b).foregroundColor?.resolve(<WidgetState>{}),
    _estiloDe(tester, a).foregroundColor?.resolve(<WidgetState>{}),
  );
  expect(
    _estiloDe(tester, b).foregroundColor?.resolve(<WidgetState>{}),
    StyleMateTheme.primary,
  );
  expect(_estiloDe(tester, b).minimumSize?.resolve(<WidgetState>{}), Size.zero);

  final iconoA = _iconoDe(tester, a);
  final iconoB = _iconoDe(tester, b);
  expect(iconoB.icon, iconoA.icon);
  expect(iconoB.icon, Icons.swap_horiz);
  expect(iconoB.size, iconoA.size);
  expect(iconoB.size, 16);
  expect(iconoB.color, StyleMateTheme.primary);

  final textoA = _textoDe(tester, a, 'Cambiar esta prenda');
  final textoB = _textoDe(tester, b, etiqueta);
  expect(textoB.style?.fontSize, textoA.style?.fontSize);
  expect(textoB.style?.fontSize, 12);
  expect(textoB.style?.fontWeight, textoA.style?.fontWeight);
  expect(textoB.style?.fontWeight, FontWeight.w500);
  expect(textoB.style?.color, textoA.style?.color);
  expect(textoB.style?.color, StyleMateTheme.contrast);
  expect(textoB.style?.height, textoA.style?.height);
  expect(textoB.overflow, isNull);
}

void main() {
  group('TASK-047 — unificación visual de «Cambiar» en P19', () {
    testWidgets('los tres botones comparten estilo, icono y etiqueta real', (
      tester,
    ) async {
      final vm = await _pantallaEstrecha(tester);

      expect(vm.propuestaActual!.itemsDeRol(RolPrenda.accesorio), isNotEmpty);
      expect(vm.propuestaActual!.itemsDeRol(RolPrenda.cartera), isNotEmpty);
      final prenda = find.byKey(const ValueKey('cambiar-prenda-superior'));
      final accesorio = find.byKey(const ValueKey('cambiar-prenda-accesorio'));
      final cartera = find.byKey(const ValueKey('cambiar-prenda-cartera'));
      expect(prenda, findsOneWidget);
      expect(accesorio, findsOneWidget);
      expect(cartera, findsOneWidget);

      _mismoBoton(tester, prenda, accesorio, 'Cambiar este accesorio');
      _mismoBoton(tester, prenda, cartera, 'Cambiar esta cartera');

      // QA: a 320 dp y escala 1.0 el texto de accesorio/cartera no se corta.
      _sinCorte(tester, accesorio, 'Cambiar este accesorio');
      _sinCorte(tester, cartera, 'Cambiar esta cartera');

      // La semántica anuncia el texto visible de cada rol, no uno genérico.
      _etiquetaSemantica(tester, prenda, 'Cambiar esta prenda');
      _etiquetaSemantica(tester, accesorio, 'Cambiar este accesorio');
      _etiquetaSemantica(tester, cartera, 'Cambiar esta cartera');

      // «Quitar» sigue siendo legible y ya no usa el ancho fijo de 72.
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
      expect(textoQuitar.overflow, isNull);
      expect(
        find.descendant(of: quitar, matching: find.byType(Icon)),
        findsNothing,
      );

      final antes = vm.propuestaActual!.itemsDeRol(RolPrenda.accesorio).length;
      await tester.ensureVisible(quitar);
      await tester.tap(quitar);
      await tester.pumpAndSettle();
      expect(
        vm.propuestaActual!.itemsDeRol(RolPrenda.accesorio).length,
        antes - 1,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('con escalado extremo se envuelven sin ellipsis', (
      tester,
    ) async {
      await _pantallaEstrecha(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(() {
        tester.platformDispatcher.textScaleFactorTestValue = 1.0;
      });
      await tester.pump();
      await tester.pumpAndSettle();

      for (final entrada in <MapEntry<String, String>>[
        const MapEntry<String, String>(
          'cambiar-prenda-accesorio',
          'Cambiar este accesorio',
        ),
        const MapEntry<String, String>(
          'cambiar-prenda-cartera',
          'Cambiar esta cartera',
        ),
      ]) {
        final boton = find.byKey(ValueKey(entrada.key));
        expect(boton, findsOneWidget);
        _sinCorte(tester, boton, entrada.value);
        // QA: el alto mínimo de 48 debe crecer con las dos líneas.
        final parrafo = tester.renderObject<RenderParagraph>(
          find.descendant(of: boton, matching: find.text(entrada.value)),
        );
        expect(tester.getSize(boton).height, greaterThanOrEqualTo(48));
        expect(
          tester.getSize(boton).height,
          greaterThanOrEqualTo(parrafo.size.height),
          reason: 'el botón no debe desbordar verticalmente con dos líneas',
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('escala 1.15: accesorio y cartera envuelven sin corte', (
      tester,
    ) async {
      await _pantallaEstrecha(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 1.15;
      addTearDown(() {
        tester.platformDispatcher.textScaleFactorTestValue = 1.0;
      });
      await tester.pump();
      await tester.pumpAndSettle();

      _sinCorte(
        tester,
        find.byKey(const ValueKey('cambiar-prenda-accesorio')),
        'Cambiar este accesorio',
      );
      _sinCorte(
        tester,
        find.byKey(const ValueKey('cambiar-prenda-cartera')),
        'Cambiar esta cartera',
      );
      expect(tester.takeException(), isNull);
    });
  });
}
