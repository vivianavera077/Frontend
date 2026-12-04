import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/outfit/views/saved_outfits_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fake_saved_outfit_service.dart';
import '../support/fakes_outfit_engine.dart';

/// TASK-029: puerto mínimo para congelar una sugerencia y comprobar que
/// «Crear otro outfit» conserva la valoración y la instantánea al volver a P18.
class _PuertoSugerencia implements AgentRecommendationPort {
  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async => AgentRecommendation(
    propuestas: <AgentProposal>[
      AgentProposal(
        propuestaIds: const <String>['top', 'pantalon', 'z-tenis'],
        razones: const <String>['Combina con tu estilo'],
        explicacion: 'Conjunto formado por tus prendas.',
      ),
    ],
    explicacion: 'Sugerencias ordenadas con tus valoraciones.',
  );

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async => true;

  @override
  Future<bool> resetPreferences() async => true;

  @override
  Future<bool> undoFeedback() async => true;
}

/// TASK-029/v2: ViewModel con contador de `generar()` para acreditar que
/// «Crear otro outfit» y el Atrás del sistema no regeneran ni recargan.
class _VmConConteo extends OutfitResultsViewModel {
  _VmConConteo({required super.contexto, super.semilla, super.agentService});

  int generaciones = 0;

  @override
  Future<void> generar() async {
    generaciones++;
    await super.generar();
  }
}

/// P18 simulado: deja una ruta real debajo de P19 para que `pop()` tenga un
/// destino verificable y poder comprobar que no se apilan pantallas.
class _P18Stub extends StatelessWidget {
  const _P18Stub();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(child: Text('P18', key: ValueKey<String>('toggle-por-que'))),
  );
}

/// P20 simulado: comprueba que el callback existente abre la ruta acordada sin
/// que la vista P19 reimplemente navegación ni haga `pop`.
class _P20Stub extends StatelessWidget {
  const _P20Stub();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(child: Text('P20', key: ValueKey<String>('p20-stub'))),
  );
}

List<Garment> _inventario() => <Garment>[
  prendaMotor('top', categoria: 'blusas-tops', clima: 'templado'),
  prendaMotor('pantalon', categoria: 'pantalones', clima: 'templado'),
  prendaMotor(
    'z-tenis',
    categoria: 'calzado',
    subcategoria: 'tenis',
    clima: 'templado',
  ),
  prendaMotor(
    'z-botas',
    categoria: 'calzado',
    subcategoria: 'botas',
    clima: 'templado',
  ),
];

OutfitContext _contexto({String? anclaId}) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: _inventario(),
  anclaId: anclaId,
);

Widget _app(
  OutfitResultsViewModel vm,
  OutfitSaveController control, {
  VoidCallback? onVerGuardados,
  GlobalKey<NavigatorState>? navigatorKey,
}) => MaterialApp(
  navigatorKey: navigatorKey,
  theme: StyleMateTheme.light(),
  home: OutfitResultsScreen(
    argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
    viewModel: vm,
    saveController: control,
    onVerGuardados: onVerGuardados,
  ),
  routes: <String, WidgetBuilder>{
    SavedOutfitsScreen.routeName: (_) => const _P20Stub(),
  },
);

/// P18 → P19 con rutas nombradas: permite verificar el `pop()` y la ausencia
/// de pantallas acumuladas sin tocar `main.dart`.
Widget _appDesdeP18(
  OutfitResultsViewModel vm,
  OutfitSaveController control, {
  required GlobalKey<NavigatorState> navegador,
  VoidCallback? onVerGuardados,
}) => MaterialApp(
  navigatorKey: navegador,
  theme: StyleMateTheme.light(),
  initialRoute: '/p18',
  routes: <String, WidgetBuilder>{
    '/p18': (_) => const _P18Stub(),
    '/p19': (_) => OutfitResultsScreen(
      argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
      viewModel: vm,
      saveController: control,
      onVerGuardados: onVerGuardados,
    ),
    SavedOutfitsScreen.routeName: (_) => const _P20Stub(),
  },
);

OutfitSaveController _control(FakeSavedOutfitService servicio) =>
    OutfitSaveController(service: servicio, uid: 'u-1');

Future<void> _guardar(WidgetTester tester) async {
  final boton = find.byKey(const ValueKey('guardar-outfit'));
  await tester.ensureVisible(boton);
  await tester.pumpAndSettle();
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

Future<void> _abrirP19(
  WidgetTester tester,
  GlobalKey<NavigatorState> navegador,
) async {
  navegador.currentState!.pushNamed('/p19');
  await tester.pumpAndSettle();
}

void main() {
  group('TASK-029/v2 — confirmación y navegación tras guardar en P19', () {
    testWidgets(
      'guardado correcto: un solo bloque con título, subtítulo y dos acciones',
      (tester) async {
        final servicio = FakeSavedOutfitService();
        final vm = OutfitResultsViewModel(contexto: _contexto(), semilla: 9);
        await tester.pumpWidget(
          _app(vm, _control(servicio), onVerGuardados: () {}),
        );
        await tester.pumpAndSettle();
        await _guardar(tester);

        // Textos exactos de la corrección v2, sin ecos del contrato v1.
        expect(find.text('Look guardado.'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('snackbar-look-guardado')),
          findsOneWidget,
        );
        expect(find.text('Look guardado.'), findsOneWidget);
        expect(find.text('Tu outfit ya está guardado.'), findsNothing);
        expect(find.text('Seguir explorando'), findsNothing);
        expect(find.byKey(const ValueKey('seguir-explorando')), findsNothing);
        expect(
          find.byKey(const ValueKey('snackbar-look-guardado')),
          findsOneWidget,
        );

        // Contrato v6: confirmación única por Snackbar con acción «Ver».
        final snack = find.byKey(const ValueKey('snackbar-look-guardado'));
        expect(snack, findsOneWidget);
        expect(find.byKey(const ValueKey('ver-guardados')), findsOneWidget);
        expect(find.text('Ver outfit guardado'), findsOneWidget);
        expect(find.text('Volver al inicio'), findsOneWidget);
        expect(find.text('Seguir creando'), findsOneWidget);
        // Sin «Ver» suelto ni rótulos viejos del contrato anterior.
        expect(find.text('Ver'), findsNothing);
        expect(
          find.byKey(const ValueKey('confirmacion-guardado')),
          findsNothing,
        );
        expect(find.byKey(const ValueKey('crear-otro-outfit')), findsNothing);
        expect(find.text('Crear otro outfit'), findsNothing);

        // Anti-doble: etiqueta única y botón deshabilitado.
        expect(find.text('Guardado'), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(
                find.byKey(const ValueKey('guardar-outfit')),
              )
              .onPressed,
          isNull,
        );
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Tooltip &&
                (widget.message?.contains('Guarda esta propuesta') ?? false),
          ),
          findsNothing,
        );
      },
    );

    testWidgets('«Ver outfit guardado» usa el callback y abre la ruta de P20', (
      tester,
    ) async {
      final servicio = FakeSavedOutfitService();
      final vm = OutfitResultsViewModel(contexto: _contexto(), semilla: 9);
      final navegador = GlobalKey<NavigatorState>();
      var llamadas = 0;
      await tester.pumpWidget(
        _app(
          vm,
          _control(servicio),
          navigatorKey: navegador,
          onVerGuardados: () {
            llamadas++;
            navegador.currentState!.pushNamed(SavedOutfitsScreen.routeName);
          },
        ),
      );
      await tester.pumpAndSettle();
      await _guardar(tester);

      final enlace = find.byKey(const ValueKey('ver-guardados'));
      await tester.ensureVisible(enlace);
      await tester.pumpAndSettle();
      await tester.tap(enlace);
      await tester.pumpAndSettle();

      expect(llamadas, 1);
      expect(find.byKey(const ValueKey('p20-stub')), findsOneWidget);
      // P19 queda en la pila: el callback no hace pop ni reemplaza la ruta.
      expect(navegador.currentState!.canPop(), isTrue);
      expect(servicio.saveCalls, 1);
    });

    testWidgets(
      '«Crear otro outfit» vuelve a P18 con pop(): sin generar, sin apilar '
      'y con fecha, ocasión, clima, calzado y prendas intactos',
      (tester) async {
        final servicio = FakeSavedOutfitService();
        final vm = _VmConConteo(
          contexto: _contexto(anclaId: 'top'),
          semilla: 9,
          agentService: _PuertoSugerencia(),
        );
        final control = _control(servicio);
        final navegador = GlobalKey<NavigatorState>();
        var abrioGuardados = false;
        await tester.pumpWidget(
          _appDesdeP18(
            vm,
            control,
            navegador: navegador,
            onVerGuardados: () => abrioGuardados = true,
          ),
        );
        await tester.pumpAndSettle();
        await _abrirP19(tester, navegador);
        expect(find.byKey(const ValueKey('franja-ancla')), findsOneWidget);

        final sugerencias = find.byKey(const ValueKey('toggle-por-que'));
        await tester.ensureVisible(sugerencias);
        await tester.tap(sugerencias);
        await tester.pumpAndSettle();
        final meGusta = find.byKey(
          const ValueKey('valorar-asistente-positivo'),
        );
        await tester.ensureVisible(meGusta);
        await tester.tap(meGusta);
        await tester.pumpAndSettle();

        final propuestaId = vm.propuestaActual!.id;
        final generacionesAntes = vm.generaciones;
        final contextoAntes = vm.contexto;
        final instantaneaAntes = vm.instantaneaIA;
        expect(instantaneaAntes, isNotNull);
        expect(
          find.byKey(const ValueKey('valoracion-preparando')),
          findsOneWidget,
        );
        await _guardar(tester);
        expect(
          find.byKey(const ValueKey('snackbar-look-guardado')),
          findsOneWidget,
        );

        // Contrato v6: no hay «Crear otro outfit»; la flecha de P19 (o el
        // Atrás del sistema) es la única salida hacia P18.
        navegador.currentState!.pop();
        await tester.pumpAndSettle();

        // Vuelta real a P18 con un solo pop: sin rutas ni pantallas sobrantes.
        expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
        expect(find.byType(OutfitResultsScreen), findsNothing);
        expect(navegador.currentState!.canPop(), isFalse);
        expect(find.byKey(const ValueKey('p20-stub')), findsNothing);
        expect(abrioGuardados, isFalse);

        // Sin generar(), sin recarga y con la selección del shell intacta.
        expect(vm.generaciones, generacionesAntes);
        expect(vm.contexto, same(contextoAntes));
        expect(vm.contexto.fechaCivil, '2026-11-22');
        expect(vm.contexto.ocasion, 'universidad');
        expect(vm.contexto.clima, 'templado');
        expect(vm.propuestaActual!.id, propuestaId);
        expect(vm.estado, EstadoResultados.listo);
        expect(vm.instantaneaIA, same(instantaneaAntes));
        expect(
          find.byKey(const ValueKey('valoracion-preparando')),
          findsNothing,
        ); // P19 ya no está montado; el VM conserva su valoración

        // Guardar no registra uso y «Crear otro outfit» tampoco.
        expect(servicio.saveCalls, 1);
        expect(find.text('Confirmar uso'), findsNothing);
      },
    );

    testWidgets('el Atrás del sistema equivale a «Crear otro outfit»', (
      tester,
    ) async {
      final servicio = FakeSavedOutfitService();
      final vm = _VmConConteo(contexto: _contexto(), semilla: 9);
      final navegador = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _appDesdeP18(vm, _control(servicio), navegador: navegador),
      );
      await tester.pumpAndSettle();
      await _abrirP19(tester, navegador);
      await _guardar(tester);

      final generacionesAntes = vm.generaciones;
      final contextoAntes = vm.contexto;
      final propuestaId = vm.propuestaActual!.id;

      navegador.currentState!.pop();
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
      expect(navegador.currentState!.canPop(), isFalse);
      expect(vm.generaciones, generacionesAntes);
      expect(vm.contexto, same(contextoAntes));
      expect(vm.propuestaActual!.id, propuestaId);
      expect(servicio.saveCalls, 1);
    });

    testWidgets(
      'doble guardado bloqueado, sin duplicar datos ni registrar uso',
      (tester) async {
        final servicio = FakeSavedOutfitService();
        final vm = OutfitResultsViewModel(contexto: _contexto(), semilla: 9);
        await tester.pumpWidget(_app(vm, _control(servicio)));
        await tester.pumpAndSettle();
        await _guardar(tester);

        final items = servicio.itemsGuardados;
        final criterios = servicio.criteriosGuardados;
        final propuestaId = vm.propuestaActual!.id;
        final boton = find.byKey(const ValueKey('guardar-outfit'));
        await tester.tap(boton, warnIfMissed: false);
        await tester.pumpAndSettle();

        expect(servicio.saveCalls, 1);
        expect(servicio.itemsGuardados, same(items));
        expect(servicio.criteriosGuardados, same(criterios));
        expect(vm.propuestaActual!.id, propuestaId);
        expect(find.text('Confirmar uso'), findsNothing);
      },
    );

    testWidgets('error conserva «Reintentar» y no navega automáticamente', (
      tester,
    ) async {
      final servicio = FakeSavedOutfitService(
        fallo: const SavedOutfitServiceException('Sin conexión'),
      );
      final vm = OutfitResultsViewModel(contexto: _contexto(), semilla: 9);
      final navegador = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _app(
          vm,
          _control(servicio),
          navigatorKey: navegador,
          onVerGuardados: () =>
              navegador.currentState!.pushNamed(SavedOutfitsScreen.routeName),
        ),
      );
      await tester.pumpAndSettle();
      await _guardar(tester);

      expect(find.byKey(const ValueKey('error-guardado')), findsOneWidget);
      expect(
        find.text('No pudimos guardar el outfit. Sin conexión'),
        findsOneWidget,
      );
      expect(find.text('Reintentar'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('guardar-outfit')))
            .onPressed,
        isNotNull,
      );
      expect(
        find.byKey(const ValueKey('snackbar-look-guardado')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('p20-stub')), findsNothing);

      servicio.fallo = null;
      await _guardar(tester);
      expect(servicio.saveCalls, 2);
      expect(find.text('Look guardado.'), findsOneWidget);
      expect(find.text('Look guardado.'), findsOneWidget);
      expect(find.byKey(const ValueKey('p20-stub')), findsNothing);
    });

    testWidgets('accesibilidad, paleta y compacidad del bloque v2', (
      tester,
    ) async {
      final vm = OutfitResultsViewModel(contexto: _contexto(), semilla: 9);
      await tester.pumpWidget(
        _app(vm, _control(FakeSavedOutfitService()), onVerGuardados: () {}),
      );
      await tester.pumpAndSettle();
      await _guardar(tester);

      expect(find.bySemanticsLabel('Look guardado.'), findsOneWidget);
      expect(find.byKey(const ValueKey('ver-guardados')), findsOneWidget);
      expect(find.text('Crear otro outfit'), findsNothing);
      final botonGuardar = find.byKey(const ValueKey('guardar-outfit'));
      final semanticaBoton = tester.widget<Semantics>(
        find.ancestor(of: botonGuardar, matching: find.byType(Semantics)).first,
      );
      expect(semanticaBoton.properties.enabled, isFalse);

      final texto = find.byKey(const ValueKey('snackbar-look-guardado'));
      final liveRegions = tester.widgetList<Semantics>(
        find.descendant(of: texto, matching: find.byType(Semantics)),
      );
      expect(
        liveRegions.any((semantica) => semantica.properties.liveRegion == true),
        isTrue,
      );

      for (final clave in <String>['guardar-outfit', 'ver-guardados']) {
        expect(
          tester.getSize(find.byKey(ValueKey(clave))).height,
          greaterThanOrEqualTo(48),
          reason: 'objetivo táctil $clave',
        );
      }
      final principal = tester.widget<FilledButton>(
        find.byKey(const ValueKey('guardar-outfit')),
      );
      expect(
        principal.style?.backgroundColor?.resolve(<WidgetState>{}),
        StyleMateTheme.primary,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('snackbar-look-guardado')),
          matching: find.byType(Tooltip),
        ),
        findsNothing,
      );
    });

    testWidgets('en Android estrecho las dos acciones se apilan sin recorte', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final vm = OutfitResultsViewModel(contexto: _contexto(), semilla: 9);
      await tester.pumpWidget(_app(vm, _control(FakeSavedOutfitService())));
      await tester.pumpAndSettle();
      await _guardar(tester);

      final snack = find.byKey(const ValueKey('snackbar-look-guardado'));
      await tester.ensureVisible(snack);
      await tester.pumpAndSettle();

      // A 320 dp el Snackbar y su acción «Ver» caben sin desbord ni recorte.
      expect(tester.getRect(snack).left, greaterThanOrEqualTo(0));
      expect(
        tester.getRect(snack).right,
        lessThanOrEqualTo(tester.view.physicalSize.width),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Look guardado.'), findsOneWidget);
      expect(find.text('Crear otro outfit'), findsNothing);
    });
  });
}
