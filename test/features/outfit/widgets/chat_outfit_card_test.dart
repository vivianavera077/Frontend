import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/features/outfit/data/chat_service.dart';
import 'package:stylemate/features/outfit/widgets/chat_outfit_card.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/widgets/garment_color_view.dart';

Garment _prenda(
  String id,
  String categoria, {
  String? nombre,
  String? color,
  String? colorDominante,
  bool activa = true,
}) => Garment(
  id: id,
  photoPath: 'uid/$id.jpg',
  categoria: categoria,
  nombreEtiqueta: nombre,
  color: color,
  colorDominante: colorDominante,
  createdAt: DateTime(2026),
  activa: activa,
);

OutfitData _outfit(List<String> ids, {bool disponible = true}) => OutfitData(
  titulo: 'Casual',
  prendas: <OutfitDataPrenda>[
    for (final id in ids) OutfitDataPrenda(garmentId: id, rol: 'rol'),
  ],
  disponible: disponible,
);

Widget _app(
  OutfitData outfit,
  List<Garment> armario, {
  double? temperatura,
  DateTime? fechaReconocida,
  VoidCallback? onElegirFecha,
  VoidCallback? onCambiar,
}) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: ChatOutfitCard(
        outfit: outfit,
        armario: armario,
        temperatura: temperatura,
        fechaReconocida: fechaReconocida,
        onElegirFecha: onElegirFecha,
        onCambiar: onCambiar,
      ),
    ),
  ),
);

void main() {
  testWidgets('3 fotos en lista horizontal y el título cuenta prendas reales', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_outfit(<String>['top-1', 'pant-1', 'zap-1']), <Garment>[
        _prenda('top-1', 'blusas-tops', nombre: 'Blusa lino'),
        _prenda('pant-1', 'pantalones'),
        _prenda('zap-1', 'calzado'),
      ]),
    );

    expect(find.byKey(const ValueKey<String>('chat-outfit-tarjeta')), findsOne);
    for (final id in <String>['top-1', 'pant-1', 'zap-1']) {
      expect(find.byKey(ValueKey<String>('chat-outfit-foto-$id')), findsOne);
    }
    expect(find.text('Propuesta · 3 prendas'), findsOneWidget);
    final lista = tester.widget<ListView>(
      find.byKey(const ValueKey<String>('chat-outfit-fotos')),
    );
    expect(lista.scrollDirection, Axis.horizontal);
    expect(
      find.byKey(const ValueKey<String>('chat-outfit-elegir-fecha')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('chat-outfit-cambiar-prenda')),
      findsOneWidget,
    );
    // Sin fecha reconocida no se inventa una: el botón la pide.
    expect(find.text('Elegir fecha'), findsOneWidget);
    expect(find.text('Cambiar'), findsOneWidget);
  });

  testWidgets('la fecha reconocida se muestra corta en el botón', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_outfit(<String>['top-1']), <Garment>[
        _prenda('top-1', 'blusas-tops'),
      ], fechaReconocida: DateTime(2026, 12, 17)),
    );

    expect(find.text('Agendar · Jue 17 dic'), findsOneWidget);
    expect(find.text('Elegir fecha'), findsNothing);
  });

  testWidgets('5 fotos incluyen cartera y accesorio al desplazar', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _outfit(<String>['top-1', 'pant-1', 'zap-1', 'bolso-1', 'joya-1']),
        <Garment>[
          _prenda('top-1', 'blusas-tops'),
          _prenda('pant-1', 'pantalones'),
          _prenda('zap-1', 'calzado'),
          _prenda('bolso-1', 'carteras'),
          _prenda('joya-1', 'accesorios'),
        ],
      ),
    );

    // Tres visibles; las otras dos existen al desplazar la lista.
    expect(
      find.byKey(const ValueKey<String>('chat-outfit-foto-top-1')),
      findsOne,
    );
    await tester.drag(
      find.byKey(const ValueKey<String>('chat-outfit-fotos')),
      const Offset(-800, 0),
    );
    await tester.pumpAndSettle();
    for (final id in <String>['bolso-1', 'joya-1']) {
      expect(find.byKey(ValueKey<String>('chat-outfit-foto-$id')), findsOne);
    }
    expect(find.text('Propuesta · 5 prendas'), findsOneWidget);
  });

  testWidgets('un ID inexistente no se dibuja ni se cuenta', (tester) async {
    await tester.pumpWidget(
      _app(_outfit(<String>['top-1', 'fantasma', 'pant-1']), <Garment>[
        _prenda('top-1', 'blusas-tops'),
        _prenda('pant-1', 'pantalones'),
      ]),
    );

    expect(
      find.byKey(const ValueKey<String>('chat-outfit-foto-top-1')),
      findsOne,
    );
    expect(
      find.byKey(const ValueKey<String>('chat-outfit-foto-pant-1')),
      findsOne,
    );
    expect(
      find.byKey(const ValueKey<String>('chat-outfit-foto-fantasma')),
      findsNothing,
    );
    expect(find.text('Propuesta · 2 prendas'), findsOneWidget);
  });

  testWidgets('cada foto lleva «● nombre · color» con el punto del color', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_outfit(<String>['top-1', 'pant-1', 'zap-1']), <Garment>[
        _prenda('top-1', 'blusas-tops', nombre: 'Blusa lino', color: 'rosa'),
        _prenda('pant-1', 'pantalones', color: 'negro'),
        _prenda('zap-1', 'calzado', nombre: 'Zapatos', colorDominante: 'beige'),
      ]),
    );

    // Nombre propio + color; sin nombre cae a la categoría; sin color usa el
    // color dominante guardado.
    expect(find.text('● Blusa lino · rosa'), findsOneWidget);
    expect(find.text('● pantalones · negro'), findsOneWidget);
    expect(find.text('● Zapatos · beige'), findsOneWidget);

    final etiqueta = tester.widget<Text>(
      find.byKey(const ValueKey<String>('chat-outfit-etiqueta-top-1')),
    );
    final punto = (etiqueta.textSpan! as TextSpan).children!.first as TextSpan;
    expect(punto.text, '● ');
    expect(punto.style?.color, muestraColorPrenda('rosa', null));
  });

  testWidgets('temperatura real se muestra y no se inventa sin ella', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_outfit(<String>['top-1'], disponible: false), <Garment>[
        _prenda('top-1', 'blusas-tops'),
      ], temperatura: 21.4),
    );

    expect(find.text('Ideal para 21°C'), findsOneWidget);
    // «Todo disponible»/«Revisa disponibilidad» ya no forman parte del diseño.
    expect(find.textContaining('Todo disponible'), findsNothing);
    expect(find.textContaining('Revisa disponibilidad'), findsNothing);

    await tester.pumpWidget(
      _app(_outfit(<String>['top-1']), <Garment>[
        _prenda('top-1', 'blusas-tops'),
      ]),
    );
    // Sin temperatura consultada no se inventan grados ni una línea de clima.
    expect(find.textContaining('Ideal para'), findsNothing);
    expect(find.textContaining('°C'), findsNothing);
  });

  testWidgets('Cambiar pide otro look real sin abrir la hoja de prendas', (
    tester,
  ) async {
    var pedidos = 0;
    await tester.pumpWidget(
      _app(_outfit(<String>['top-1', 'pant-1']), <Garment>[
        _prenda('top-1', 'blusas-tops'),
        _prenda('top-2', 'blusas-tops'),
        _prenda('pant-1', 'pantalones'),
      ], onCambiar: () => pedidos++),
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('chat-outfit-cambiar-prenda')),
    );
    await tester.pumpAndSettle();

    expect(pedidos, 1);
    // La hoja de alternativas por prenda se retiró.
    expect(find.text('Cambiar prenda'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('chat-outfit-alternativa-top-2')),
      findsNothing,
    );
  });

  testWidgets('Agendar delega en la pantalla', (tester) async {
    var pedidas = 0;
    await tester.pumpWidget(
      _app(_outfit(<String>['top-1']), <Garment>[
        _prenda('top-1', 'blusas-tops'),
      ], onElegirFecha: () => pedidas++),
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('chat-outfit-elegir-fecha')),
    );
    await tester.pumpAndSettle();

    expect(pedidas, 1);
  });

  testWidgets(
    'tocar la tarjeta abre la vista completa con las mismas acciones',
    (tester) async {
      var fechas = 0;
      var cambios = 0;
      await tester.pumpWidget(
        _app(
          _outfit(<String>['top-1', 'pant-1']),
          <Garment>[
            _prenda(
              'top-1',
              'blusas-tops',
              nombre: 'Blusa lino',
              color: 'rosa',
            ),
            _prenda('pant-1', 'pantalones', color: 'negro'),
          ],
          fechaReconocida: DateTime(2026, 12, 17),
          onElegirFecha: () => fechas++,
          onCambiar: () => cambios++,
        ),
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('chat-outfit-titulo')),
      );
      await tester.pumpAndSettle();

      final vista = find.byKey(
        const ValueKey<String>('chat-outfit-vista-completa'),
      );
      expect(vista, findsOneWidget);
      // Mismas prendas con su etiqueta real y la misma fecha.
      expect(
        find.descendant(
          of: vista,
          matching: find.byKey(
            const ValueKey<String>('chat-outfit-vista-foto-top-1'),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: vista, matching: find.text('● Blusa lino · rosa')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: vista, matching: find.text('Agendar · Jue 17 dic')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('chat-outfit-vista-fecha')),
      );
      await tester.pumpAndSettle();
      expect(fechas, 1);

      await tester.tap(
        find.byKey(const ValueKey<String>('chat-outfit-vista-cambiar')),
      );
      await tester.pumpAndSettle();
      expect(cambios, 1);

      await tester.tap(
        find.byKey(const ValueKey<String>('chat-outfit-cerrar-vista')),
      );
      await tester.pumpAndSettle();
      expect(vista, findsNothing);
    },
  );

  testWidgets('a 320 dp la tarjeta y su vista completa no desbordan', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _app(_outfit(<String>['top-1', 'pant-1', 'zap-1', 'bolso-1']), <Garment>[
        _prenda('top-1', 'blusas-tops', nombre: 'Blusa lino', color: 'rosa'),
        _prenda('pant-1', 'pantalones', color: 'negro'),
        _prenda('zap-1', 'calzado', color: 'beige'),
        _prenda('bolso-1', 'carteras', color: 'café'),
      ], fechaReconocida: DateTime(2026, 12, 17)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey<String>('chat-outfit-titulo')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
