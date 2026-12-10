import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/assistant/widgets/assistant_flat_lay.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';

AssistantFlatLayPieza _pieza(RolPrenda rol, {int posicion = 0}) =>
    AssistantFlatLayPieza(rol: rol, etiqueta: rol.etiqueta, posicion: posicion);

Future<void> _montar(
  WidgetTester tester,
  List<AssistantFlatLayPieza> piezas,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SingleChildScrollView(
            child: SizedBox(
              width: 360,
              child: AssistantFlatLay(piezas: piezas),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _clave(String clave) => find.byKey(ValueKey<String>(clave));

/// Rectángulos de las celdas en orden de lectura (arriba→abajo, izquierda→derecha).
List<Rect> _enOrdenDeLectura(WidgetTester tester, List<String> claves) {
  final rects = <String, Rect>{
    for (final clave in claves) clave: tester.getRect(_clave(clave)),
  };
  final ordenadas = rects.keys.toList()
    ..sort((a, b) {
      final porArriba = rects[a]!.top.round().compareTo(rects[b]!.top.round());
      return porArriba != 0
          ? porArriba
          : rects[a]!.left.round().compareTo(rects[b]!.left.round());
    });
  return <Rect>[for (final clave in ordenadas) rects[clave]!];
}

void main() {
  testWidgets('cuadrícula de dos columnas en orden de revista', (tester) async {
    await _montar(tester, <AssistantFlatLayPieza>[
      _pieza(RolPrenda.accesorio, posicion: 1),
      _pieza(RolPrenda.calzado),
      _pieza(RolPrenda.superior),
      _pieza(RolPrenda.inferior),
      _pieza(RolPrenda.accesorio),
      _pieza(RolPrenda.cartera),
      _pieza(RolPrenda.chaqueta),
    ]);

    expect(find.byType(GridView), findsOneWidget);
    final rects = _enOrdenDeLectura(tester, <String>[
      'asistente-flatlay-superior-0',
      'asistente-flatlay-chaqueta-0',
      'asistente-flatlay-cartera-0',
      'asistente-flatlay-inferior-0',
      'asistente-flatlay-accesorio-0',
      'asistente-flatlay-calzado-0',
      'asistente-flatlay-accesorio-1',
    ]);
    expect(rects, hasLength(7));
    // Dos columnas exactas: solo dos posiciones horizontales distintas.
    expect(rects.map((rect) => rect.left.round()).toSet(), hasLength(2));
    // La primera fila contiene la blusa y la chaqueta.
    expect(rects[0].top, rects[1].top);
    expect(rects[0].left, lessThan(rects[1].left));
  });

  testWidgets('imágenes centradas con BoxFit.contain y sin fondo de tarjeta', (
    tester,
  ) async {
    await _montar(tester, <AssistantFlatLayPieza>[
      _pieza(RolPrenda.superior),
      _pieza(RolPrenda.calzado),
    ]);

    final fotos = tester.widgetList<StyleMatePhoto>(
      find.descendant(
        of: find.byType(AssistantFlatLay),
        matching: find.byType(StyleMatePhoto),
      ),
    );
    expect(fotos, hasLength(2));
    for (final foto in fotos) {
      expect(foto.fit, BoxFit.contain);
      expect(foto.backgroundColor, Colors.transparent);
      expect(foto.borderRadius, 0);
    }
  });

  testWidgets('distribución dinámica: sin prendas no hay huecos vacíos', (
    tester,
  ) async {
    await _montar(tester, <AssistantFlatLayPieza>[
      _pieza(RolPrenda.superior),
      _pieza(RolPrenda.calzado),
    ]);

    expect(find.byType(StyleMatePhoto), findsNWidgets(2));
    final lienzo = tester.getRect(_clave('asistente-flatlay'));
    final primera = tester.getRect(_clave('asistente-flatlay-superior-0'));
    final segunda = tester.getRect(_clave('asistente-flatlay-calzado-0'));
    expect(primera.topLeft.dx, lienzo.left + 16);
    expect(segunda.topLeft.dx, greaterThan(primera.topLeft.dx));
    expect(segunda.top, primera.top);
  });

  testWidgets('el vestido ocupa la primera celda', (tester) async {
    await _montar(tester, <AssistantFlatLayPieza>[
      _pieza(RolPrenda.calzado),
      _pieza(RolPrenda.vestido),
    ]);

    final lienzo = tester.getRect(_clave('asistente-flatlay'));
    final vestido = tester.getRect(_clave('asistente-flatlay-vestido-0'));
    expect(vestido.topLeft, Offset(lienzo.left + 16, lienzo.top + 16));
  });

  testWidgets('ninguna pieza desborda el lienzo en combinaciones distintas', (
    tester,
  ) async {
    final combinaciones = <List<AssistantFlatLayPieza>>[
      <AssistantFlatLayPieza>[
        _pieza(RolPrenda.superior),
        _pieza(RolPrenda.inferior),
        _pieza(RolPrenda.calzado),
        _pieza(RolPrenda.chaqueta),
        _pieza(RolPrenda.accesorio),
        _pieza(RolPrenda.accesorio, posicion: 1),
        _pieza(RolPrenda.cartera),
      ],
      <AssistantFlatLayPieza>[
        _pieza(RolPrenda.vestido),
        _pieza(RolPrenda.calzado),
        _pieza(RolPrenda.chaqueta),
        _pieza(RolPrenda.accesorio),
        _pieza(RolPrenda.cartera),
      ],
      <AssistantFlatLayPieza>[_pieza(RolPrenda.superior)],
      <AssistantFlatLayPieza>[
        _pieza(RolPrenda.inferior),
        _pieza(RolPrenda.cartera),
      ],
    ];

    for (final piezas in combinaciones) {
      await _montar(tester, piezas);
      final lienzo = tester.getRect(_clave('asistente-flatlay'));
      for (final pieza in piezas) {
        final clave = 'asistente-flatlay-${pieza.rol.name}-${pieza.posicion}';
        final caja = tester.getRect(_clave(clave));
        final motivo = 'Fuera del lienzo: $clave ($caja vs $lienzo)';
        expect(
          caja.left,
          greaterThanOrEqualTo(lienzo.left - 0.5),
          reason: motivo,
        );
        expect(
          caja.top,
          greaterThanOrEqualTo(lienzo.top - 0.5),
          reason: motivo,
        );
        expect(
          caja.right,
          lessThanOrEqualTo(lienzo.right + 0.5),
          reason: motivo,
        );
        expect(
          caja.bottom,
          lessThanOrEqualTo(lienzo.bottom + 0.5),
          reason: motivo,
        );
      }
    }
  });

  testWidgets('lienzo limpio: blanco, sin tarjeta ni decoración', (
    tester,
  ) async {
    await _montar(tester, <AssistantFlatLayPieza>[
      _pieza(RolPrenda.superior),
      _pieza(RolPrenda.inferior),
    ]);

    final lienzo = tester.widget<Container>(_clave('asistente-flatlay'));
    expect(lienzo.decoration, isNull);
    expect(lienzo.color, Colors.white);
    final contenedores = tester.widgetList<Container>(
      find.descendant(
        of: find.byType(AssistantFlatLay),
        matching: find.byType(Container),
      ),
    );
    expect(
      contenedores.every((contenedor) => contenedor.decoration == null),
      isTrue,
    );
  });

  testWidgets('mantiene la semántica de la vista plana y de cada prenda', (
    tester,
  ) async {
    final semantica = tester.ensureSemantics();
    await _montar(tester, <AssistantFlatLayPieza>[
      _pieza(RolPrenda.superior),
      _pieza(RolPrenda.inferior),
    ]);
    expect(
      find.bySemanticsLabel(RegExp('Vista plana del outfit con fotos reales')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('^Superior:')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Inferior:')), findsOneWidget);
    semantica.dispose();
  });

  testWidgets('sin piezas no lanza excepciones', (tester) async {
    await _montar(tester, const <AssistantFlatLayPieza>[]);
    expect(tester.takeException(), isNull);
    expect(_clave('asistente-flatlay'), findsOneWidget);
  });

  testWidgets('TASK-165: chaqueta y blusa intercambian su celda', (
    tester,
  ) async {
    await _montar(tester, <AssistantFlatLayPieza>[
      _pieza(RolPrenda.superior),
      _pieza(RolPrenda.chaqueta),
    ]);

    final superior = tester.getRect(_clave('asistente-flatlay-superior-0'));
    final chaqueta = tester.getRect(_clave('asistente-flatlay-chaqueta-0'));
    // La chaqueta ocupa la primera celda y la blusa la que antes era suya.
    expect(chaqueta.top, superior.top);
    expect(chaqueta.left, lessThan(superior.left));
  });
}
