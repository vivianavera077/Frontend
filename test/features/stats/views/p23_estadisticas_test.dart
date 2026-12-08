import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/stats/models/stats_models.dart';
import 'package:stylemate/features/stats/view_models/estadisticas_view_model.dart';
import 'package:stylemate/features/stats/views/estadisticas_tab.dart';
import 'package:stylemate/features/stats/widgets/stats_widgets.dart';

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
    'P23 agrupa «Tu armario actual» y «En el periodo» sin cifras ficticias',
    (tester) async {
      final vm = await _vmConDatos();
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      expect(find.text('Tu armario actual'), findsOneWidget);
      expect(find.text('Tu armario hoy'), findsNothing);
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
        findsNothing,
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

  testWidgets(
    'TASK-144: Aplicar oculta las fechas y Personalizado las reabre precargadas',
    (tester) async {
      final llamadas = <Map<String, String>>[];
      final vm = EstadisticasViewModel(
        service: FakeStatsService(
          snapshot: snapshotDePrueba(),
          llamadas: llamadas,
        ),
        hoy: '2026-11-28',
      );
      await vm.cargar();
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      // Primer toque: el recuadro aparece con la ventana vigente precargada.
      await tester.tap(find.byKey(const ValueKey('stats-personalizado')));
      await tester.pumpAndSettle();
      expect(find.text('Desde: 30/10/2026'), findsOneWidget);
      expect(find.text('Hasta: 28/11/2026'), findsOneWidget);

      // Se elige un rango válido (sin abrir el selector de fecha del sistema)
      // y se aplica: el resumen queda y los campos desaparecen.
      vm.cambiarDesde('2026-11-01');
      vm.cambiarHasta('2026-11-28');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('stats-aplicar')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('stats-desde')), findsNothing);
      expect(find.byKey(const ValueKey('stats-hasta')), findsNothing);
      expect(find.byKey(const ValueKey('stats-aplicar')), findsNothing);
      expect(find.text('Del 01/11/2026 al 28/11/2026'), findsWidgets);
      expect(llamadas.last, <String, String>{
        'desde': '2026-11-01',
        'hasta': '2026-11-28',
        'hoy': '2026-11-28',
      });

      // Volver a pulsar «Personalizado» reabre el recuadro con esas fechas.
      await tester.tap(find.byKey(const ValueKey('stats-personalizado')));
      await tester.pumpAndSettle();
      expect(find.text('Desde: 01/11/2026'), findsOneWidget);
      expect(find.text('Hasta: 28/11/2026'), findsOneWidget);

      // Un preset sigue siendo válido y no deja el recuadro abierto; al volver
      // a Personalizado se precarga la ventana del preset vigente.
      await tester.tap(find.byKey(const ValueKey('stats-7')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('stats-desde')), findsNothing);
      expect(find.text('Últimos 7 días'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('stats-personalizado')));
      await tester.pumpAndSettle();
      expect(find.text('Desde: 22/11/2026'), findsOneWidget);
      expect(find.text('Hasta: 28/11/2026'), findsOneWidget);
      vm.dispose();
    },
  );

  testWidgets('rotación y prendas llevan título, valor, leyenda y Semantics', (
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

    expect(find.text('Más usada'), findsOneWidget);
    expect(find.text('Menos usada'), findsOneWidget);
    expect(find.text('Vestido verde'), findsOneWidget);
    expect(find.text('0 usos en el periodo · Menos usada'), findsOneWidget);
    // Solo se muestra una prenda como más usada.
    expect(find.text('Blusa azul'), findsOneWidget);
    expect(find.text('Pantalón negro'), findsNothing);

    expect(find.bySemanticsLabel(RegExp('Rotación 75 %')), findsWidgets);
    handle.dispose();
    vm.dispose();
  });

  testWidgets('las series retiradas ya no se muestran', (tester) async {
    final vm = await _vmConDatos();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    for (final titulo in <String>[
      'Categorías frecuentes',
      'Colores registrados',
      'Colores usados',
      'Estilos de outfits usados',
      'Ocasiones de outfits usados',
    ]) {
      expect(find.text(titulo), findsNothing, reason: titulo);
    }
    vm.dispose();
  });

  test('menos usadas: solo nunca usadas, hasta 3 y cambia cada día', () {
    final prendas = <UsoPrenda>[
      for (var i = 1; i <= 5; i++)
        UsoPrenda(
          garmentId: 'g-$i',
          nombre: 'Prenda $i',
          categoria: 'blusas-tops',
          usos: 0,
        ),
      const UsoPrenda(
        garmentId: 'g-9',
        nombre: 'Usada',
        categoria: 'blusas-tops',
        usos: 4,
      ),
    ];
    final dia1 = prendasMenosUsadasDelDia(prendas, dia: DateTime(2026, 12, 1));
    final dia2 = prendasMenosUsadasDelDia(prendas, dia: DateTime(2026, 12, 2));

    expect(dia1, hasLength(3));
    expect(dia1.every((prenda) => prenda.usos == 0), isTrue);
    expect(dia1.any((prenda) => prenda.garmentId == 'g-9'), isFalse);
    expect(
      dia1.map((prenda) => prenda.garmentId).toList(),
      isNot(equals(dia2.map((prenda) => prenda.garmentId).toList())),
    );
    expect(prendasMenosUsadasDelDia(prendas, dia: DateTime(2026, 12, 1)), dia1);
  });

  testWidgets('el glosario solo explica las métricas que permanecen', (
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
        'Una combinación que decidiste conservar. Puede no haberse usado nunca.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Sigue siendo un plan'), findsOneWidget);
    expect(find.textContaining('la rotación es 0 %'), findsOneWidget);
    expect(
      find.textContaining('La prenda que aparece en más usos'),
      findsOneWidget,
    );
    expect(find.textContaining('Un uso real es un evento'), findsNothing);
    expect(find.textContaining('El color que guardaste'), findsNothing);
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
