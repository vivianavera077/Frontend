import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/stats/models/stats_models.dart';
import 'package:stylemate/features/stats/view_models/estadisticas_view_model.dart';
import 'package:stylemate/features/stats/views/estadisticas_tab.dart';
import 'package:stylemate/features/stats/widgets/stats_charts.dart';
import 'package:stylemate/features/stats/widgets/stats_widgets.dart';

import '../support/fake_stats_service.dart';

Future<EstadisticasViewModel> _vmConDatos({bool conSerieDiaria = true}) async {
  final vm = EstadisticasViewModel(
    service: FakeStatsService(
      snapshot: snapshotDePrueba(conSerieDiaria: conSerieDiaria),
    ),
    hoy: '2026-11-28',
  );
  await vm.cargar();
  return vm;
}

Widget _app(
  EstadisticasViewModel vm, {
  VoidCallback? onVerGuardados,
  String? Function(String garmentId)? fotoDe,
  String Function(String garmentId)? etiquetaDe,
}) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: Scaffold(
    body: EstadisticasTab(
      viewModel: vm,
      onVerGuardados: onVerGuardados,
      fotoDe: fotoDe,
      etiquetaDe: etiquetaDe,
    ),
  ),
);

List<Map<String, dynamic>> _serieCeros(int dias) => <Map<String, dynamic>>[
  for (var i = 0; i < dias; i++)
    <String, dynamic>{
      'fecha': '2026-11-${(i + 1).toString().padLeft(2, '0')}',
      'usos': 0,
      'planificados': 0,
    },
];

void main() {
  testWidgets('P23: Resumen es el segmento por defecto con KPI y gráfico', (
    tester,
  ) async {
    final vm = await _vmConDatos();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('stats-subtab-resumen')), findsOneWidget);
    expect(find.byKey(const ValueKey('stats-subtab-uso')), findsOneWidget);
    expect(find.text('Tu armario actual'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('stats-prendas-actuales')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('stats-outfits-guardados')),
      findsOneWidget,
    );
    expect(find.text('12'), findsWidgets);
    expect(find.text('Uso del periodo'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('stats-grafico-uso-sin-datos')),
      findsNothing,
    );
    expect(find.text('En el periodo'), findsNothing);
    expect(find.textContaining('Actualizado el'), findsOneWidget);
    expect(find.text('Últimos 30 días'), findsWidgets);
    expect(tester.takeException(), isNull);
    vm.dispose();
  });

  testWidgets('Uso conserva rotación, prendas, glosario y Semantics', (
    tester,
  ) async {
    final vm = await _vmConDatos();
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('stats-subtab-uso')));
    await tester.pumpAndSettle();

    expect(find.text('En el periodo'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('stats-usados-distintos')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('stats-registros-uso')), findsOneWidget);
    expect(find.byKey(const ValueKey('stats-rotacion-valor')), findsOneWidget);
    expect(find.text('75 %'), findsWidgets);
    expect(find.text('3 de 4 outfits guardados usados'), findsOneWidget);
    expect(find.text('Usados'), findsOneWidget);
    expect(find.text('Sin usar'), findsOneWidget);

    // TASK-187: anillo grande (≈220–240 px) y tarjetas destacadas.
    final anillo = tester.getSize(
      find.byKey(const ValueKey('stats-rotacion-anillo')),
    );
    expect(anillo.width, greaterThanOrEqualTo(220));
    expect(anillo.width, lessThanOrEqualTo(240));
    expect(find.byKey(const ValueKey('stats-mas-usada')), findsOneWidget);
    expect(find.byKey(const ValueKey('stats-menos-usada')), findsOneWidget);
    expect(find.text('Más usada'), findsOneWidget);
    expect(find.text('Menos usada'), findsOneWidget);
    expect(find.text('Vestido verde'), findsOneWidget);
    expect(find.text('0 usos'), findsOneWidget);
    // Solo se muestra una prenda como más usada.
    expect(find.text('Blusa azul'), findsOneWidget);
    expect(find.text('Pantalón negro'), findsNothing);

    expect(find.bySemanticsLabel(RegExp('Rotación 75 %')), findsWidgets);
    expect(find.byKey(const ValueKey('stats-glosario')), findsOneWidget);
    handle.dispose();
    vm.dispose();
  });

  testWidgets('TASK-187: Más usada usa la foto real del inventario propio', (
    tester,
  ) async {
    final vm = await _vmConDatos();
    await tester.pumpWidget(
      _app(
        vm,
        fotoDe: (garmentId) =>
            garmentId == 'g-1' ? 'https://ejemplo.invalid/g-1.jpg' : null,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('stats-subtab-uso')));
    await tester.pumpAndSettle();

    final foto = tester.widget<StyleMatePhoto>(find.byType(StyleMatePhoto));
    expect(foto.imageUrl, 'https://ejemplo.invalid/g-1.jpg');
    // La prenda sin foto usa la inicial, no una imagen inventada.
    expect(
      find.byKey(const ValueKey('stats-menos-usada-inicial')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('stats-menos-usada-inicial')))
          .data,
      'V',
    );
    expect(tester.takeException(), isNull);
    vm.dispose();
  });

  testWidgets('TASK-187: sin foto se muestra la inicial de cada prenda', (
    tester,
  ) async {
    final vm = await _vmConDatos();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('stats-subtab-uso')));
    await tester.pumpAndSettle();

    expect(find.byType(StyleMatePhoto), findsNothing);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('stats-mas-usada-inicial')))
          .data,
      'B',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('stats-menos-usada-inicial')))
          .data,
      'V',
    );
    vm.dispose();
  });

  testWidgets('TASK-187: sin prendas las tarjetas informan sin inventar', (
    tester,
  ) async {
    final snapshot = StatsSnapshot.fromJson(<String, dynamic>{
      'totales': <String, dynamic>{
        'prendasActuales': 0,
        'outfitsGuardados': 0,
        'outfitsUsadosDistintos': 0,
        'eventosUso': 1,
        'rotacionPorcentaje': 0,
      },
      'usosPorPrenda': <dynamic>[],
      'menosUsadas': <dynamic>[],
      'periodo': <String, dynamic>{
        'desde': '2026-11-01',
        'hasta': '2026-11-28',
        'dias': 30,
      },
      'estado': 'con-datos',
      'actualizadoEn': '2026-11-28T10:30:00.000Z',
    });
    final vm = EstadisticasViewModel(
      service: FakeStatsService(snapshot: snapshot),
      hoy: '2026-11-28',
    );
    await vm.cargar();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('stats-subtab-uso')));
    await tester.pumpAndSettle();

    expect(
      find.text('Aún no hay prendas usadas en el periodo.'),
      findsOneWidget,
    );
    expect(find.text('No hay prendas sin usar en el periodo.'), findsOneWidget);
    expect(find.byType(StyleMatePhoto), findsNothing);
    expect(tester.takeException(), isNull);
    vm.dispose();
  });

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

    // Cambiar de segmento no pierde el periodo elegido.
    await tester.tap(find.byKey(const ValueKey('stats-subtab-uso')));
    await tester.pumpAndSettle();
    expect(find.text('Últimos 7 días'), findsWidgets);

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
          snapshot: snapshotDePrueba(conSerieDiaria: true),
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

  testWidgets('las series retiradas ya no se muestran', (tester) async {
    final vm = await _vmConDatos();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('stats-subtab-uso')));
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
    await tester.tap(find.byKey(const ValueKey('stats-subtab-uso')));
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
    await tester.tap(find.byKey(const ValueKey('stats-subtab-uso')));
    await tester.pumpAndSettle();

    expect(find.text('225 %'), findsWidgets);
    expect(
      find.byKey(const ValueKey('stats-rotacion-incoherente')),
      findsOneWidget,
    );
    expect(find.text('Revisa tus outfits guardados.'), findsOneWidget);
    vm.dispose();
  });

  test('etiquetas del eje: diarias hasta 7 días y tramos de 7 después', () {
    expect(etiquetasDelEje(0), isEmpty);
    expect(etiquetasDelEje(1), <String>['1']);
    expect(etiquetasDelEje(7), <String>['1', '2', '3', '4', '5', '6', '7']);
    expect(etiquetasDelEje(30), <String>[
      '1-7',
      '8-14',
      '15-21',
      '22-28',
      '29-30',
    ]);
    expect(etiquetasDelEje(90), hasLength(13));
    expect(etiquetasDelEje(90).last, '85-90');
  });

  testWidgets('sin serieDiaria el gráfico informa en vez de inventar línea', (
    tester,
  ) async {
    final vm = await _vmConDatos(conSerieDiaria: false);
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('stats-grafico-uso-sin-datos')),
      findsOneWidget,
    );
    expect(find.text('Uso del periodo'), findsOneWidget);
    expect(tester.takeException(), isNull);
    vm.dispose();
  });

  testWidgets('serie de ceros: línea base plana y semántica sin usos', (
    tester,
  ) async {
    final vm = EstadisticasViewModel(
      service: FakeStatsService(
        snapshot: snapshotDePrueba(
          conSerieDiaria: true,
          serieDiaria: _serieCeros(30),
        ),
      ),
      hoy: '2026-11-28',
    );
    await vm.cargar();
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('stats-grafico-uso-ceros')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('Sin usos en el periodo')),
      findsWidgets,
    );
    expect(
      find.byKey(const ValueKey('stats-grafico-uso-sin-datos')),
      findsNothing,
    );
    handle.dispose();
    vm.dispose();
  });

  testWidgets('el gráfico funciona con un solo punto', (tester) async {
    final vm = EstadisticasViewModel(
      service: FakeStatsService(
        snapshot: snapshotDePrueba(
          conSerieDiaria: true,
          serieDiaria: <Map<String, dynamic>>[
            <String, dynamic>{
              'fecha': '2026-11-28',
              'usos': 2,
              'planificados': 1,
            },
          ],
        ),
      ),
      hoy: '2026-11-28',
    );
    await vm.cargar();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('stats-grafico-uso-sin-datos')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    vm.dispose();
  });

  testWidgets('la pestaña no desborda a 320 dp en Resumen ni en Uso', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final vm = await _vmConDatos();
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('stats-subtab-uso')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    vm.dispose();
  });
}
