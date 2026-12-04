import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

/// Motor instrumentado: comprueba que «Otra propuesta» no vuelve a generar.
class _EngineConConteo extends OutfitEngine {
  int llamadas = 0;

  @override
  GenerationResult generate(OutfitContext contexto, {int semilla = 1}) {
    llamadas++;
    return super.generate(contexto, semilla: semilla);
  }
}

List<Garment> _inventario({bool accesorio = false}) => <Garment>[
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
  if (accesorio)
    prendaMotor('accesorio-1', categoria: 'accesorios', clima: 'templado'),
];

OutfitContext _contexto(
  List<Garment> prendas, {
  bool incluirAccesorios = false,
}) {
  final accesorios = <Garment>[
    for (final prenda in prendas)
      if (prenda.categoria == 'accesorios') prenda,
  ];
  return OutfitContext(
    uid: 'u-1',
    fecha: DateTime(2026, 11, 22),
    ocasion: 'universidad',
    clima: 'templado',
    prendasElegibles: prendas
        .where((prenda) => prenda.categoria != 'accesorios')
        .toList(),
    incluirAccesorios: incluirAccesorios,
    accesoriosElegibles: incluirAccesorios ? accesorios : const <Garment>[],
  );
}

Widget _app(OutfitResultsViewModel vm) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: OutfitResultsScreen(
    argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
    viewModel: vm,
  ),
);

List<String> _fotos(WidgetTester tester) => tester
    .widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage))
    .map((widget) => widget.imageUrl)
    .toList();

List<String> _fotosEsperadas(OutfitResultsViewModel vm) => vm
    .propuestaActual!
    .roles
    .values
    .map((id) => vm.fotoDe(id))
    .whereType<String>()
    .toList();

void main() {
  testWidgets('RF-313: Otra propuesta avanza en memoria sin recalcular', (
    tester,
  ) async {
    final engine = _EngineConConteo();
    final vm = OutfitResultsViewModel(
      contexto: _contexto(_inventario()),
      engine: engine,
      semilla: 9,
    );
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(vm.estado, EstadoResultados.listo);
    expect(vm.propuestas.length, greaterThan(1));
    final primero = vm.propuestaActual;
    expect(vm.indiceAlternativa, 0);
    expect(engine.llamadas, 1);
    expect(_fotos(tester), containsAll(_fotosEsperadas(vm)));

    final boton = find.byKey(const ValueKey('otra-propuesta'));
    await tester.ensureVisible(boton);
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();

    expect(vm.indiceAlternativa, 1);
    expect(vm.propuestaActual, isNot(primero));
    expect(engine.llamadas, 1, reason: 'no recalcula el motor');
    expect(find.text('Propuesta 2'), findsOneWidget);
    expect(find.textContaining('Fecha: 2026-11-22'), findsWidgets);
    expect(find.textContaining('Ocasión: Universidad'), findsWidgets);
    expect(find.textContaining('Clima: Templado'), findsWidgets);
    expect(_fotos(tester), containsAll(_fotosEsperadas(vm)));
    expect(vm.inventarioCambio, isFalse);
  });

  testWidgets('RF-313: agotamiento deshabilita el botón y avisa', (
    tester,
  ) async {
    final vm = OutfitResultsViewModel(
      contexto: OutfitContext(
        uid: 'u-1',
        fecha: DateTime(2026, 11, 22),
        ocasion: 'universidad',
        clima: 'templado',
        prendasElegibles: <Garment>[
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
        ],
      ),
    );
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(vm.propuestas, hasLength(2));
    expect(vm.agotado, isFalse);
    final boton = find.byKey(const ValueKey('otra-propuesta'));
    await tester.ensureVisible(boton);
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();

    expect(vm.agotado, isTrue);
    expect(find.text('No hay más alternativas'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(boton).onPressed, isNull);
    final indice = vm.indiceAlternativa;
    await tester.tap(boton, warnIfMissed: false);
    expect(vm.indiceAlternativa, indice);
  });

  testWidgets(
    'RF-312: fotos por ID, categoría, contexto, consejo y opcionales',
    (tester) async {
      final vm = OutfitResultsViewModel(
        contexto: _contexto(
          _inventario(accesorio: true),
          incluirAccesorios: true,
        ),
      );
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
      expect(find.text('¿Por qué este look?'), findsOneWidget);
      expect(find.textContaining('Reglas v'), findsNothing);
      expect(find.textContaining('Categoría:'), findsWidgets);
      // TASK-044/DIS: el accesorio se identifica por rol y subtipo; no se
      // repite «Categoría: Accesorios» debajo de su tarjeta.
      expect(find.textContaining('Categoría: Accesorios'), findsNothing);
      expect(find.text('Consejo de maquillaje'), findsOneWidget);
      expect(find.text(vm.propuestaActual!.consejoMaquillaje), findsOneWidget);
      expect(find.byKey(const ValueKey('consejo-maquillaje')), findsOneWidget);
      expect(find.text('Accesorio'), findsOneWidget);
      expect(_fotos(tester), containsAll(_fotosEsperadas(vm)));
      expect(
        _fotos(tester)
            .every((url) => url.startsWith('https://fotos.stylemate.test/')),
        isTrue,
      );
    },
  );

  testWidgets('RF-312: accesorio ausente si no se habilitó', (tester) async {
    final vm = OutfitResultsViewModel(
      contexto: _contexto(_inventario(accesorio: true)),
    );
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(vm.estado, EstadoResultados.listo);
    expect(find.text('Accesorio'), findsNothing);
    expect(find.text('Cartera'), findsNothing);
  });

  testWidgets('Otro look avanza en memoria sin recalcular ni registrar uso', (
    tester,
  ) async {
    final engine = _EngineConConteo();
    final vm = OutfitResultsViewModel(
      contexto: _contexto(_inventario()),
      engine: engine,
      semilla: 3,
    );
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();
    expect(engine.llamadas, 1);

    final propuestas = vm.propuestas;
    final botonOtra = find.byKey(const ValueKey('otra-propuesta'));
    await tester.ensureVisible(botonOtra);
    await tester.pumpAndSettle();
    await tester.tap(botonOtra);
    await tester.pumpAndSettle();
    expect(vm.indiceAlternativa, 1);

    // Contrato v6: sin cambios no se ofrece «Restablecer» y el motor no se
    // vuelve a invocar al recorrer las alternativas ya calculadas.
    expect(engine.llamadas, 1);
    expect(vm.propuestas, propuestas);
    expect(find.byKey(const ValueKey('restablecer-look')), findsNothing);
    // Con una sola propuesta el recorrido se agota en la primera alternativa.
    expect(vm.agotado, isTrue);
  });

  testWidgets('P19 conserva la flecha y no añade navegación propia', (
    tester,
  ) async {
    final vm = OutfitResultsViewModel(contexto: _contexto(_inventario()));
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    final flecha = find.byKey(const ValueKey('volver-generar-outfit'));
    expect(flecha, findsOneWidget);
    expect(find.bySemanticsLabel('Volver'), findsOneWidget);
    expect(tester.getSize(flecha).height, greaterThanOrEqualTo(48));
    expect(find.text('Perfil'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
