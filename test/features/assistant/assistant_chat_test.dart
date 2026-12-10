import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/assistant/views/assistant_chat_sheet.dart';
import 'package:stylemate/features/assistant/views/assistant_outfit_result_screen.dart';
import 'package:stylemate/features/assistant/widgets/assistant_bubble.dart';
import 'package:stylemate/features/assistant/widgets/assistant_flat_lay.dart';
import 'package:stylemate/features/outfit/data/location_provider.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/data/weather_service.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';
import 'package:stylemate/features/session/views/private_shell.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_product.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../outfit/support/fakes_clima.dart';
import '../outfit/support/fakes_outfit_engine.dart';

const String _uid = 'u-1';

class _FakeGarmentService extends GarmentService {
  @override
  Future<List<Garment>> listMine(String uid) async => <Garment>[];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();
}

class _FakeGarmentServiceConPrendas extends GarmentService {
  _FakeGarmentServiceConPrendas(this.prendas);

  final List<Garment> prendas;

  @override
  Future<List<Garment>> listMine(String uid) async => prendas;

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();
}

class _FakeGuardados extends SavedOutfitService {
  int guardados = 0;

  @override
  Future<void> save(
    String uid, {
    required String? fechaCivil,
    required Map<String, Object?> criterios,
    required Map<String, Object?> sugerencias,
    required List<ItemGuardado> items,
  }) async {
    guardados++;
  }

  @override
  Future<List<SavedOutfit>> listMine(String uid) async => const <SavedOutfit>[];

  @override
  Future<void> remove(String id, String uid) async {}
}

/// Registra que la hoja retira su listener del armario al cerrarse.
class _TrackingWardrobe extends WardrobeViewModel {
  _TrackingWardrobe() : super(garmentService: _FakeGarmentService(), uid: _uid);

  bool removioListener = false;

  @override
  void removeListener(VoidCallback listener) {
    removioListener = true;
    super.removeListener(listener);
  }
}

WardrobeViewModel _armario() =>
    WardrobeViewModel(garmentService: _FakeGarmentService(), uid: _uid);

Future<WardrobeViewModel> _armarioConPrendas() async {
  final prendas = <Garment>[
    prendaCategoria('sup-1', categoria: 'blusas-tops').copyWith(
      nombreEtiqueta: 'Blusa blanca',
      photoUrl: 'https://ejemplo.test/u/sup-1.jpg',
    ),
    prendaCategoria('sup-2', categoria: 'blusas-tops').copyWith(
      nombreEtiqueta: 'Blusa lavanda',
      photoUrl: 'https://ejemplo.test/u/sup-2.jpg',
    ),
    prendaCategoria('inf-1', categoria: 'pantalones').copyWith(
      nombreEtiqueta: 'Pantalón negro',
      photoUrl: 'https://ejemplo.test/u/inf-1.jpg',
    ),
    prendaCategoria(
      'sh-1',
      categoria: 'calzado',
      subcategoria: 'mocasines',
    ).copyWith(
      nombreEtiqueta: 'Mocasines',
      photoUrl: 'https://ejemplo.test/u/sh-1.jpg',
    ),
    prendaCategoria('acc-1', categoria: 'accesorios').copyWith(
      nombreEtiqueta: 'Collar',
      photoUrl: 'https://ejemplo.test/u/acc-1.jpg',
    ),
    prendaCategoria(
      'car-1',
      categoria: 'carteras',
      subcategoria: 'Bolso',
    ).copyWith(
      nombreEtiqueta: 'Bolso',
      photoUrl: 'https://ejemplo.test/u/car-1.jpg',
    ),
  ];
  final armario = WardrobeViewModel(
    garmentService: _FakeGarmentServiceConPrendas(prendas),
    uid: _uid,
  );
  await armario.load();
  return armario;
}

Widget _appShell({WardrobeViewModel? armario}) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: PrivateShell(
    wardrobe: const Text('armario'),
    profile: const Text('perfil'),
    wardrobeViewModel: armario,
  ),
);

/// Motor de prueba que devuelve un outfit con vestido: permite comprobar la
/// lista de categorías del asistente sin depender del inventario real.
class _MotorConVestido extends OutfitEngine {
  const _MotorConVestido();

  @override
  GenerationResult generate(OutfitContext contexto, {int semilla = 1}) {
    return GenerationResult(
      outfits: <OutfitProposal>[
        OutfitProposal(
          id: 'prueba-vestido',
          roles: const <RolPrenda, String>{
            RolPrenda.vestido: 'ves-1',
            RolPrenda.calzado: 'sh-1',
          },
          fechaCivil: null,
          criterios: const CriteriosOutfit(),
          versionReglas: 1,
          semilla: semilla,
          puntaje: 1,
          explicacion: 'Conjunto de prueba.',
          compatibilidadClima: CompatibilidadClima.neutra,
        ),
      ],
      estado: EstadoGeneracion.listo,
      explicacion: 'Propuestas de prueba.',
    );
  }
}

Future<void> _abrirChat(WidgetTester tester) async {
  await tester.tap(find.byType(AssistantBubble));
  await tester.pumpAndSettle();
}

Future<void> _toca(WidgetTester tester, String clave) async {
  final finder = find.byKey(ValueKey<String>(clave));
  expect(finder, findsOneWidget, reason: 'No apareció $clave');
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _abrirChatDirecto(
  WidgetTester tester, {
  WardrobeViewModel? armario,
  Garment? ancla,
  LocationProvider? ubicacion,
  WeatherFetcher? clima,
  AssistantDatePicker? elegirFecha,
  AssistantProductosMaquillaje? productos,
  OutfitSaveController? guardado,
}) async {
  final inventario = armario ?? _armario();
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              key: const ValueKey<String>('abrir-chat'),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => AssistantChatSheet(
                  wardrobe: inventario,
                  ancla: ancla,
                  locationProvider: ubicacion,
                  weatherFetcher: clima,
                  elegirFecha: elegirFecha,
                  cargarProductosMaquillaje: productos,
                  saveController: guardado,
                ),
              ),
              child: const Text('Abrir chat'),
            ),
          ),
        ),
      ),
    ),
  );
  await _toca(tester, 'abrir-chat');
}

/// Lleva el diálogo hasta el paso de fecha con una ocasión formal.
Future<void> _hastaFecha(WidgetTester tester) async {
  await _toca(tester, 'asistente-accion-outfit');
  // El camino corto pide fecha; aquí se abre el flujo clásico.
  await tester.enterText(
    find.byKey(const ValueKey<String>('asistente-entrada')),
    'personalizar',
  );
  await _toca(tester, 'asistente-enviar');
  await _toca(tester, 'asistente-ocasion-formal');
  await _toca(tester, 'asistente-clima-templado');
  await _toca(tester, 'asistente-accesorios-si');
  await _toca(tester, 'asistente-accesorios-2');
}

void main() {
  testWidgets('recomendación directa: solo pide fecha y genera', (
    tester,
  ) async {
    final armario = await _armarioConPrendas();
    await _abrirChatDirecto(
      tester,
      armario: armario,
      ubicacion: FakeLocation(
        const LocationResult(
          status: LocationStatus.autorizada,
          latitud: 1,
          longitud: 2,
        ),
      ),
      clima: FakeWeather(
        const WeatherReading(temperatura: 18, precipitacion: 0, codigoWmo: 2),
      ),
    );

    await _toca(tester, 'asistente-accion-outfit');
    // El camino corto no exige ocasión ni clima: solo la fecha.
    expect(
      find.byKey(const ValueKey<String>('asistente-fecha-calendario')),
      findsOneWidget,
    );
    // TASK-126: «Hoy» y «Sin fecha» primero, calendario debajo.
    final hoy = find.byKey(const ValueKey<String>('asistente-fecha-hoy'));
    final sinFecha = find.byKey(const ValueKey<String>('asistente-fecha-sin'));
    expect(hoy, findsOneWidget);
    expect(sinFecha, findsOneWidget);
    expect(tester.getTopLeft(hoy).dx, lessThan(tester.getTopLeft(sinFecha).dx));
    expect(
      tester
          .getTopLeft(
            find.byKey(const ValueKey<String>('asistente-fecha-calendario')),
          )
          .dy,
      greaterThan(tester.getTopLeft(hoy).dy),
    );
    expect(
      find.byKey(const ValueKey<String>('asistente-ocasion-playa')),
      findsNothing,
    );

    await _toca(tester, 'asistente-fecha-hoy');
    await _toca(tester, 'asistente-generar');

    expect(find.byType(AssistantOutfitResultScreen), findsOneWidget);
  });

  testWidgets('la burbuja solo aparece cuando el shell tiene armario', (
    tester,
  ) async {
    final semantica = tester.ensureSemantics();
    await tester.pumpWidget(_appShell());
    expect(find.byType(AssistantBubble), findsNothing);

    await tester.pumpWidget(_appShell(armario: _armario()));
    expect(find.byType(AssistantBubble), findsOneWidget);
    expect(find.bySemanticsLabel('Asistente de estilo'), findsOneWidget);
    // TASK-197: la burbuja usa la estrella Old Money, no el robot.
    expect(
      find.descendant(
        of: find.byType(AssistantBubble),
        matching: find.byIcon(Icons.auto_awesome),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.smart_toy_outlined), findsNothing);
    semantica.dispose();
  });

  testWidgets('el saludo muestra dos opciones y barra de mensajería', (
    tester,
  ) async {
    await tester.pumpWidget(_appShell(armario: _armario()));
    await _abrirChat(tester);

    expect(find.text(AssistantReplies.saludoInicial), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('asistente-accion-consejo')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('asistente-accion-outfit')),
      findsOneWidget,
    );
    expect(find.text('Quiero un outfit'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('asistente-entrada')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('asistente-enviar')),
      findsOneWidget,
    );
    final chip = find.byKey(const ValueKey<String>('asistente-accion-outfit'));
    expect(tester.getRect(chip).height, greaterThanOrEqualTo(48));
    // TASK-197: el avatar de la hoja también usa la estrella, no el robot.
    expect(find.byIcon(Icons.smart_toy_outlined), findsNothing);
    expect(find.byIcon(Icons.auto_awesome), findsWidgets);
    final semantica = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Generar outfit'), findsWidgets);
    semantica.dispose();
  });

  testWidgets('arrastrar la burbuja la mueve sin abrir el chat', (
    tester,
  ) async {
    await tester.pumpWidget(_appShell(armario: _armario()));
    final inicial = tester.getTopLeft(find.byType(AssistantBubble));
    expect(inicial.dx, lessThan(200));

    await tester.drag(find.byType(AssistantBubble), const Offset(120, 90));
    await tester.pumpAndSettle();

    final movida = tester.getTopLeft(find.byType(AssistantBubble));
    expect(movida.dx, greaterThan(inicial.dx));
    expect(movida.dy, greaterThan(inicial.dy));
    expect(find.byType(AssistantChatSheet), findsNothing);

    await tester.tap(find.byType(AssistantBubble));
    await tester.pumpAndSettle();
    expect(find.byType(AssistantChatSheet), findsOneWidget);
  });

  testWidgets('«Dame un consejo» responde con frases contextuales variadas', (
    tester,
  ) async {
    await _abrirChatDirecto(tester);

    await _toca(tester, 'asistente-accion-consejo');
    final primero = AssistantReplies.consejos[0];
    expect(find.text(primero), findsOneWidget);
    await _toca(tester, 'asistente-accion-consejo');
    final segundo = AssistantReplies.consejos[1];
    expect(find.text(segundo), findsOneWidget);
    expect(segundo, isNot(primero));
  });

  testWidgets('playa asimila la ocasión, da consejo y pregunta el clima', (
    tester,
  ) async {
    await _abrirChatDirecto(tester);

    await _toca(tester, 'asistente-accion-outfit');
    // El camino corto pide fecha; aquí se abre el flujo clásico.
    await tester.enterText(
      find.byKey(const ValueKey<String>('asistente-entrada')),
      'personalizar',
    );
    await _toca(tester, 'asistente-enviar');
    expect(find.textContaining(AssistantReplies.pregOcasion), findsWidgets);
    for (final clave in <String>[
      'asistente-ocasion-playa',
      'asistente-ocasion-formal',
      'asistente-ocasion-trabajo',
      'asistente-ocasion-deporte',
    ]) {
      expect(find.byKey(ValueKey<String>(clave)), findsOneWidget);
    }

    await _toca(tester, 'asistente-ocasion-playa');
    expect(find.textContaining(AssistantReplies.consejoPlaya), findsOneWidget);
    expect(find.textContaining(AssistantReplies.pregClima), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('asistente-usar-ubicacion')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('asistente-generar')),
      findsNothing,
    );
  });

  testWidgets('el botón de ubicación detecta el clima y continúa', (
    tester,
  ) async {
    final ubicacion = FakeLocation(
      const LocationResult(
        status: LocationStatus.autorizada,
        latitud: 1,
        longitud: 2,
      ),
    );
    final clima = FakeWeather(
      const WeatherReading(temperatura: 18, precipitacion: 0, codigoWmo: 2),
    );
    await _abrirChatDirecto(tester, ubicacion: ubicacion, clima: clima);
    await _toca(tester, 'asistente-accion-outfit');
    // El camino corto pide fecha; aquí se abre el flujo clásico.
    await tester.enterText(
      find.byKey(const ValueKey<String>('asistente-entrada')),
      'personalizar',
    );
    await _toca(tester, 'asistente-enviar');
    await _toca(tester, 'asistente-ocasion-playa');

    await _toca(tester, 'asistente-usar-ubicacion');
    expect(ubicacion.llamadas, 1);
    expect(clima.llamadas, 1);
    expect(
      find.textContaining('El clima en tu zona es Templado'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('asistente-accesorios-si')),
      findsOneWidget,
    );
  });

  testWidgets('si la ubicación falla se ofrecen las opciones manuales', (
    tester,
  ) async {
    await _abrirChatDirecto(
      tester,
      ubicacion: FakeLocation(
        const LocationResult(status: LocationStatus.denegada),
      ),
      clima: FakeWeather(null),
    );
    await _toca(tester, 'asistente-accion-outfit');
    // El camino corto pide fecha; aquí se abre el flujo clásico.
    await tester.enterText(
      find.byKey(const ValueKey<String>('asistente-entrada')),
      'personalizar',
    );
    await _toca(tester, 'asistente-enviar');
    await _toca(tester, 'asistente-ocasion-formal');

    await _toca(tester, 'asistente-usar-ubicacion');
    expect(find.text(AssistantReplies.sinUbicacion), findsOneWidget);
    for (final clave in <String>[
      'asistente-clima-soleado',
      'asistente-clima-calido',
      'asistente-clima-templado',
      'asistente-clima-frio',
      'asistente-clima-lluvioso',
    ]) {
      expect(find.byKey(ValueKey<String>(clave)), findsOneWidget);
    }
    await _toca(tester, 'asistente-clima-calido');
    expect(
      find.byKey(const ValueKey<String>('asistente-accesorios-si')),
      findsOneWidget,
    );
  });

  testWidgets(
    'accesorios con cantidad, calendario y cartera llegan al contexto',
    (tester) async {
      DateTime? inicialRecibida;
      await _abrirChatDirecto(
        tester,
        elegirFecha: (_, inicial) async {
          inicialRecibida = inicial;
          return DateTime(2026, 12, 24);
        },
      );
      await _hastaFecha(tester);

      await _toca(tester, 'asistente-fecha-calendario');
      expect(inicialRecibida, isNotNull);
      expect(find.textContaining('24/12/2026'), findsWidgets);
      await _toca(tester, 'asistente-cartera-si');
      await _toca(tester, 'asistente-maquillaje-no');

      final incompatible = find.byKey(
        const ValueKey<String>('asistente-calzado-tenis'),
      );
      expect(incompatible, findsOneWidget);
      await _toca(tester, 'asistente-calzado-tenis');
      expect(find.textContaining('no encaja con esta ocasión'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('asistente-chaqueta-si')),
        findsNothing,
      );

      await _toca(tester, 'asistente-calzado-mocasines');
      await _toca(tester, 'asistente-chaqueta-no');
      expect(
        find.byKey(const ValueKey<String>('asistente-generar')),
        findsOneWidget,
      );

      await _toca(tester, 'asistente-generar');
      final resultado = tester.widget<AssistantOutfitResultScreen>(
        find.byType(AssistantOutfitResultScreen),
      );
      final contexto = resultado.contexto;
      expect(contexto.ocasion, 'evento_formal');
      expect(contexto.incluirAccesorios, isTrue);
      expect(contexto.maxAccesorios, 2);
      expect(contexto.fecha, DateTime(2026, 12, 24));
      expect(contexto.incluirCartera, isTrue);
      expect(contexto.incluirMaquillaje, isFalse);
      expect(contexto.tipoCalzado, 'mocasines');
      expect(contexto.incluirChaqueta, isFalse);
    },
  );

  testWidgets('«Hoy» fija la fecha civil local sin calendario', (tester) async {
    await _abrirChatDirecto(tester);
    await _hastaFecha(tester);
    await _toca(tester, 'asistente-fecha-hoy');

    await _toca(tester, 'asistente-cartera-no');
    await _toca(tester, 'asistente-maquillaje-no');
    await _toca(tester, 'asistente-calzado-cualquiera');
    await _toca(tester, 'asistente-chaqueta-auto');
    await _toca(tester, 'asistente-generar');

    final resultado = tester.widget<AssistantOutfitResultScreen>(
      find.byType(AssistantOutfitResultScreen),
    );
    final hoy = DateTime.now();
    expect(resultado.contexto.fecha, DateTime(hoy.year, hoy.month, hoy.day));
    expect(resultado.contexto.incluirChaqueta, isNull);
    // TASK-126: el encabezado no repite criterios ni el calzado por defecto.
    expect(find.text('Tu outfit'), findsOneWidget);
    expect(find.textContaining('Calzado: Cualquiera'), findsNothing);
  });

  testWidgets('maquillaje con productos reales usa nombres del inventario M5', (
    tester,
  ) async {
    await _abrirChatDirecto(
      tester,
      elegirFecha: (_, _) async => DateTime(2026, 12, 24),
      productos: () async => <MakeupProduct>[
        MakeupProduct(id: 'ma-1', nombre: 'Labial rosa', categoria: 'labial'),
        MakeupProduct(
          id: 'ma-2',
          nombre: 'Sombras doradas',
          categoria: 'sombras',
        ),
      ],
    );
    await _hastaFecha(tester);
    await _toca(tester, 'asistente-fecha-calendario');
    await _toca(tester, 'asistente-cartera-no');
    await _toca(tester, 'asistente-maquillaje-si');
    expect(
      find.byKey(const ValueKey<String>('asistente-maquillaje-productos')),
      findsOneWidget,
    );
    await _toca(tester, 'asistente-maquillaje-productos');

    expect(find.textContaining('Labial rosa'), findsOneWidget);
    expect(find.textContaining('Sombras doradas'), findsOneWidget);
    await _toca(tester, 'asistente-calzado-mocasines');
    await _toca(tester, 'asistente-chaqueta-auto');
    await _toca(tester, 'asistente-generar');
    final resultado = tester.widget<AssistantOutfitResultScreen>(
      find.byType(AssistantOutfitResultScreen),
    );
    expect(resultado.contexto.usarMaquillajePropio, isTrue);
    expect(resultado.contexto.incluirMaquillaje, isTrue);
  });

  testWidgets('sin productos M5 responde con honestidad', (tester) async {
    await _abrirChatDirecto(tester);
    await _hastaFecha(tester);
    await _toca(tester, 'asistente-fecha-hoy');
    await _toca(tester, 'asistente-cartera-no');
    await _toca(tester, 'asistente-maquillaje-si');
    await _toca(tester, 'asistente-maquillaje-productos');

    expect(
      find.textContaining(AssistantReplies.sinProductosMaquillaje),
      findsOneWidget,
    );
    await _toca(tester, 'asistente-calzado-mocasines');
    await _toca(tester, 'asistente-chaqueta-auto');
    await _toca(tester, 'asistente-generar');
    final resultado = tester.widget<AssistantOutfitResultScreen>(
      find.byType(AssistantOutfitResultScreen),
    );
    expect(resultado.contexto.usarMaquillajePropio, isFalse);
  });

  testWidgets(
    'el resultado usa flat-lay con fotos reales y conserva acciones',
    (tester) async {
      final armario = await _armarioConPrendas();
      await _abrirChatDirecto(tester, armario: armario);
      await _toca(tester, 'asistente-accion-outfit');
      // El camino corto pide fecha; aquí se abre el flujo clásico.
      await tester.enterText(
        find.byKey(const ValueKey<String>('asistente-entrada')),
        'personalizar',
      );
      await _toca(tester, 'asistente-enviar');
      await _toca(tester, 'asistente-ocasion-formal');
      await _toca(tester, 'asistente-clima-templado');
      await _toca(tester, 'asistente-accesorios-si');
      await _toca(tester, 'asistente-accesorios-2');
      await _toca(tester, 'asistente-fecha-hoy');
      await _toca(tester, 'asistente-cartera-si');
      await _toca(tester, 'asistente-maquillaje-no');
      await _toca(tester, 'asistente-calzado-mocasines');
      await _toca(tester, 'asistente-chaqueta-auto');
      await _toca(tester, 'asistente-generar');

      expect(find.byType(AssistantFlatLay), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('asistente-flatlay-superior-0')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('asistente-flatlay-inferior-0')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('asistente-flatlay-calzado-0')),
        findsOneWidget,
      );
      // Lienzo blanco limpio: sin marco alrededor de las piezas.
      final lienzo = tester.widget<Container>(
        find.byKey(const ValueKey<String>('asistente-flatlay')),
      );
      expect(lienzo.decoration, isNull);
      expect(lienzo.color, Colors.white);
      final superior = tester.getRect(
        find.byKey(const ValueKey<String>('asistente-flatlay-superior-0')),
      );
      final inferior = tester.getRect(
        find.byKey(const ValueKey<String>('asistente-flatlay-inferior-0')),
      );
      final cartera = tester.getRect(
        find.byKey(const ValueKey<String>('asistente-flatlay-cartera-0')),
      );
      // Cuadrícula uniforme: todas las celdas tienen el mismo tamaño.
      expect(superior.size, cartera.size);
      expect(superior.top, lessThan(inferior.top));
      // TASK-165: solo quedan «Otra propuesta» y «Guardar outfit», con el
      // mismo tamaño; las acciones retiradas ya no existen.
      final propuesta = tester.getSize(
        find.byKey(const ValueKey<String>('asistente-otra-propuesta')),
      );
      final guardar = tester.getSize(
        find.byKey(const ValueKey<String>('asistente-guardar')),
      );
      expect(propuesta, guardar);
      for (final clave in <String>[
        'asistente-me-gusta',
        'asistente-otra-opcion',
        'asistente-cambiar-prenda',
        'asistente-combinar-conservando',
      ]) {
        expect(
          find.byKey(ValueKey<String>(clave)),
          findsNothing,
          reason: clave,
        );
      }
    },
  );

  testWidgets(
    'sin «Cambiar prenda»: «Otra propuesta» regenera la combinación',
    (tester) async {
      final armario = await _armarioConPrendas();
      await _abrirChatDirecto(tester, armario: armario);
      await _toca(tester, 'asistente-accion-outfit');
      // El camino corto pide fecha; aquí se abre el flujo clásico.
      await tester.enterText(
        find.byKey(const ValueKey<String>('asistente-entrada')),
        'personalizar',
      );
      await _toca(tester, 'asistente-enviar');
      await _toca(tester, 'asistente-ocasion-formal');
      await _toca(tester, 'asistente-clima-templado');
      await _toca(tester, 'asistente-accesorios-no');
      await _toca(tester, 'asistente-fecha-hoy');
      await _toca(tester, 'asistente-cartera-no');
      await _toca(tester, 'asistente-maquillaje-no');
      await _toca(tester, 'asistente-calzado-cualquiera');
      await _toca(tester, 'asistente-chaqueta-auto');
      await _toca(tester, 'asistente-generar');

      final antesFlat = tester
          .widget<AssistantFlatLay>(find.byType(AssistantFlatLay))
          .piezas;
      final antesFirma = antesFlat
          .map((pieza) => '${pieza.rol.name}:${pieza.fotoUrl}')
          .join('|');

      // TASK-165: «Cambiar prenda» ya no existe; «Otra propuesta» es la única
      // forma de regenerar y debe producir una combinación distinta.
      expect(
        find.byKey(const ValueKey<String>('asistente-cambiar-prenda')),
        findsNothing,
      );
      await _toca(tester, 'asistente-otra-propuesta');
      expect(find.text('Regenerar outfit'), findsOneWidget);
      final despuesFirma = tester
          .widget<AssistantFlatLay>(find.byType(AssistantFlatLay))
          .piezas
          .map((pieza) => '${pieza.rol.name}:${pieza.fotoUrl}')
          .join('|');
      expect(despuesFirma, isNot(antesFirma));
    },
  );

  testWidgets('la propuesta no ofrece flechas de cambio por pieza', (
    tester,
  ) async {
    final armario = await _armarioConPrendas();
    await _abrirChatDirecto(tester, armario: armario);
    await _toca(tester, 'asistente-accion-outfit');
    // El camino corto pide fecha; aquí se abre el flujo clásico.
    await tester.enterText(
      find.byKey(const ValueKey<String>('asistente-entrada')),
      'personalizar',
    );
    await _toca(tester, 'asistente-enviar');
    await _toca(tester, 'asistente-ocasion-formal');
    await _toca(tester, 'asistente-clima-templado');
    await _toca(tester, 'asistente-accesorios-no');
    await _toca(tester, 'asistente-fecha-hoy');
    await _toca(tester, 'asistente-cartera-no');
    await _toca(tester, 'asistente-maquillaje-no');
    await _toca(tester, 'asistente-calzado-cualquiera');
    await _toca(tester, 'asistente-chaqueta-auto');
    await _toca(tester, 'asistente-generar');

    // TASK-165: sin cambio de pieza en la pantalla.
    expect(
      find.byKey(const ValueKey<String>('asistente-cambiar-prenda')),
      findsNothing,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key as ValueKey<String>).value.startsWith('cambiar-pieza-'),
      ),
      findsNothing,
    );
  });

  testWidgets('el resultado no tiene barra de mensajería', (tester) async {
    final armario = await _armarioConPrendas();
    await _abrirChatDirecto(tester, armario: armario);
    await _toca(tester, 'asistente-accion-outfit');
    // El camino corto pide fecha; aquí se abre el flujo clásico.
    await tester.enterText(
      find.byKey(const ValueKey<String>('asistente-entrada')),
      'personalizar',
    );
    await _toca(tester, 'asistente-enviar');
    await _toca(tester, 'asistente-ocasion-formal');
    await _toca(tester, 'asistente-clima-templado');
    await _toca(tester, 'asistente-accesorios-no');
    await _toca(tester, 'asistente-fecha-hoy');
    await _toca(tester, 'asistente-cartera-no');
    await _toca(tester, 'asistente-maquillaje-no');
    await _toca(tester, 'asistente-calzado-cualquiera');
    await _toca(tester, 'asistente-chaqueta-auto');
    await _toca(tester, 'asistente-generar');

    // La vista del outfit es solo visualización: no se puede escribir ahí.
    expect(find.byType(AssistantOutfitResultScreen), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('asistente-resultado-mensaje')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('asistente-resultado-enviar')),
      findsNothing,
    );
  });

  testWidgets('la barra del chat acepta texto escrito', (tester) async {
    await _abrirChatDirecto(tester);
    await tester.enterText(
      find.byKey(const ValueKey<String>('asistente-entrada')),
      'hola',
    );
    await _toca(tester, 'asistente-enviar');
    expect(find.text('hola'), findsOneWidget);
    expect(find.text(AssistantReplies.saludos[0]), findsOneWidget);
  });

  testWidgets('la prenda principal no se puede cambiar y se avisa', (
    tester,
  ) async {
    final armario = await _armarioConPrendas();
    final contexto = OutfitContext(
      uid: _uid,
      ocasion: 'evento_formal',
      clima: 'templado',
      anclaId: 'sup-1',
      prendasElegibles: armario.garments,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: AssistantOutfitResultScreen(contexto: contexto),
      ),
    );
    await tester.pumpAndSettle();

    // TASK-165: sin «Cambiar prenda» no hay forma de sustituir el ancla.
    expect(
      find.byKey(const ValueKey<String>('asistente-cambiar-prenda')),
      findsNothing,
    );
    String? fotoSuperior() => tester
        .widget<AssistantFlatLay>(find.byType(AssistantFlatLay))
        .piezas
        .firstWhere((pieza) => pieza.rol == RolPrenda.superior)
        .fotoUrl;
    final antes = fotoSuperior();
    await _toca(tester, 'asistente-otra-propuesta');
    expect(fotoSuperior(), antes, reason: 'el ancla se respeta al regenerar');
  });

  testWidgets('guardar vuelve al chat, conserva mensajes y ofrece cierre', (
    tester,
  ) async {
    final armario = await _armarioConPrendas();
    final guardados = _FakeGuardados();
    await _abrirChatDirecto(
      tester,
      armario: armario,
      guardado: OutfitSaveController(service: guardados, uid: _uid),
    );
    await _toca(tester, 'asistente-accion-outfit');
    // El camino corto pide fecha; aquí se abre el flujo clásico.
    await tester.enterText(
      find.byKey(const ValueKey<String>('asistente-entrada')),
      'personalizar',
    );
    await _toca(tester, 'asistente-enviar');
    await _toca(tester, 'asistente-ocasion-formal');
    await _toca(tester, 'asistente-clima-templado');
    await _toca(tester, 'asistente-accesorios-no');
    await _toca(tester, 'asistente-fecha-hoy');
    await _toca(tester, 'asistente-cartera-no');
    await _toca(tester, 'asistente-maquillaje-no');
    await _toca(tester, 'asistente-calzado-cualquiera');
    await _toca(tester, 'asistente-chaqueta-auto');
    await _toca(tester, 'asistente-generar');

    await _toca(tester, 'asistente-guardar');
    expect(guardados.guardados, 1);
    expect(find.byType(AssistantOutfitResultScreen), findsNothing);
    expect(find.text(AssistantReplies.guardado), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('asistente-accion-fin')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('asistente-accion-mas')),
      findsOneWidget,
    );
    // El chat no se borra: al volver al inicio de la lista está el saludo.
    final control = tester
        .widget<Scrollable>(find.byType(Scrollable).first)
        .controller!;
    control.jumpTo(0);
    await tester.pumpAndSettle();
    expect(find.text(AssistantReplies.saludoInicial), findsOneWidget);
    control.jumpTo(control.position.maxScrollExtent);
    await tester.pumpAndSettle();

    await _toca(tester, 'asistente-accion-fin');
    // La despedida rota entre variantes: se acepta cualquiera del catálogo.
    expect(
      AssistantReplies.despedidas.any((texto) => tester.any(find.text(texto))),
      isTrue,
    );
    expect(
      find.byKey(const ValueKey<String>('asistente-accion-outfit')),
      findsOneWidget,
    );
  });

  testWidgets('«Generar más outfits» reinicia el saludo del flujo', (
    tester,
  ) async {
    final armario = await _armarioConPrendas();
    await _abrirChatDirecto(
      tester,
      armario: armario,
      guardado: OutfitSaveController(service: _FakeGuardados(), uid: _uid),
    );
    await _toca(tester, 'asistente-accion-outfit');
    // El camino corto pide fecha; aquí se abre el flujo clásico.
    await tester.enterText(
      find.byKey(const ValueKey<String>('asistente-entrada')),
      'personalizar',
    );
    await _toca(tester, 'asistente-enviar');
    await _toca(tester, 'asistente-ocasion-formal');
    await _toca(tester, 'asistente-clima-templado');
    await _toca(tester, 'asistente-accesorios-no');
    await _toca(tester, 'asistente-fecha-hoy');
    await _toca(tester, 'asistente-cartera-no');
    await _toca(tester, 'asistente-maquillaje-no');
    await _toca(tester, 'asistente-calzado-cualquiera');
    await _toca(tester, 'asistente-chaqueta-auto');
    await _toca(tester, 'asistente-generar');
    await _toca(tester, 'asistente-guardar');
    await _toca(tester, 'asistente-accion-mas');

    expect(find.text(AssistantReplies.reinicio), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('asistente-accion-outfit')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('asistente-accion-consejo')),
      findsOneWidget,
    );
  });

  testWidgets('cerrar el chat libera su OutfitGenerationViewModel', (
    tester,
  ) async {
    final armario = _TrackingWardrobe();
    await tester.pumpWidget(_appShell(armario: armario));
    await _abrirChat(tester);
    expect(armario.removioListener, isFalse);

    await _toca(tester, 'asistente-cerrar');
    expect(find.byType(AssistantChatSheet), findsNothing);
    expect(armario.removioListener, isTrue);
  });

  testWidgets('la hoja recibe el ancla y la conserva en el contexto', (
    tester,
  ) async {
    final armario = await _armarioConPrendas();
    final ancla = armario.garments.firstWhere((p) => p.id == 'sup-1');
    await _abrirChatDirecto(tester, armario: armario, ancla: ancla);

    await _toca(tester, 'asistente-accion-outfit');
    await tester.enterText(
      find.byKey(const ValueKey<String>('asistente-entrada')),
      'personalizar',
    );
    await _toca(tester, 'asistente-enviar');
    await _toca(tester, 'asistente-ocasion-formal');
    await _toca(tester, 'asistente-clima-templado');
    await _toca(tester, 'asistente-accesorios-no');
    await _toca(tester, 'asistente-fecha-hoy');
    await _toca(tester, 'asistente-cartera-no');
    await _toca(tester, 'asistente-maquillaje-no');
    await _toca(tester, 'asistente-calzado-cualquiera');
    await _toca(tester, 'asistente-chaqueta-auto');
    await _toca(tester, 'asistente-generar');

    final resultado = tester.widget<AssistantOutfitResultScreen>(
      find.byType(AssistantOutfitResultScreen),
    );
    expect(resultado.contexto.anclaId, 'sup-1');
  });

  testWidgets('no muestra corazón ni dislike en la propuesta', (tester) async {
    final armario = await _armarioConPrendas();
    final contexto = OutfitContext(
      uid: _uid,
      ocasion: 'evento_formal',
      clima: 'templado',
      prendasElegibles: armario.garments,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: AssistantOutfitResultScreen(contexto: contexto),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('asistente-propuesta-0')),
      findsOneWidget,
    );
    // TASK-165: corazón y dislike se retiraron de la pantalla.
    expect(find.byKey(const ValueKey('asistente-me-gusta')), findsNothing);
    expect(find.byKey(const ValueKey('asistente-otra-opcion')), findsNothing);
    expect(find.byIcon(Icons.thumb_down_alt_outlined), findsNothing);
  });

  testWidgets('la propuesta de accesorios no ofrece cambio de pieza', (
    tester,
  ) async {
    final prendas = <Garment>[
      prendaCategoria('sup-1', categoria: 'blusas-tops'),
      prendaCategoria('inf-1', categoria: 'pantalones'),
      prendaCategoria('sh-1', categoria: 'calzado', subcategoria: 'mocasines'),
      prendaCategoria('acc-v', categoria: 'accesorios', subcategoria: 'vincha'),
      prendaCategoria('acc-l', categoria: 'accesorios', subcategoria: 'lazo'),
      prendaCategoria('acc-r', categoria: 'accesorios', subcategoria: 'reloj'),
      prendaCategoria('acc-c', categoria: 'accesorios', subcategoria: 'cadena'),
    ];
    final contexto = OutfitContext(
      uid: _uid,
      ocasion: 'evento_formal',
      clima: 'templado',
      prendasElegibles: prendas,
      accesoriosElegibles: prendas
          .where((p) => p.categoria == 'accesorios')
          .toList(),
      incluirAccesorios: true,
      maxAccesorios: 1,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: AssistantOutfitResultScreen(contexto: contexto),
      ),
    );
    await tester.pumpAndSettle();

    // TASK-165: sin cambio de pieza desde esta pantalla.
    expect(
      find.byKey(const ValueKey<String>('asistente-cambiar-prenda')),
      findsNothing,
    );
  });

  testWidgets('sin lista de cambio: las acciones retiradas no aparecen', (
    tester,
  ) async {
    final prendas = <Garment>[
      prendaCategoria('ves-1', categoria: 'vestidos'),
      prendaCategoria('ves-2', categoria: 'vestidos'),
      prendaCategoria('sh-1', categoria: 'calzado', subcategoria: 'mocasines'),
    ];
    final contexto = OutfitContext(uid: _uid, prendasElegibles: prendas);
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: AssistantOutfitResultScreen(
          contexto: contexto,
          engine: const _MotorConVestido(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // TASK-165: la lista de cambio se retiró junto con su botón.
    expect(
      find.byKey(const ValueKey<String>('asistente-cambiar-prenda')),
      findsNothing,
    );
    expect(find.text('Usar'), findsNothing);
  });

  testWidgets('«Otra propuesta» regenera el outfit completo y avisa', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: AssistantOutfitResultScreen(
          contexto: _contextoConInventarioAmplio(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final antes = _firmaFlatLay(tester);

    await _toca(tester, 'asistente-otra-propuesta');

    expect(find.text('Regenerar outfit'), findsOneWidget);
    expect(_firmaFlatLay(tester), isNot(antes));
  });

  testWidgets('«Otra propuesta» se puede repetir y cada uso cambia', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: AssistantOutfitResultScreen(
          contexto: _contextoConInventarioAmplio(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final primera = _firmaFlatLay(tester);
    await _toca(tester, 'asistente-otra-propuesta');
    final segunda = _firmaFlatLay(tester);
    expect(segunda, isNot(primera), reason: 'cada uso ofrece algo nuevo');
    expect(find.text('Regenerar outfit'), findsOneWidget);

    await _toca(tester, 'asistente-otra-propuesta');
    expect(_firmaFlatLay(tester), isNot(segunda));
  });

  // --- TASK-204: rechazo de la prenda ancla --------------------------------

  testWidgets('con ancla, un rechazo la retira y abre un outfit nuevo', (
    tester,
  ) async {
    final armario = await _armarioConPrendas();
    final ancla = armario.garments.firstWhere((p) => p.id == 'sup-1');
    await _abrirChatDirecto(
      tester,
      armario: armario,
      ancla: ancla,
      ubicacion: FakeLocation(
        const LocationResult(
          status: LocationStatus.autorizada,
          latitud: 1,
          longitud: 2,
        ),
      ),
      clima: FakeWeather(
        const WeatherReading(temperatura: 18, precipitacion: 0, codigoWmo: 2),
      ),
    );

    await tester.enterText(
      find.byKey(const ValueKey<String>('asistente-entrada')),
      'No me gusta, quítala',
    );
    await _toca(tester, 'asistente-enviar');
    await tester.pumpAndSettle();

    expect(find.byType(AssistantOutfitResultScreen), findsOneWidget);
    final resultado = tester.widget<AssistantOutfitResultScreen>(
      find.byType(AssistantOutfitResultScreen),
    );
    expect(resultado.contexto.anclaId, isNull);

    // La confirmación es honesta y se ve al volver del resultado.
    Navigator.of(tester.element(find.byType(AssistantOutfitResultScreen)))
        .pop();
    await tester.pumpAndSettle();
    expect(find.textContaining('Retiré «Blusa blanca»'), findsOneWidget);
    expect(
      find.textContaining(AssistantReplies.otroOutfitListo),
      findsOneWidget,
    );
  });

  testWidgets('con ancla, «quita la chaqueta» excluye esa prenda', (
    tester,
  ) async {
    final prendas = <Garment>[
      prendaCategoria(
        'sup-1',
        categoria: 'blusas-tops',
      ).copyWith(nombreEtiqueta: 'Blusa blanca'),
      prendaCategoria(
        'inf-1',
        categoria: 'pantalones',
      ).copyWith(nombreEtiqueta: 'Pantalón negro'),
      prendaCategoria('sh-1', categoria: 'calzado', subcategoria: 'mocasines'),
      prendaCategoria(
        'ch-1',
        categoria: 'chaquetas',
      ).copyWith(nombreEtiqueta: 'Chaqueta denim'),
    ];
    final armario = WardrobeViewModel(
      garmentService: _FakeGarmentServiceConPrendas(prendas),
      uid: _uid,
    );
    await armario.load();
    final ancla = armario.garments.firstWhere((p) => p.id == 'sup-1');
    await _abrirChatDirecto(
      tester,
      armario: armario,
      ancla: ancla,
      ubicacion: FakeLocation(
        const LocationResult(
          status: LocationStatus.autorizada,
          latitud: 1,
          longitud: 2,
        ),
      ),
      clima: FakeWeather(
        const WeatherReading(temperatura: 18, precipitacion: 0, codigoWmo: 2),
      ),
    );

    await tester.enterText(
      find.byKey(const ValueKey<String>('asistente-entrada')),
      'quita la chaqueta por favor',
    );
    await _toca(tester, 'asistente-enviar');
    await tester.pumpAndSettle();

    expect(find.byType(AssistantOutfitResultScreen), findsOneWidget);
    final resultado = tester.widget<AssistantOutfitResultScreen>(
      find.byType(AssistantOutfitResultScreen),
    );
    expect(resultado.contexto.incluirChaqueta, isFalse);
    expect(
      resultado.contexto.prendasElegibles.any((p) => p.id == 'ch-1'),
      isFalse,
    );
    // La prenda que no se rechazó sigue fija.
    expect(resultado.contexto.anclaId, 'sup-1');
  });

  testWidgets('sin ancla, «otro outfit» sigue el flujo normal', (tester) async {
    await _abrirChatDirecto(tester);
    await tester.enterText(
      find.byKey(const ValueKey<String>('asistente-entrada')),
      'otro outfit',
    );
    await _toca(tester, 'asistente-enviar');

    expect(find.byType(AssistantOutfitResultScreen), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('asistente-fecha-hoy')),
      findsOneWidget,
    );
  });
}

OutfitContext _contextoConInventarioAmplio() => OutfitContext(
  uid: _uid,
  ocasion: 'evento_formal',
  clima: 'templado',
  prendasElegibles: <Garment>[
    prendaMotor('sup-1', categoria: 'blusas-tops'),
    prendaMotor('sup-2', categoria: 'blusas-tops'),
    prendaMotor('sup-3', categoria: 'blusas-tops'),
    prendaMotor('inf-1', categoria: 'pantalones'),
    prendaMotor('inf-2', categoria: 'pantalones'),
    prendaMotor('inf-3', categoria: 'pantalones'),
    prendaMotor('sh-1', categoria: 'calzado', subcategoria: 'mocasines'),
    prendaMotor('sh-2', categoria: 'calzado', subcategoria: 'tenis'),
    prendaMotor('sh-3', categoria: 'calzado', subcategoria: 'botas'),
  ],
);

String _firmaFlatLay(WidgetTester tester) => tester
    .widget<AssistantFlatLay>(find.byType(AssistantFlatLay))
    .piezas
    .map(
      (pieza) =>
          '${pieza.rol.name}:${pieza.posicion}:${pieza.fotoUrl ?? pieza.etiqueta}',
    )
    .join('|');
