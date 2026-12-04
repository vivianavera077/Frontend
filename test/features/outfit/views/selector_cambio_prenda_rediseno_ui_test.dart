import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

/// TASK-027 — pruebas de la corrección visual del selector de P19.
/// No se modifica el motor: las prendas usan metadatos reales explícitos y el
/// filtro que se ejerce es el de `alternativasCompatibles` del ViewModel.

const String _vacioTitulo = 'No hay otra prenda que encaje aquí.';
const String _vacioDetalle =
    'Las demás prendas de tu armario no cumplen una condición de este '
    'conjunto: disponibilidad, clima, ocasión, estilo, calzado o color. '
    'Tu prenda principal se mantiene fija y tu conjunto sigue igual.';

OutfitContext _contexto(List<Garment> inventario, {String? tipoCalzado}) =>
    OutfitContext(
      uid: 'u-1',
      fecha: DateTime(2026, 11, 24),
      ocasion: 'universidad',
      clima: 'templado',
      prendasElegibles: inventario,
      anclaId: 'top',
      tipoCalzado: tipoCalzado,
    );

/// Inventario con una sola alternativa real de calzado (`z-azules`).
List<Garment> _base({bool conAlternativa = true}) => <Garment>[
  prendaMotor(
    'top',
    categoria: 'blusas-tops',
    clima: 'templado',
    ocasiones: const <String>['universidad'],
  ).copyWith(nombreEtiqueta: 'Blusa ancla'),
  prendaMotor(
    'pantalon',
    categoria: 'pantalones',
    clima: 'templado',
    ocasiones: const <String>['universidad'],
  ).copyWith(nombreEtiqueta: 'Pantalón gris'),
  prendaMotor(
    'z-tenis',
    categoria: 'calzado',
    subcategoria: 'tenis',
    clima: 'templado',
    ocasiones: const <String>['universidad'],
  ).copyWith(nombreEtiqueta: 'Tenis actuales'),
  if (conAlternativa)
    prendaMotor(
      'z-azules',
      categoria: 'calzado',
      subcategoria: 'tenis',
      clima: 'templado',
      ocasiones: const <String>['universidad'],
    ).copyWith(
      nombreEtiqueta: 'Tenis azules',
      photoUrl: 'https://fotos.stylemate.test/z-azules.jpg',
    ),
];

Future<OutfitResultsViewModel> _pantalla(
  WidgetTester tester, {
  required OutfitContext contexto,
  OutfitResultsViewModel? viewModel,
  AgentRecommendationPort? agente,
}) async {
  final vm =
      viewModel ??
      OutfitResultsViewModel(contexto: contexto, agentService: agente);
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: OutfitResultsScreen(
        argumentos: OutfitResultadosArgumentos(contexto: contexto),
        viewModel: vm,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return vm;
}

Future<void> _abrirCalzado(WidgetTester tester) async {
  final boton = find.byKey(const ValueKey('cambiar-prenda-calzado'));
  expect(boton, findsOneWidget);
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('selector-panel')), findsOneWidget);
}

List<String> _idsAlternativas(OutfitResultsViewModel vm) => vm
    .alternativasDelRol(RolPrenda.calzado)
    .map((prenda) => prenda.id)
    .toList();

double _altoPantalla(WidgetTester tester) =>
    tester.view.physicalSize.height / tester.view.devicePixelRatio;

/// ViewModel de prueba: expone un cambio de inventario controlado sin tocar
/// el ViewModel de producción ni datos reales. `alternativasDelRol` es el único
/// método que se sustituye; las reglas duras no se reimplementan aquí.
class _ViewModelConInventario extends OutfitResultsViewModel {
  _ViewModelConInventario({
    required super.contexto,
    required List<Garment> alternativasIniciales,
  }) : _alternativas = List<Garment>.unmodifiable(alternativasIniciales);

  List<Garment> _alternativas;
  int consultas = 0;

  void simularCambioDeInventario(List<Garment> nuevas) {
    _alternativas = List<Garment>.unmodifiable(nuevas);
    notifyListeners();
  }

  @override
  List<Garment> alternativasDelRol(RolPrenda rol, {int? posicion}) {
    // TASK-042/F4: la firma acepta la posición del accesorio; este doble
    // heredado devuelve las mismas alternativas para cualquier posición.
    consultas++;
    return _alternativas;
  }
}

class _AgenteQueNoDebeLlamarse implements AgentRecommendationPort {
  int llamadas = 0;

  @override
  Future<bool> undoFeedback() async {
    llamadas++;
    throw StateError('El selector no debe consultar al agente');
  }

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    llamadas++;
    throw StateError('El selector no debe consultar al agente');
  }

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async {
    llamadas++;
    throw StateError('El selector no debe consultar al agente');
  }

  @override
  Future<bool> resetPreferences() async {
    llamadas++;
    throw StateError('El selector no debe consultar al agente');
  }
}

void main() {
  testWidgets('una sola prenda compatible: panel bajo y sin desplazamiento', (
    tester,
  ) async {
    final contexto = _contexto(_base());
    final vm = await _pantalla(tester, contexto: contexto);
    final id = _idsAlternativas(vm).single;
    await _abrirCalzado(tester);

    expect(find.byKey(ValueKey<String>('selector-opcion-$id')), findsOneWidget);
    final panel = tester.getSize(find.byKey(const ValueKey('selector-panel')));
    expect(panel.height, lessThan(_altoPantalla(tester) * 0.5));

    final scrollable = find.descendant(
      of: find.byKey(const ValueKey('selector-panel')),
      matching: find.byType(Scrollable),
    );
    expect(scrollable, findsWidgets);
    // El primero es el `SingleChildScrollView` del cuerpo; el segundo es el
    // interno del GridView, con `NeverScrollableScrollPhysics`.
    final posicion = tester.state<ScrollableState>(scrollable.first).position;
    expect(posicion.extentAfter, lessThan(1.0));
    expect(find.byKey(const ValueKey('selector-cancelar')), findsOneWidget);
  });

  testWidgets('varias compatibles: cuadrícula compacta en orden determinista', (
    tester,
  ) async {
    final inventario = <Garment>[
      ..._base(),
      prendaMotor(
        'z-grises',
        categoria: 'calzado',
        subcategoria: 'tenis',
        clima: 'templado',
        ocasiones: const <String>['universidad'],
      ).copyWith(nombreEtiqueta: 'Tenis grises'),
      prendaMotor(
        'z-verdes',
        categoria: 'calzado',
        subcategoria: 'tenis',
        clima: 'templado',
        ocasiones: const <String>['universidad'],
      ).copyWith(nombreEtiqueta: 'Tenis verdes'),
    ];
    final contexto = _contexto(inventario);
    final vm = await _pantalla(tester, contexto: contexto);
    final ids = _idsAlternativas(vm);
    await _abrirCalzado(tester);

    expect(ids, hasLength(3));
    for (final id in ids) {
      expect(
        find.byKey(ValueKey<String>('selector-opcion-$id')),
        findsOneWidget,
      );
      expect(
        find.byKey(ValueKey<String>('selector-nombre-$id')),
        findsOneWidget,
      );
    }
    expect(find.byKey(const ValueKey('selector-cuadricula')), findsOneWidget);
  });

  testWidgets('ninguna compatible: estado vacío compacto con textos exactos', (
    tester,
  ) async {
    await _pantalla(tester, contexto: _contexto(_base(conAlternativa: false)));
    await _abrirCalzado(tester);

    expect(find.byKey(const ValueKey('selector-vacio-1')), findsOneWidget);
    expect(find.text(_vacioTitulo), findsOneWidget);
    expect(find.byKey(const ValueKey('selector-vacio-2')), findsOneWidget);
    expect(find.text(_vacioDetalle), findsOneWidget);
    expect(find.textContaining('desactualizada'), findsNothing);
    expect(find.byKey(const ValueKey('selector-cuadricula')), findsNothing);
    expect(find.byKey(const ValueKey('selector-reintentar')), findsNothing);
    final panel = tester.getSize(find.byKey(const ValueKey('selector-panel')));
    expect(panel.height, lessThan(_altoPantalla(tester) * 0.5));
  });

  testWidgets('dos pares de zapatos reales: como máximo uno compatible', (
    tester,
  ) async {
    final inventario = <Garment>[
      ..._base(),
      // Ocasión distinta: queda fuera por regla dura, no por la vista.
      prendaMotor(
        'z-tacones',
        categoria: 'calzado',
        subcategoria: 'Tacones',
        clima: 'templado',
        ocasiones: const <String>['trabajo'],
      ).copyWith(nombreEtiqueta: 'Tacones negros'),
    ];
    final vm = await _pantalla(tester, contexto: _contexto(inventario));
    final ids = _idsAlternativas(vm);
    await _abrirCalzado(tester);

    expect(ids, hasLength(1));
    expect(
      find.byKey(const ValueKey('selector-opcion-z-tacones')),
      findsNothing,
    );
    expect(
      find.byKey(ValueKey<String>('selector-opcion-${ids.first}')),
      findsOneWidget,
    );
  });

  testWidgets('selección directa conserva ancla y demás piezas', (
    tester,
  ) async {
    final contexto = _contexto(_base());
    final vm = await _pantalla(tester, contexto: contexto);
    final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);
    final elegida = _idsAlternativas(vm).first;

    await _abrirCalzado(tester);
    await tester.tap(find.byKey(ValueKey<String>('selector-opcion-$elegida')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('selector-panel')), findsNothing);
    final despues = vm.propuestaActual!.roles;
    expect(despues[RolPrenda.calzado], elegida);
    expect(despues[RolPrenda.superior], 'top');
    for (final entrada in antes.entries) {
      if (entrada.key == RolPrenda.calzado) {
        continue;
      }
      expect(despues[entrada.key], entrada.value);
    }
    expect(find.byKey(const ValueKey('aviso-cambio')), findsOneWidget);
  });

  testWidgets('cancelar cierra sin cambios y sin aviso', (tester) async {
    final contexto = _contexto(_base());
    final vm = await _pantalla(tester, contexto: contexto);
    final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);

    await _abrirCalzado(tester);
    await tester.tap(find.byKey(const ValueKey('selector-cancelar')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('selector-panel')), findsNothing);
    expect(vm.propuestaActual!.roles, antes);
    expect(vm.avisoCambio, isNull);
    expect(find.byKey(const ValueKey('aviso-cambio')), findsNothing);
  });

  testWidgets('cambio de inventario con el panel abierto se refleja sin F5', (
    tester,
  ) async {
    final actual = _base().last;
    final nueva = prendaMotor(
      'z-verdes',
      categoria: 'calzado',
      subcategoria: 'tenis',
      clima: 'templado',
      ocasiones: const <String>['universidad'],
    ).copyWith(nombreEtiqueta: 'Tenis verdes');
    final contexto = _contexto(<Garment>[..._base(), nueva]);
    final vm = _ViewModelConInventario(
      contexto: contexto,
      alternativasIniciales: <Garment>[actual],
    );

    await _pantalla(tester, contexto: contexto, viewModel: vm);
    await _abrirCalzado(tester);
    expect(vm.consultas, 1);
    expect(
      find.byKey(const ValueKey('selector-opcion-z-azules')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('selector-opcion-z-verdes')),
      findsNothing,
    );

    vm.simularCambioDeInventario(<Garment>[actual, nueva]);
    await tester.pump();
    expect(vm.consultas, 2);
    expect(
      find.byKey(const ValueKey('selector-opcion-z-verdes')),
      findsOneWidget,
    );

    await tester.pump();
    expect(vm.consultas, 2);

    await tester.tap(find.byKey(const ValueKey('selector-cancelar')));
    await tester.pumpAndSettle();
    vm.simularCambioDeInventario(<Garment>[nueva]);
    await tester.pump();
    // El listener se retiró al cerrar: no quedan suscripciones activas.
    expect(vm.consultas, 2);
  });

  testWidgets('Web: diálogo centrado, ancho máximo ~520 y tope por contenido', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: const Scaffold(
          body: SelectorPrendaDialogoWeb(child: SizedBox(height: 120)),
        ),
      ),
    );

    final dialogo = tester.widget<Dialog>(
      find.byKey(const ValueKey('selector-panel-web')),
    );
    expect(dialogo.constraints?.maxWidth, 520);
    expect(dialogo.constraints?.maxHeight, _altoPantalla(tester) - 48);
    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('selector-panel-web')),
        matching: find.byType(Center),
      ),
      findsWidgets,
    );
  });

  testWidgets('el selector no consulta ni altera la recomendación del agente', (
    tester,
  ) async {
    final agente = _AgenteQueNoDebeLlamarse();
    final contexto = _contexto(_base());
    final vm = await _pantalla(tester, contexto: contexto, agente: agente);
    // Contrato v6: la generación consulta al agente una vez; lo que aquí se
    // comprueba es que el selector NO añade ninguna consulta.
    final llamadasTrasGenerar = agente.llamadas;
    final elegida = _idsAlternativas(vm).first;

    await _abrirCalzado(tester);
    await tester.tap(find.byKey(ValueKey<String>('selector-opcion-$elegida')));
    await tester.pumpAndSettle();

    expect(
      agente.llamadas,
      llamadasTrasGenerar,
      reason: 'el selector no consulta al agente',
    );
    expect(vm.propuestaActual!.roles[RolPrenda.calzado], elegida);
  });

  testWidgets('respeta restricciones duras: rol, disponibilidad y ocasión', (
    tester,
  ) async {
    final inventario = <Garment>[
      ..._base(),
      prendaMotor(
        'camisa-extra',
        categoria: 'blusas-tops',
        clima: 'templado',
        ocasiones: const <String>['universidad'],
      ).copyWith(nombreEtiqueta: 'Otra blusa'),
      prendaMotor(
        'z-lavanderia',
        categoria: 'calzado',
        subcategoria: 'tenis',
        clima: 'templado',
        ocasiones: const <String>['universidad'],
        disponibilidad: Disponibilidad.lavanderia,
      ).copyWith(nombreEtiqueta: 'Tenis en lavandería'),
      prendaMotor(
        'z-trabajo',
        categoria: 'calzado',
        subcategoria: 'Tacones',
        clima: 'templado',
        ocasiones: const <String>['trabajo'],
      ).copyWith(nombreEtiqueta: 'Tacones de trabajo'),
    ];
    final vm = await _pantalla(tester, contexto: _contexto(inventario));
    final ids = _idsAlternativas(vm);
    await _abrirCalzado(tester);

    expect(ids, hasLength(1));
    expect(
      find.byKey(ValueKey<String>('selector-opcion-${ids.first}')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('selector-opcion-camisa-extra')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('selector-opcion-z-lavanderia')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('selector-opcion-z-trabajo')),
      findsNothing,
    );
  });
}
