import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/services/profile_service.dart';
import 'package:stylemate/features/assistant/widgets/assistant_flat_lay.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/views/history_dialogs.dart'
    show FechaPicker;
import 'package:stylemate/features/home/data/home_look_cache.dart';
import 'package:stylemate/features/home/view_models/home_view_model.dart';
import 'package:stylemate/features/home/views/home_screen.dart';
import 'package:stylemate/features/outfit/data/generate_outfit_service.dart';
import 'package:stylemate/features/outfit/data/location_provider.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/data/weather_service.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/session/data/session_repository.dart';
import 'package:stylemate/features/session/models/session_status.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

import '../../history/support/fake_history_service.dart';
import '../../outfit/support/fake_garment_service.dart';
import '../../outfit/support/fake_saved_outfit_service.dart';
import '../../outfit/support/fakes_clima.dart';

/// Día fijo de las pruebas para que el saludo y la caché sean deterministas.
DateTime _dia(int hora) => DateTime(2026, 12, 10, hora);

Reloj _reloj(int hora) =>
    () => _dia(hora);

Garment _prenda(
  String id, {
  bool activa = true,
  String disponibilidad = Disponibilidad.disponible,
  String? foto,
}) => Garment(
  id: id,
  photoPath: 'u-1/$id.jpg',
  categoria: 'blusas-tops',
  nombreEtiqueta: 'Prenda $id',
  createdAt: DateTime(2026),
  activa: activa,
  disponibilidad: disponibilidad,
  photoUrl: foto,
);

List<Garment> _inventarioBase() => <Garment>[
  _prenda('g-top'),
  _prenda('g-pant'),
  _prenda('g-shoes'),
  _prenda('g-extra', disponibilidad: Disponibilidad.lavanderia),
];

Future<WardrobeViewModel> _armarioCargado(List<Garment> prendas) async {
  final vm = WardrobeViewModel(
    garmentService: FakeOutfitGarmentService(prendas),
    uid: 'u-1',
  );
  await vm.load();
  return vm;
}

/// Puerto del estilista controlado: cinco propuestas con IDs reales.
class _FakeGeneratePort implements GenerateOutfitPort {
  int veces = 0;
  bool falla = false;

  @override
  Future<GenerateOutfitRespuesta> generar({
    String? clima,
    List<String> estilo = const <String>[],
    Set<String> excluirFirmas = const <String>{},
  }) async {
    veces++;
    if (falla) {
      throw const GenerateOutfitNoConfigurado();
    }
    return GenerateOutfitRespuesta(
      propuestas: <GenerateOutfitPropuesta>[
        for (var i = 0; i < 5; i++)
          GenerateOutfitPropuesta(
            id: 'propuesta-$veces-$i',
            prendas: <GenerateOutfitPrenda>[
              GenerateOutfitPrenda(garmentId: 'g-top', rol: 'superior'),
              GenerateOutfitPrenda(garmentId: 'g-pant', rol: 'inferior'),
              GenerateOutfitPrenda(garmentId: 'g-shoes', rol: 'calzado'),
            ],
            explicacion: 'Razón ${i + 1} del lote $veces',
          ),
      ],
    );
  }
}

OutfitGenerationViewModel _generacion(
  WardrobeViewModel armario,
  _FakeGeneratePort port, {
  FakeLocation? ubicacion,
  FakeWeather? clima,
}) => OutfitGenerationViewModel(
  uid: armario.uid,
  wardrobe: armario,
  generateService: port,
  locationProvider:
      ubicacion ??
      FakeLocation(const LocationResult(status: LocationStatus.denegada)),
  weatherFetcher: clima ?? FakeWeather(null),
);

class _FakeSessionRepository implements SessionRepository {
  _FakeSessionRepository({this.currentProfile});

  @override
  SessionStatus initialStatus = SessionStatus.authenticated;

  @override
  ProfileData? currentProfile;

  final StreamController<SessionStatus> _controller =
      StreamController<SessionStatus>.broadcast(sync: true);

  @override
  Stream<SessionStatus> get statusChanges => _controller.stream;

  @override
  Future<void> signOut() async =>
      _controller.add(SessionStatus.unauthenticated);
}

class _FakeProfileService implements ProfileService {
  _FakeProfileService(this.nombre);

  final String? nombre;

  @override
  Future<ProfileRow> fetchOwn(String userId) async =>
      ProfileRow(nombre: nombre);

  @override
  Future<void> updatePreferences(
    String userId, {
    required String? nombre,
    required List<String> estilos,
    required List<String> colores,
    required String? tono,
    int? repeticionUmbralDias,
  }) async {}

  @override
  Future<int> fetchRepeticionUmbral(String userId) async => 7;

  @override
  Future<int?> fetchRepeticionUmbralPersistido(String userId) async =>
      await fetchRepeticionUmbral(userId);

  @override
  Future<bool> updateRepeticionUmbral(String userId, int dias) async => false;
}

Future<ProfileViewModel> _perfil(String? nombre) async {
  final vm = ProfileViewModel(
    sessionRepository: _FakeSessionRepository(
      currentProfile: ProfileData(
        userId: 'u-1',
        email: 'ana@ejemplo.test',
        nombre: nombre,
      ),
    ),
    profileService: _FakeProfileService(nombre),
  );
  await vm.load();
  return vm;
}

Future<void> _pumpHome(
  WidgetTester tester, {
  required WardrobeViewModel armario,
  required OutfitGenerationViewModel generacion,
  ProfileViewModel? perfil,
  HistorialViewModel? historial,
  SavedOutfitService? guardados,
  Reloj? reloj,
  FechaPicker? selectorFecha,
  VoidCallback? onOpenAssistant,
  TextScaler? textScaler,
  Size? tamano,
  Key? key,
}) async {
  if (tamano != null) {
    tester.view.physicalSize = tamano;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      builder: textScaler == null
          ? null
          : (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: textScaler),
              child: child!,
            ),
      home: Scaffold(
        body: HomeScreen(
          key: key,
          wardrobe: armario,
          profile: perfil,
          historial: historial,
          savedOutfits: guardados,
          outfitGeneration: generacion,
          reloj: reloj ?? _reloj(9),
          selectorFecha: selectorFecha,
          onOpenAssistant: onOpenAssistant,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

SavedOutfit _outfitGuardado() => SavedOutfit(
  id: 'outfit-1',
  fechaSeleccionada: null,
  criterios: const <String, Object?>{},
  sugerencias: const <String, Object?>{},
  createdAt: DateTime(2026, 12, 10),
  items: const <ItemGuardado>[
    ItemGuardado(garmentId: 'g-top', rol: 'superior'),
    ItemGuardado(garmentId: 'g-pant', rol: 'inferior'),
    ItemGuardado(garmentId: 'g-shoes', rol: 'calzado'),
  ],
);

Future<DateTime?> _selectorFijo({
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) async => DateTime(2026, 12, 12);

/// Confirma el diálogo real de fecha de planificación usando el selector
/// inyectado para elegir el 12 de diciembre de 2026.
Future<void> _confirmarFechaPlan(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const ValueKey<String>('dialogo-fecha-plan-elegir')),
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find.byKey(const ValueKey<String>('dialogo-fecha-plan-confirmar')),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('el saludo usa la hora local y el nombre real del perfil', (
    tester,
  ) async {
    final armario = await _armarioCargado(<Garment>[]);
    final port = _FakeGeneratePort();
    final generacion = _generacion(armario, port);
    addTearDown(generacion.dispose);
    final perfil = await _perfil('Ana');

    Future<void> comprobar(int hora, String esperado) async {
      await _pumpHome(
        tester,
        key: ValueKey<int>(hora),
        armario: armario,
        generacion: generacion,
        perfil: perfil,
        reloj: _reloj(hora),
      );
      expect(find.text('$esperado, Ana'), findsOneWidget);
    }

    await comprobar(8, 'Buenos días');
    await comprobar(15, 'Buenas tardes');
    await comprobar(21, 'Buenas noches');
  });

  testWidgets('el encabezado usa el logo oficial de 84, no el monograma «SM»', (
    tester,
  ) async {
    final armario = await _armarioCargado(<Garment>[]);
    final port = _FakeGeneratePort();
    final generacion = _generacion(armario, port);
    addTearDown(generacion.dispose);
    final perfil = await _perfil('Ana');

    await _pumpHome(
      tester,
      armario: armario,
      generacion: generacion,
      perfil: perfil,
    );

    // TASK-200: mismo logo oficial y ancho común en Inicio, Armario y Perfil.
    expect(find.text('SM'), findsNothing);
    final logo = tester.widget<StyleMateLogo>(find.byType(StyleMateLogo));
    expect(logo.width, 84);
    // El saludo real sigue presente junto al logo.
    expect(find.text('Buenos días, Ana'), findsOneWidget);
  });

  testWidgets('sin perfil se muestra «Sin nombre», nunca un nombre inventado', (
    tester,
  ) async {
    final armario = await _armarioCargado(<Garment>[]);
    final port = _FakeGeneratePort();
    final generacion = _generacion(armario, port);
    addTearDown(generacion.dispose);

    await _pumpHome(tester, armario: armario, generacion: generacion);

    expect(find.textContaining('Sin nombre'), findsOneWidget);
  });

  testWidgets('el look usa prendas reales y el anillo cuenta disponibles', (
    tester,
  ) async {
    final armario = await _armarioCargado(_inventarioBase());
    final port = _FakeGeneratePort();
    final generacion = _generacion(armario, port);
    addTearDown(generacion.dispose);

    await _pumpHome(tester, armario: armario, generacion: generacion);

    expect(port.veces, 1);
    expect(find.byType(AssistantFlatLay), findsOneWidget);
    expect(find.text('Razón 1 del lote 1'), findsOneWidget);
    expect(find.text('Todo disponible'), findsOneWidget);
    // 3 prendas disponibles (la cuarta está en lavandería) de 4 activas.
    expect(find.text('3 / 4'), findsOneWidget);
    // Sin consulta de clima no hay grados que mostrar.
    expect(find.textContaining('°C'), findsNothing);
  });

  testWidgets('el look se restaura del caché el mismo día sin llamar a la IA', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      HomeLookCache.clavePara('u-1'): jsonEncode(
        const HomeLookCacheEntry(
          uid: 'u-1',
          fecha: '2026-12-10',
          piezas: <HomeLookCachePiece>[
            HomeLookCachePiece(garmentId: 'g-top', rol: 'superior'),
            HomeLookCachePiece(garmentId: 'g-pant', rol: 'inferior'),
            HomeLookCachePiece(garmentId: 'g-shoes', rol: 'calzado'),
          ],
          explicacion: 'Look guardado de hoy',
        ).toJson(),
      ),
    });
    final armario = await _armarioCargado(_inventarioBase());
    final port = _FakeGeneratePort();
    final generacion = _generacion(armario, port);
    addTearDown(generacion.dispose);

    await _pumpHome(tester, armario: armario, generacion: generacion);

    expect(port.veces, 0);
    expect(find.text('Look guardado de hoy'), findsOneWidget);
  });

  testWidgets('al día siguiente el look del caché se regenera', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      HomeLookCache.clavePara('u-1'): jsonEncode(
        const HomeLookCacheEntry(
          uid: 'u-1',
          fecha: '2026-12-09',
          piezas: <HomeLookCachePiece>[
            HomeLookCachePiece(garmentId: 'g-top', rol: 'superior'),
          ],
          explicacion: 'Look de ayer',
        ).toJson(),
      ),
    });
    final armario = await _armarioCargado(_inventarioBase());
    final port = _FakeGeneratePort();
    final generacion = _generacion(armario, port);
    addTearDown(generacion.dispose);

    await _pumpHome(tester, armario: armario, generacion: generacion);

    expect(port.veces, 1);
    expect(find.text('Look de ayer'), findsNothing);
    expect(find.text('Razón 1 del lote 1'), findsOneWidget);
  });

  testWidgets('«Otro look» avanza a la siguiente propuesta sin otra consulta', (
    tester,
  ) async {
    final armario = await _armarioCargado(_inventarioBase());
    final port = _FakeGeneratePort();
    final generacion = _generacion(armario, port);
    addTearDown(generacion.dispose);

    await _pumpHome(tester, armario: armario, generacion: generacion);
    expect(find.text('Razón 1 del lote 1'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('home-look-otro')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('home-look-otro')));
    await tester.pumpAndSettle();

    expect(find.text('Razón 2 del lote 1'), findsOneWidget);
    expect(port.veces, 1);
  });

  testWidgets(
    'sin motor configurado informa el fallo y no dibuja prendas inventadas',
    (tester) async {
      final armario = await _armarioCargado(_inventarioBase());
      final port = _FakeGeneratePort()..falla = true;
      final generacion = _generacion(armario, port);
      addTearDown(generacion.dispose);

      await _pumpHome(tester, armario: armario, generacion: generacion);

      // TASK-201: el fallo se explica por su causa y sin datos técnicos; el
      // puerto de prueba lanza GenerateOutfitNoConfigurado.
      expect(
        find.textContaining('todavía no está configurado'),
        findsOneWidget,
      );
      expect(find.byType(AssistantFlatLay), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('home-look-reintentar')),
        findsOneWidget,
      );
    },
  );

  testWidgets('sin prendas no se llama a la IA ni se inventa un look', (
    tester,
  ) async {
    final armario = await _armarioCargado(<Garment>[]);
    final port = _FakeGeneratePort();
    final generacion = _generacion(armario, port);
    addTearDown(generacion.dispose);

    await _pumpHome(tester, armario: armario, generacion: generacion);

    expect(port.veces, 0);
    expect(find.textContaining('Añade prendas disponibles'), findsOneWidget);
    expect(find.byType(AssistantFlatLay), findsNothing);
  });

  testWidgets(
    'la agenda muestra planes reales y Planificar abre el Estilista IA',
    (tester) async {
      final armario = await _armarioCargado(_inventarioBase());
      final port = _FakeGeneratePort();
      final generacion = _generacion(armario, port);
      addTearDown(generacion.dispose);

      final servicioHistorial = FakeHistoryService()
        ..outfits = <ResumenOutfitHistorial>[
          resumenDePrueba(
            id: 'o-1',
            planes: const <String>['2026-12-12'],
            miniaturaIds: const <String>['g-top'],
          ),
        ]
        ..planes = <PlanOutfit>[
          const PlanOutfit(id: 'plan-1', outfitId: 'o-1', fecha: '2026-12-12'),
        ];
      final historial = HistorialViewModel(
        service: servicioHistorial,
        inventario: <String, Garment>{
          'g-top': _prenda('g-top', foto: 'foto-g-top'),
        },
      );
      await historial.cargar();
      addTearDown(historial.dispose);

      final guardados = FakeSavedOutfitService(
        filas: <SavedOutfit>[_outfitGuardado()],
      );
      var abierto = false;

      await _pumpHome(
        tester,
        armario: armario,
        generacion: generacion,
        historial: historial,
        guardados: guardados,
        selectorFecha: _selectorFijo,
        onOpenAssistant: () => abierto = true,
      );

      expect(find.text('Hoy'), findsOneWidget);
      expect(find.text('Pasado mañana'), findsOneWidget);
      expect(
        find.text('Conjunto guardado con prendas reales.'),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('home-planificar')),
      );
      await tester.tap(find.byKey(const ValueKey<String>('home-planificar')));
      await tester.pumpAndSettle();

      // TASK-201: este botón ya no pide fecha ni crea un plan: abre el mismo
      // Estilista IA que la píldora.
      expect(abierto, isTrue);
      expect(
        find.byKey(const ValueKey<String>('dialogo-fecha-plan-elegir')),
        findsNothing,
      );
      expect(guardados.saveCalls, 0);
      expect(servicioHistorial.planesCreados, isEmpty);
    },
  );

  testWidgets('Agendar en la tarjeta del look conserva el flujo de plan', (
    tester,
  ) async {
    final armario = await _armarioCargado(_inventarioBase());
    final port = _FakeGeneratePort();
    final generacion = _generacion(armario, port);
    addTearDown(generacion.dispose);

    final servicioHistorial = FakeHistoryService()
      ..outfits = <ResumenOutfitHistorial>[
        resumenDePrueba(
          id: 'o-1',
          planes: const <String>['2026-12-12'],
          miniaturaIds: const <String>['g-top'],
        ),
      ]
      ..planes = <PlanOutfit>[
        const PlanOutfit(id: 'plan-1', outfitId: 'o-1', fecha: '2026-12-12'),
      ];
    final historial = HistorialViewModel(
      service: servicioHistorial,
      inventario: <String, Garment>{
        'g-top': _prenda('g-top', foto: 'foto-g-top'),
      },
    );
    await historial.cargar();
    addTearDown(historial.dispose);

    final guardados = FakeSavedOutfitService(
      filas: <SavedOutfit>[_outfitGuardado()],
    );

    await _pumpHome(
      tester,
      armario: armario,
      generacion: generacion,
      historial: historial,
      guardados: guardados,
      selectorFecha: _selectorFijo,
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('home-look-agendar')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('home-look-agendar')));
    await tester.pumpAndSettle();
    await _confirmarFechaPlan(tester);

    expect(guardados.saveCalls, 1);
    expect(servicioHistorial.planesCreados, contains('outfit-1|2026-12-12'));
    expect(find.textContaining('Planificado para'), findsOneWidget);
  });

  testWidgets('el error real al planificar se informa sin fingir éxito', (
    tester,
  ) async {
    final armario = await _armarioCargado(_inventarioBase());
    final port = _FakeGeneratePort();
    final generacion = _generacion(armario, port);
    addTearDown(generacion.dispose);

    final servicioHistorial = FakeHistoryService()
      ..fallarOperacion = 'crear-plan';
    final historial = HistorialViewModel(service: servicioHistorial);
    await historial.cargar();
    addTearDown(historial.dispose);

    final guardados = FakeSavedOutfitService(
      filas: <SavedOutfit>[_outfitGuardado()],
    );

    await _pumpHome(
      tester,
      armario: armario,
      generacion: generacion,
      historial: historial,
      guardados: guardados,
      selectorFecha: _selectorFijo,
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('home-look-agendar')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('home-look-agendar')));
    await tester.pumpAndSettle();
    await _confirmarFechaPlan(tester);

    expect(find.text(HistoryMessages.generic), findsOneWidget);
    expect(find.textContaining('Planificado para'), findsNothing);
  });

  testWidgets('«Añadir prenda» navega a la misma ruta del + del armario', (
    tester,
  ) async {
    RouteSettings? capturada;
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: const Scaffold(body: HomeScreen()),
        onGenerateRoute: (settings) {
          capturada = settings;
          return MaterialPageRoute<bool>(
            settings: settings,
            builder: (_) => const Scaffold(body: Text('registro')),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('home-add-garment')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('home-add-garment')));
    await tester.pumpAndSettle();

    expect(capturada?.name, WardrobeRoutes.register);
    expect(find.text('registro'), findsOneWidget);
  });

  testWidgets('la píldora «Estilista IA» abre el asistente existente', (
    tester,
  ) async {
    final armario = await _armarioCargado(<Garment>[]);
    final port = _FakeGeneratePort();
    final generacion = _generacion(armario, port);
    addTearDown(generacion.dispose);
    var abierto = false;

    await _pumpHome(
      tester,
      armario: armario,
      generacion: generacion,
      onOpenAssistant: () => abierto = true,
    );

    await tester.tap(find.byKey(const ValueKey<String>('home-estilista-pill')));
    expect(abierto, isTrue);
  });

  testWidgets('la temperatura solo aparece con una lectura real', (
    tester,
  ) async {
    final armario = await _armarioCargado(_inventarioBase());
    final port = _FakeGeneratePort();
    final generacion = _generacion(
      armario,
      port,
      ubicacion: FakeLocation(
        const LocationResult(
          status: LocationStatus.autorizada,
          latitud: -0.2,
          longitud: -78.5,
        ),
      ),
      clima: FakeWeather(const WeatherReading(temperatura: 22)),
    );
    addTearDown(generacion.dispose);
    await generacion.sugerirClimaPorUbicacion();

    await _pumpHome(tester, armario: armario, generacion: generacion);

    expect(find.text('22 °C'), findsOneWidget);
  });

  testWidgets('320 dp con fuente ampliada no produce desbordes', (
    tester,
  ) async {
    final armario = await _armarioCargado(_inventarioBase());
    final port = _FakeGeneratePort();
    final generacion = _generacion(armario, port);
    addTearDown(generacion.dispose);

    final servicioHistorial = FakeHistoryService()
      ..outfits = <ResumenOutfitHistorial>[
        resumenDePrueba(
          id: 'o-1',
          planes: const <String>['2026-12-12'],
          miniaturaIds: const <String>['g-top'],
        ),
      ]
      ..planes = <PlanOutfit>[
        const PlanOutfit(id: 'plan-1', outfitId: 'o-1', fecha: '2026-12-12'),
      ];
    final historial = HistorialViewModel(
      service: servicioHistorial,
      inventario: <String, Garment>{
        'g-top': _prenda('g-top', foto: 'foto-g-top'),
      },
    );
    await historial.cargar();
    addTearDown(historial.dispose);
    final perfil = await _perfil('Viviana');

    await _pumpHome(
      tester,
      armario: armario,
      generacion: generacion,
      historial: historial,
      perfil: perfil,
      guardados: FakeSavedOutfitService(),
      tamano: const Size(320, 800),
      textScaler: const TextScaler.linear(2),
    );

    expect(tester.takeException(), isNull);
  });

  // TASK-201: la tarjeta solo autoriza este archivo de pruebas, así que aquí
  // se comprueba el mapa de mensajes del ViewModel sin tocar su suite propia.
  group('TASK-201: mensajes honestos del estilista IA', () {
    test('cada causa conocida produce su mensaje, sin datos técnicos', () {
      final casos = <GenerateOutfitException, String>{
        const GenerateOutfitSinConexion():
            OutfitGenerationViewModel.mensajeSinConexion,
        const GenerateOutfitSinSesion():
            OutfitGenerationViewModel.mensajeSinSesion,
        const GenerateOutfitNoConfigurado():
            OutfitGenerationViewModel.mensajeMotorNoConfigurado,
        const GenerateOutfitErrorServidor():
            OutfitGenerationViewModel.mensajeErrorServidor,
      };
      casos.forEach((error, esperado) {
        final mensaje = OutfitGenerationViewModel.mensajeParaFallo(error);
        expect(mensaje, esperado);
        expect(mensaje, isNot(contains('http')));
        expect(mensaje, isNot(contains('supabase')));
        expect(mensaje, isNot(contains('Bearer')));
        expect(mensaje.toLowerCase(), isNot(contains('token')));
        expect(mensaje, isNot(contains(RegExp(r'\b[45]\d\d\b'))));
      });
      // El genérico solo queda como respaldo y tampoco expone datos técnicos.
      expect(
        OutfitGenerationViewModel.mensajeRespaldoLocal,
        isNot(contains('http')),
      );
      expect(
        OutfitGenerationViewModel.mensajeRespaldoLocal,
        isNot(contains(RegExp(r'\b[45]\d\d\b'))),
      );
    });
  });
}
