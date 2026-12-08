import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
          child: SizedBox(width: 360, child: AssistantFlatLay(piezas: piezas)),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _clave(String clave) => find.byKey(ValueKey<String>(clave));

/// Caja envolvente real de una pieza, aplicando su rotación si la tiene.
Rect _aabb(WidgetTester tester, Finder finder) {
  final box = tester.renderObject<RenderBox>(finder);
  final puntos = <Offset>[
    for (final local in <Offset>[
      Offset.zero,
      Offset(box.size.width, 0),
      Offset(0, box.size.height),
      box.size.bottomRight(Offset.zero),
    ])
      box.localToGlobal(local),
  ];
  final xs = puntos.map((punto) => punto.dx);
  final ys = puntos.map((punto) => punto.dy);
  return Rect.fromLTRB(
    xs.reduce(math.min),
    ys.reduce(math.min),
    xs.reduce(math.max),
    ys.reduce(math.max),
  );
}

void main() {
  testWidgets('columna central en silueta: ordenada, centrada y unida', (
    tester,
  ) async {
    await _montar(tester, <AssistantFlatLayPieza>[
      _pieza(RolPrenda.superior),
      _pieza(RolPrenda.inferior),
      _pieza(RolPrenda.calzado),
    ]);

    final lienzo = tester.getRect(_clave('asistente-flatlay'));
    final superior = tester.getRect(_clave('asistente-flatlay-superior-0'));
    final inferior = tester.getRect(_clave('asistente-flatlay-inferior-0'));
    final calzado = tester.getRect(_clave('asistente-flatlay-calzado-0'));

    // Blusa arriba, short justo debajo y zapatos al final.
    expect(superior.top, lessThan(inferior.top));
    expect(inferior.top, lessThan(calzado.top));
    // Sin hueco grande entre las tres: se solapan o quedan a menos de 1 dp.
    expect(inferior.top, lessThanOrEqualTo(superior.bottom + 1));
    expect(calzado.top, lessThanOrEqualTo(inferior.bottom + 1));

    // Silueta centrada horizontalmente.
    expect(
      superior.center.dx,
      moreOrLessEquals(lienzo.center.dx, epsilon: 0.5),
    );
    expect(
      inferior.center.dx,
      moreOrLessEquals(lienzo.center.dx, epsilon: 0.5),
    );
    expect(calzado.center.dx, moreOrLessEquals(lienzo.center.dx, epsilon: 0.5));

    // TASK-145: la silueta sube un poco; el margen superior es menor.
    final arriba = superior.top - lienzo.top;
    final abajo = lienzo.bottom - calzado.bottom;
    expect(arriba, lessThan(abajo));
  });

  testWidgets(
    'chaqueta a la derecha; accesorio arriba y cartera abajo a la izquierda',
    (tester) async {
      await _montar(tester, <AssistantFlatLayPieza>[
        _pieza(RolPrenda.superior),
        _pieza(RolPrenda.inferior),
        _pieza(RolPrenda.calzado),
        _pieza(RolPrenda.chaqueta),
        _pieza(RolPrenda.accesorio),
        _pieza(RolPrenda.cartera),
      ]);

      final lienzo = tester.getRect(_clave('asistente-flatlay'));
      final superior = tester.getRect(_clave('asistente-flatlay-superior-0'));
      final inferior = tester.getRect(_clave('asistente-flatlay-inferior-0'));
      final chaqueta = _aabb(tester, _clave('asistente-flatlay-chaqueta-0'));
      final accesorio = _aabb(tester, _clave('asistente-flatlay-accesorio-0'));
      final cartera = _aabb(tester, _clave('asistente-flatlay-cartera-0'));

      // Chaqueta en el lateral derecho, a la altura de blusa/short.
      expect(chaqueta.center.dx, greaterThan(lienzo.center.dx));
      expect(chaqueta.top, lessThan(inferior.center.dy));
      expect(chaqueta.bottom, greaterThan(superior.center.dy));

      // Accesorio arriba a la izquierda, a la altura de la blusa.
      expect(accesorio.center.dx, lessThan(lienzo.center.dx));
      expect(accesorio.top, lessThan(inferior.top));

      // Cartera abajo a la izquierda, a la altura del short o los zapatos.
      expect(cartera.center.dx, lessThan(lienzo.center.dx));
      expect(cartera.top, greaterThanOrEqualTo(inferior.top));
    },
  );

  testWidgets('ninguna pieza desborda el lienzo en combinaciones distintas', (
    tester,
  ) async {
    final combinaciones = <List<AssistantFlatLayPieza>>[
      <AssistantFlatLayPieza>[
        _pieza(RolPrenda.superior),
        _pieza(RolPrenda.inferior),
        _pieza(RolPrenda.calzado),
        _pieza(RolPrenda.chaqueta),
        _pieza(RolPrenda.accesorio, posicion: 0),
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
      // Datos inconsistentes a propósito: todo a la vez no debe desbordar.
      <AssistantFlatLayPieza>[
        _pieza(RolPrenda.superior),
        _pieza(RolPrenda.inferior),
        _pieza(RolPrenda.vestido),
        _pieza(RolPrenda.calzado),
        _pieza(RolPrenda.chaqueta),
        _pieza(RolPrenda.accesorio, posicion: 0),
        _pieza(RolPrenda.accesorio, posicion: 1),
        _pieza(RolPrenda.accesorio, posicion: 2),
        _pieza(RolPrenda.cartera),
      ],
    ];

    for (final piezas in combinaciones) {
      await _montar(tester, piezas);
      final lienzo = tester.getRect(_clave('asistente-flatlay'));
      for (final pieza in piezas) {
        final clave = 'asistente-flatlay-${pieza.rol.name}-${pieza.posicion}';
        final caja = _aabb(tester, _clave(clave));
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

  testWidgets('vestido como pieza central centrada', (tester) async {
    await _montar(tester, <AssistantFlatLayPieza>[
      _pieza(RolPrenda.vestido),
      _pieza(RolPrenda.calzado),
    ]);

    final lienzo = tester.getRect(_clave('asistente-flatlay'));
    final vestido = tester.getRect(_clave('asistente-flatlay-vestido-0'));
    final calzado = tester.getRect(_clave('asistente-flatlay-calzado-0'));

    expect(vestido.center.dx, moreOrLessEquals(lienzo.center.dx, epsilon: 0.5));
    expect(vestido.top, lessThan(calzado.top));
    expect(calzado.top, lessThanOrEqualTo(vestido.bottom + 1));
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

  testWidgets('mantiene la semántica de la vista plana', (tester) async {
    final semantica = tester.ensureSemantics();
    await _montar(tester, <AssistantFlatLayPieza>[
      _pieza(RolPrenda.superior),
      _pieza(RolPrenda.inferior),
    ]);
    expect(
      find.bySemanticsLabel(RegExp('Vista plana del outfit con fotos reales')),
      findsOneWidget,
    );
    semantica.dispose();
  });

  testWidgets('sin piezas no lanza excepciones', (tester) async {
    await _montar(tester, const <AssistantFlatLayPieza>[]);
    expect(tester.takeException(), isNull);
    expect(_clave('asistente-flatlay'), findsOneWidget);
  });
}
