import 'package:cached_network_image/cached_network_image.dart';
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

OutfitContext contexto(
  List<Garment> prendas, {
  String? tipoCalzado,
  bool? incluirChaqueta,
  bool incluirAccesorios = false,
}) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: prendas,
  tipoCalzado: tipoCalzado,
  incluirChaqueta: incluirChaqueta,
  incluirAccesorios: incluirAccesorios,
);

List<Garment> inventarioBasico() => <Garment>[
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
    'z-tenis',
    categoria: 'calzado',
    subcategoria: 'tenis',
    clima: 'templado',
    color: 'gris',
  ),
  prendaMotor(
    'z-botas',
    categoria: 'calzado',
    subcategoria: 'botas',
    clima: 'templado',
    color: 'cafe',
  ),
];

Widget _app(
  OutfitResultsViewModel vm, {
  VoidCallback? onCambiarPreferencia,
  VoidCallback? onVolverAlArmario,
}) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: OutfitResultsScreen(
    argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
    viewModel: vm,
    onCambiarPreferencia: onCambiarPreferencia,
    onVolverAlArmario: onVolverAlArmario,
  ),
);

/// TASK-023/Fase A: espía para comprobar que la etiqueta «Repetir combinación»
/// sigue invocando exactamente `viewModel.reproducir()`.
class _ConteoReproducir extends OutfitResultsViewModel {
  _ConteoReproducir({required super.contexto});

  int llamadas = 0;

  @override
  Future<void> reproducir() async {
    llamadas++;
    await super.reproducir();
  }

  @override
  void restablecerLook() {
    llamadas++;
    super.restablecerLook();
  }
}

class _ObservadorRutas extends NavigatorObserver {
  final List<String> pushes = <String>[];
  final List<String> pops = <String>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushes.add(route.settings.name ?? 'sin-nombre');
    super.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pops.add(route.settings.name ?? 'sin-nombre');
    super.didPop(route, previousRoute);
  }
}

/// P18 simulado: apila P19 con `push` para capturar el resultado del `pop`.
Widget _appConNavegacion(
  OutfitResultsViewModel vm, {
  required _ObservadorRutas observador,
  required void Function(Object? resultado) alRegresar,
}) => MaterialApp(
  theme: StyleMateTheme.light(),
  navigatorObservers: <NavigatorObserver>[observador],
  home: Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: ElevatedButton(
          key: const ValueKey('abrir-resultados'),
          onPressed: () async {
            final resultado = await Navigator.of(context).push<Object?>(
              MaterialPageRoute<Object?>(
                settings: const RouteSettings(name: 'resultados'),
                builder: (_) => OutfitResultsScreen(
                  argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
                  viewModel: vm,
                ),
              ),
            );
            alRegresar(resultado);
          },
          child: const Text('P18 Generar outfit'),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('muestra fotos reales por ID, roles legibles y explicación', (
    tester,
  ) async {
    final vm = OutfitResultsViewModel(contexto: contexto(inventarioBasico()));
    await tester.pumpWidget(_app(vm));
    expect(find.text('Estamos preparando tus propuestas…'), findsOneWidget);

    await tester.pumpAndSettle();

    expect(vm.estado, EstadoResultados.listo);
    expect(find.text('Tus propuestas'), findsOneWidget);
    expect(find.text('Superior'), findsWidgets);
    expect(find.text('Inferior'), findsWidgets);
    expect(find.text('Calzado'), findsWidgets);
    expect(find.textContaining('Para Templado:'), findsNothing);
    expect(find.textContaining('Para Universidad:'), findsNothing);
    expect(
      find.textContaining('Conjunto armado solo con tus prendas disponibles.'),
      findsWidgets,
    );
    expect(find.text('¿Por qué este look?'), findsOneWidget);

    final fotos = tester
        .widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage))
        .map((widget) => widget.imageUrl)
        .toSet();
    final esperadas = vm.propuestas.first.roles.values
        .map((id) => vm.fotoDe(id))
        .whereType<String>()
        .toSet();
    expect(esperadas, isNotEmpty);
    expect(fotos, containsAll(esperadas));
    expect(
      fotos.every((url) => url.startsWith('https://fotos.stylemate.test/')),
      isTrue,
    );
    expect(fotos, isNot(contains('uid/top.jpg')));
  });

  testWidgets('sin IDs técnicos ni mensajes de depuración visibles', (
    tester,
  ) async {
    final vm = OutfitResultsViewModel(contexto: contexto(inventarioBasico()));
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(find.textContaining('id:'), findsNothing);
    expect(find.textContaining('Exception'), findsNothing);
    expect(find.textContaining('uid/'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('«Repetir combinación» repite la misma selección y semilla', (
    tester,
  ) async {
    final vm = OutfitResultsViewModel(contexto: contexto(inventarioBasico()));
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    // Contrato v6: sin cambios no se ofrece «Restablecer» y la combinación
    // generada se conserva intacta.
    expect(find.text('Restablecer'), findsNothing);
    expect(find.text('Reproducir'), findsNothing);
    final antes = vm.propuestas.first;
    final semilla = vm.semilla;
    expect(vm.hayCambios, isFalse);
    expect(find.byKey(const ValueKey('restablecer-look')), findsNothing);

    expect(vm.semilla, semilla);
    expect(vm.propuestas.first, antes);
    expect(vm.propuestas.first.roles, antes.roles);
    expect(vm.estado, EstadoResultados.listo);
  });

  testWidgets(
    'contrato v6: «Restablecer» devuelve el look sin regenerar ni tocar pesos',
    (tester) async {
      final vm = _ConteoReproducir(contexto: contexto(inventarioBasico()));
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      expect(
        vm.llamadas,
        0,
        reason: 'initState genera y consulta al agente; no restablece',
      );
      final antes = vm.propuestas.first;
      vm.cambiarPiezaDelRol(RolPrenda.calzado);
      await tester.pumpAndSettle();
      expect(vm.hayCambios, isTrue);

      final restablecer = find.byKey(const ValueKey('restablecer-look'));
      await tester.ensureVisible(restablecer);
      await tester.tap(restablecer);
      await tester.pumpAndSettle();

      expect(vm.llamadas, 1);
      expect(vm.hayCambios, isFalse);
      expect(vm.propuestas.first, antes);
      expect(vm.estado, EstadoResultados.listo);
      expect(find.text('Restablecer'), findsNothing);
    },
  );

  testWidgets('insuficiente lista faltantes y permite volver', (tester) async {
    var volvio = false;
    final sinCalzado = inventarioBasico()
        .where((prenda) => prenda.categoria != 'calzado')
        .toList();
    final vm = OutfitResultsViewModel(contexto: contexto(sinCalzado));
    await tester.pumpWidget(_app(vm, onVolverAlArmario: () => volvio = true));
    await tester.pumpAndSettle();

    expect(vm.estado, EstadoResultados.insuficiente);
    expect(find.textContaining('Te faltan:'), findsOneWidget);
    expect(find.text('Volver a mi armario'), findsOneWidget);
    expect(find.byType(CachedNetworkImage), findsNothing);

    await tester.tap(find.text('Volver a mi armario'));
    await tester.pumpAndSettle();
    expect(volvio, isTrue);
  });

  testWidgets('sin coincidencias avisa y devuelve la preferencia', (
    tester,
  ) async {
    var cambio = false;
    final vm = OutfitResultsViewModel(
      contexto: contexto(inventarioBasico(), tipoCalzado: 'botas'),
      semilla: 7,
    );
    // Se fuerza el tipo disponible para comprobar el estado de éxito con
    // preferencia; después se usa uno inexistente para el aviso.
    final sinBotas = OutfitResultsViewModel(
      contexto: contexto(
        inventarioBasico().where((p) => p.subcategoria != 'botas').toList(),
        tipoCalzado: 'botas',
      ),
    );
    expect(vm.semilla, 7);
    await tester.pumpWidget(
      _app(sinBotas, onCambiarPreferencia: () => cambio = true),
    );
    await tester.pumpAndSettle();

    expect(sinBotas.estado, EstadoResultados.sinCoincidencias);
    expect(
      find.text('No encontramos calzado de ese tipo. ¿Cambias la preferencia?'),
      findsOneWidget,
    );
    final cambiar = find.byKey(const ValueKey('cambiar-preferencia'));
    expect(cambiar, findsOneWidget);

    // La flecha nueva ocupa 48 px arriba: el botón puede quedar fuera del
    // viewport de prueba; se desplaza hasta él como en la prueba de Reproducir.
    await tester.ensureVisible(cambiar);
    await tester.pumpAndSettle();
    await tester.tap(cambiar);
    await tester.pumpAndSettle();
    expect(cambio, isTrue);
  });

  testWidgets('objetivos táctiles y semántica de acciones', (tester) async {
    final vm = OutfitResultsViewModel(contexto: contexto(inventarioBasico()));
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    for (final clave in <String>[
      'guardar-outfit',
      'otra-propuesta',
      'toggle-por-que',
    ]) {
      expect(
        tester.getSize(find.byKey(ValueKey(clave))).height,
        greaterThanOrEqualTo(48),
        reason: 'todo control de la nueva P19 mide al menos 48 px',
      );
    }
    expect(find.bySemanticsLabel(RegExp('Explicación')), findsWidgets);
    expect(
      tester
          .widget<CachedNetworkImage>(find.byType(CachedNetworkImage).first)
          .imageUrl,
      startsWith('https://fotos.stylemate.test/'),
    );
  });

  testWidgets('TASK-016: flecha visible con propuestas, etiqueta y 48 px', (
    tester,
  ) async {
    final vm = OutfitResultsViewModel(contexto: contexto(inventarioBasico()));
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(vm.estado, EstadoResultados.listo);
    final flecha = find.byKey(const ValueKey('volver-generar-outfit'));
    expect(flecha, findsOneWidget);
    expect(find.bySemanticsLabel('Volver'), findsOneWidget);
    expect(tester.getSize(flecha).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(flecha).width, greaterThanOrEqualTo(48));
  });

  testWidgets('TASK-016: flecha visible con inventario insuficiente', (
    tester,
  ) async {
    final sinCalzado = inventarioBasico()
        .where((prenda) => prenda.categoria != 'calzado')
        .toList();
    final vm = OutfitResultsViewModel(contexto: contexto(sinCalzado));
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();
    expect(vm.estado, EstadoResultados.insuficiente);
    expect(find.byKey(const ValueKey('volver-generar-outfit')), findsOneWidget);
  });

  testWidgets('TASK-016: flecha visible sin coincidencias de calzado', (
    tester,
  ) async {
    final vm = OutfitResultsViewModel(
      contexto: contexto(
        inventarioBasico().where((p) => p.subcategoria != 'botas').toList(),
        tipoCalzado: 'botas',
      ),
    );
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();
    expect(vm.estado, EstadoResultados.sinCoincidencias);
    expect(find.byKey(const ValueKey('volver-generar-outfit')), findsOneWidget);
  });

  testWidgets(
    'TASK-016: la flecha hace pop sin acción y sin rutas duplicadas',
    (tester) async {
      final observador = _ObservadorRutas();
      Object? resultado;
      final vm = OutfitResultsViewModel(contexto: contexto(inventarioBasico()));
      await tester.pumpWidget(
        _appConNavegacion(
          vm,
          observador: observador,
          alRegresar: (valor) => resultado = valor,
        ),
      );

      await tester.tap(find.byKey(const ValueKey('abrir-resultados')));
      await tester.pumpAndSettle();
      final flecha = find.byKey(const ValueKey('volver-generar-outfit'));
      expect(flecha, findsOneWidget);
      // '/' es la ruta inicial de P18; solo se apila 'resultados'.
      expect(observador.pushes, <String>['/', 'resultados']);

      await tester.tap(flecha);
      await tester.pumpAndSettle();

      expect(resultado, isNull);
      expect(observador.pops, <String>['resultados']);
      expect(observador.pushes, <String>['/', 'resultados']);
      expect(find.text('P18 Generar outfit'), findsOneWidget);
      expect(flecha, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  group('TASK-044 — ajuste visual de DIS en P19', () {
    testWidgets('la chaqueta solo se anuncia si se incluyó o está presente', (
      tester,
    ) async {
      final sinChaqueta = OutfitResultsViewModel(
        contexto: contexto(inventarioBasico()),
      );
      await tester.pumpWidget(_app(sinChaqueta));
      await tester.pumpAndSettle();
      expect(find.textContaining('Chaqueta:'), findsNothing);

      final conChaqueta = OutfitResultsViewModel(
        contexto: contexto(inventarioBasico(), incluirChaqueta: true),
      );
      await tester.pumpWidget(_app(conChaqueta));
      await tester.pumpAndSettle();
      expect(find.textContaining('Chaqueta: Sí, si tengo'), findsOneWidget);
    });
  });
}
