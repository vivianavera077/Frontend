import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/stats/view_models/estadisticas_view_model.dart';
import 'package:stylemate/features/stats/views/estadisticas_tab.dart';

import '../support/fake_stats_service.dart';

Future<EstadisticasViewModel> _vmConDatos() async {
  final vm = EstadisticasViewModel(
    service: FakeStatsService(snapshot: snapshotDePrueba()),
    hoy: '2026-11-28',
  );
  await vm.cargar();
  return vm;
}

Widget _app(EstadisticasViewModel vm, {VoidCallback? onVerGuardados}) =>
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: Scaffold(
        body: EstadisticasTab(viewModel: vm, onVerGuardados: onVerGuardados),
      ),
    );

void main() {
  testWidgets(
    'P23 agrupa «Tu armario hoy» y «En el periodo» sin cifras ficticias',
    (tester) async {
      final vm = await _vmConDatos();
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      expect(find.text('Tu armario hoy'), findsOneWidget);
      expect(find.text('En el periodo'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('stats-prendas-actuales')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('stats-outfits-guardados')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('stats-usados-distintos')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('stats-registros-uso')), findsOneWidget);
      expect(find.text('12'), findsWidgets);
      expect(find.text('5'), findsWidgets);
      expect(
        find.textContaining('Total actual · no cambia con el filtro'),
        findsWidgets,
      );
      expect(find.textContaining('Actualizado el'), findsOneWidget);
      expect(find.text('Últimos 30 días'), findsWidgets);
      expect(tester.takeException(), isNull);
      vm.dispose();
    },
  );

  testWidgets('los filtros son los acordados y el periodo visible cambia', (
    tester,
  ) async {
    final vm = await _vmConDatos();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    for (final clave in <String>[
      'stats-7',
      'stats-30',
      'stats-90',
      'stats-personalizado',
    ]) {
      expect(find.byKey(ValueKey(clave)), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('stats-7')));
    await tester.pumpAndSettle();
    expect(find.text('Últimos 7 días'), findsWidgets);
    expect(find.text('Últimos 30 días'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('stats-personalizado')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('stats-desde')), findsOneWidget);
    expect(find.byKey(const ValueKey('stats-hasta')), findsOneWidget);
    expect(find.byKey(const ValueKey('stats-aplicar')), findsOneWidget);
    vm.dispose();
  });

  testWidgets('rotación y gráficos llevan título, valor, leyenda y Semantics', (
    tester,
  ) async {
    final vm = await _vmConDatos();
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('stats-rotacion-valor')), findsOneWidget);
    expect(find.text('75 %'), findsWidgets);
    expect(find.text('3 de 4 outfits guardados'), findsOneWidget);
    expect(find.text('Usados'), findsOneWidget);
    expect(find.text('Sin usar'), findsOneWidget);

    for (final titulo in <String>[
      'Categorías frecuentes',
      'Más usadas',
      'Menos usadas',
      'Colores registrados',
      'Colores usados',
      'Estilos de outfits usados',
      'Ocasiones de outfits usados',
    ]) {
      expect(find.text(titulo), findsOneWidget);
    }
    expect(find.text('Vestido verde'), findsOneWidget);
    expect(find.text('0 usos en el periodo · Menos usadas'), findsOneWidget);

    final barreras = find.bySemanticsLabel(RegExp('Categoría|Pantalón'));
    expect(barreras, findsWidgets);
    expect(find.bySemanticsLabel(RegExp('Rotación 75 %')), findsWidgets);
    handle.dispose();
    vm.dispose();
  });

  testWidgets('tope de seis barras con «Otros (N)» y suma cuadrada', (
    tester,
  ) async {
    final categorias = <Map<String, dynamic>>[
      for (var i = 1; i <= 9; i++)
        <String, dynamic>{'categoria': 'Categoría $i', 'usos': i},
    ];
    final vm = EstadisticasViewModel(
      service: FakeStatsService(
        snapshot: snapshotDePrueba(categorias: categorias),
      ),
      hoy: '2026-11-28',
    );
    await vm.cargar();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(find.text('Otros (6)'), findsOneWidget);
    expect(find.text('9 usos'), findsOneWidget);
    vm.dispose();
  });

  testWidgets('colores registrados y usados son dos series separadas', (
    tester,
  ) async {
    final vm = await _vmConDatos();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(find.text('Colores registrados: 9 prendas'), findsOneWidget);
    expect(find.text('Colores usados: 2 prendas'), findsOneWidget);
    expect(find.text('Sin usos en el periodo: Negro.'), findsOneWidget);
    expect(find.text('#1A237E'), findsNWidgets(2));
    vm.dispose();
  });

  testWidgets('el glosario explica uso real, guardado, planeado y rotación', (
    tester,
  ) async {
    final vm = await _vmConDatos();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('stats-glosario')), findsOneWidget);
    await tester.ensureVisible(find.text('¿Qué significan estas cifras?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('¿Qué significan estas cifras?'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Un uso real es un evento que confirmaste: usaste ese outfit. '
        'Guardarlo o planificarlo no cuenta como uso.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Sigue siendo un plan'), findsOneWidget);
    expect(find.textContaining('la rotación es 0 %'), findsOneWidget);
    vm.dispose();
  });

  testWidgets('una salvaguarda de rotación no dibuja un arco recortado', (
    tester,
  ) async {
    final vm = EstadisticasViewModel(
      service: FakeStatsService(
        snapshot: snapshotDePrueba(usados: 9, rotacion: 225),
      ),
      hoy: '2026-11-28',
    );
    await vm.cargar();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(find.text('225 %'), findsWidgets);
    expect(
      find.byKey(const ValueKey('stats-rotacion-incoherente')),
      findsOneWidget,
    );
    expect(find.text('Revisa tus outfits guardados.'), findsOneWidget);
    vm.dispose();
  });
}
