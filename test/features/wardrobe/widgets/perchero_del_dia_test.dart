import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/features/outfit/data/location_provider.dart';
import 'package:stylemate/features/outfit/data/weather_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/widgets/garment_color_view.dart';
import 'package:stylemate/features/wardrobe/widgets/perchero_del_dia.dart';

/// TASK-203: el perchero usa prendas REALES de la sesión y un clima leído por
/// los servicios inyectados. Nunca inventa prendas ni clima.

class _UbicacionFija implements LocationProvider {
  const _UbicacionFija(this.resultado);

  final LocationResult resultado;

  @override
  Future<LocationResult> ubicacionBajoDemanda() async => resultado;
}

class _ClimaFijo implements WeatherFetcher {
  const _ClimaFijo(this.lectura);

  final WeatherReading? lectura;

  @override
  Future<WeatherReading?> obtenerClima({
    required double latitud,
    required double longitud,
    DateTime? fecha,
  }) async => lectura;
}

const LocationResult _sinPermiso = LocationResult(
  status: LocationStatus.denegada,
);
const LocationResult _conUbicacion = LocationResult(
  status: LocationStatus.autorizada,
  latitud: -1.05,
  longitud: -80.45,
);

Garment _prenda({
  required String id,
  String? nombre,
  String categoria = 'blusas-tops',
  String? color,
  String? colorDominante,
  String? clima,
  String disponibilidad = 'disponible',
  bool activa = true,
  bool favorita = false,
}) {
  return Garment(
    id: id,
    photoPath: 'uid-1/$id.png',
    categoria: categoria,
    nombreEtiqueta: nombre,
    color: color,
    colorDominante: colorDominante,
    clima: clima,
    disponibilidad: disponibilidad,
    activa: activa,
    esFavorita: favorita,
    createdAt: DateTime(2026, 12, 10),
  );
}

Future<void> _pumpPerchero(
  WidgetTester tester, {
  List<Garment> garments = const <Garment>[],
  ValueChanged<Garment>? onUsarHoy,
  LocationProvider location = const _UbicacionFija(_sinPermiso),
  WeatherFetcher weather = const _ClimaFijo(null),
  Size size = const Size(900, 1600),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: PercheroDelDia(
            garments: garments,
            onUsarHoy: onUsarHoy,
            locationProvider: location,
            weatherFetcher: weather,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sin permiso elige 3 disponibles y avisa «Clima no disponible»', (
    tester,
  ) async {
    await _pumpPerchero(
      tester,
      garments: <Garment>[
        _prenda(id: 'g-1', nombre: 'Blusa'),
        _prenda(id: 'g-2', nombre: 'Pantalón', categoria: 'pantalones'),
        _prenda(id: 'g-3', nombre: 'Tenis', categoria: 'calzado'),
        _prenda(id: 'g-4', nombre: 'Falda', categoria: 'faldas'),
        _prenda(
          id: 'g-5',
          nombre: 'En lavandería',
          disponibilidad: 'lavanderia',
        ),
      ],
    );

    expect(find.text('Clima no disponible'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      expect(find.byKey(ValueKey<String>('perchero-card-$i')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey<String>('perchero-card-3')), findsNothing);
    expect(find.text('En lavandería'), findsNothing);
  });

  testWidgets(
    'con clima prioriza prendas compatibles y completa con el resto',
    (tester) async {
      await _pumpPerchero(
        tester,
        location: const _UbicacionFija(_conUbicacion),
        // 5 °C → frío según WeatherNormalizer.
        weather: const _ClimaFijo(WeatherReading(temperatura: 5)),
        garments: <Garment>[
          _prenda(id: 'g-1', nombre: 'Templada', clima: 'templado'),
          _prenda(id: 'g-2', nombre: 'Fría A', clima: 'frio'),
          _prenda(id: 'g-3', nombre: 'Sin clima'),
          _prenda(id: 'g-4', nombre: 'Fría B', clima: 'frio'),
        ],
      );

      expect(find.text('Clima de hoy: Frío'), findsOneWidget);
      // Primero las compatibles (en su orden), después el resto; máximo 3.
      final nombres = <String>[
        for (var i = 0; i < 3; i++)
          tester
              .widget<Text>(find.byKey(ValueKey<String>('perchero-nombre-$i')))
              .data!,
      ];
      expect(nombres, <String>['Fría A', 'Fría B', 'Templada']);
    },
  );

  testWidgets(
    'si la lectura de clima falla se eligen disponibles sin inventar',
    (tester) async {
      await _pumpPerchero(
        tester,
        location: const _UbicacionFija(_conUbicacion),
        weather: const _ClimaFijo(null),
        garments: <Garment>[
          _prenda(id: 'g-1', nombre: 'Blusa', clima: 'frio'),
          _prenda(id: 'g-2', nombre: 'Pantalón', categoria: 'pantalones'),
        ],
      );

      expect(find.text('Clima no disponible'), findsOneWidget);
      expect(find.text('Blusa'), findsOneWidget);
      expect(find.text('Pantalón'), findsOneWidget);
    },
  );

  testWidgets('cada tarjeta usa su etiqueta real y el color en palabras', (
    tester,
  ) async {
    await _pumpPerchero(
      tester,
      garments: <Garment>[
        _prenda(id: 'g-1', nombre: 'Blusa de seda', color: 'rojo'),
        _prenda(
          id: 'g-2',
          categoria: 'pantalones',
          colorDominante: 'azul marino',
        ),
        _prenda(id: 'g-3', nombre: 'Neutra'),
      ],
    );

    // nombreEtiqueta ?? categoria como etiqueta principal.
    expect(find.text('Blusa de seda'), findsOneWidget);
    expect(find.text('pantalones'), findsOneWidget);
    // color ?? colorDominante ?? 'Sin color'.
    expect(find.text('rojo'), findsOneWidget);
    expect(find.text('azul marino'), findsOneWidget);
    expect(find.text('Sin color'), findsOneWidget);

    // El punto cromático usa la misma muestra que el resto de la app.
    final punto = tester.widget<Container>(
      find.descendant(
        of: find.byKey(const ValueKey<String>('perchero-card-0')),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
        ),
      ),
    );
    expect(
      (punto.decoration! as BoxDecoration).color,
      muestraColorPrenda('rojo', null),
    );
  });

  testWidgets('«Usar hoy» entrega la prenda de su tarjeta, sin imprimir', (
    tester,
  ) async {
    Garment? elegida;
    final mensajes = <String?>[];
    final original = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) => mensajes.add(message);
    addTearDown(() => debugPrint = original);

    await _pumpPerchero(
      tester,
      onUsarHoy: (garment) => elegida = garment,
      garments: <Garment>[
        _prenda(id: 'g-1', nombre: 'Blusa'),
        _prenda(id: 'g-2', nombre: 'Pantalón', categoria: 'pantalones'),
      ],
    );

    await tester.tap(find.byKey(const ValueKey<String>('perchero-usar-hoy-1')));
    await tester.pumpAndSettle();

    expect(elegida?.id, 'g-2');
    expect(mensajes, isEmpty);
  });

  testWidgets('no inventa prendas: con una sola disponible muestra una', (
    tester,
  ) async {
    await _pumpPerchero(
      tester,
      garments: <Garment>[_prenda(id: 'g-1', nombre: 'Única')],
    );

    expect(
      find.byKey(const ValueKey<String>('perchero-card-0')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('perchero-card-1')), findsNothing);
  });

  testWidgets('armario vacío: mensaje honesto y sin tarjetas', (tester) async {
    await _pumpPerchero(tester);

    expect(
      find.byKey(const ValueKey<String>('perchero-vacio')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('perchero-card-0')), findsNothing);
  });

  testWidgets('TASK-177: títulos con PlayfairDisplay incluida en el APK', (
    tester,
  ) async {
    await _pumpPerchero(
      tester,
      garments: <Garment>[_prenda(id: 'g-1', nombre: 'Blusa')],
    );

    expect(StyleMateTypography.fontDisplay, 'PlayfairDisplay');
    final titulo = tester.widget<Text>(find.text('Perchero del día'));
    expect(titulo.style?.fontFamily, StyleMateTypography.fontDisplay);
    expect(titulo.style?.fontSize, 21);
    expect(titulo.style?.fontWeight, FontWeight.w600);

    final prenda = tester.widget<Text>(
      find.byKey(const ValueKey<String>('perchero-nombre-0')),
    );
    expect(prenda.style?.fontFamily, StyleMateTypography.fontDisplay);
    expect(prenda.style?.fontSize, 14);
    expect(prenda.style?.fontWeight, FontWeight.w600);
  });

  testWidgets('la lista es horizontal y se desplaza', (tester) async {
    await _pumpPerchero(
      tester,
      size: const Size(360, 1400),
      garments: <Garment>[
        _prenda(id: 'g-1', nombre: 'Uno'),
        _prenda(id: 'g-2', nombre: 'Dos'),
        _prenda(id: 'g-3', nombre: 'Tres'),
      ],
    );

    final lista = tester.widget<ListView>(
      find.byKey(const ValueKey<String>('perchero-lista')),
    );
    expect(lista.scrollDirection, Axis.horizontal);

    final antes = tester
        .getTopLeft(find.byKey(const ValueKey<String>('perchero-card-0')))
        .dx;
    await tester.drag(
      find.byKey(const ValueKey<String>('perchero-lista')),
      const Offset(-120, 0),
    );
    await tester.pumpAndSettle();
    final despues = tester
        .getTopLeft(find.byKey(const ValueKey<String>('perchero-card-0')))
        .dx;
    expect(despues, lessThan(antes));
  });

  testWidgets('320 dp sin desbordes', (tester) async {
    await _pumpPerchero(
      tester,
      size: const Size(320, 800),
      garments: <Garment>[
        _prenda(
          id: 'g-1',
          nombre: 'Blusa de seda con nombre largo',
          color: 'rojo',
        ),
        _prenda(id: 'g-2', nombre: 'Pantalón', categoria: 'pantalones'),
        _prenda(id: 'g-3', nombre: 'Tenis', categoria: 'calzado'),
      ],
    );

    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey<String>('perchero-card-0')),
      findsOneWidget,
    );
  });
}
