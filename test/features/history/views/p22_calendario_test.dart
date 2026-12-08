import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/views/history_calendar_screen.dart';
import 'package:stylemate/features/history/widgets/history_widgets.dart';

import '../support/fake_history_service.dart';

Widget _app(HistorialViewModel vm, {VoidCallback? onVerGuardados}) =>
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: Scaffold(
        body: ListenableBuilder(
          listenable: vm,
          builder: (_, _) => HistoryCalendarScreen(
            viewModel: vm,
            onAbrirDetalle: (_) {},
            onVerGuardados: onVerGuardados ?? () {},
          ),
        ),
      ),
    );

void main() {
  group('P22 — calendario local y accesible (RF-605/606/607)', () {
    Future<HistorialViewModel> conDatos(FakeHistoryService servicio) async {
      final hoy = FechaCivil.hoy();
      final plan = FechaCivil.aTexto(DateTime(hoy.year, hoy.month, 20));
      final uso = FechaCivil.aTexto(DateTime(hoy.year, hoy.month, 18));
      servicio.outfits = <ResumenOutfitHistorial>[
        resumenDePrueba(
          id: 'o-1',
          estado: EstadoHistorial.usado,
          ultimoUso: uso,
          planes: <String>[plan],
          eventos: <EventoUso>[
            EventoUso(id: 'e-1', outfitId: 'o-1', fechaUso: uso),
          ],
        ),
      ];
      servicio.planes = <PlanOutfit>[
        PlanOutfit(id: 'p-1', outfitId: 'o-1', fecha: plan),
      ];
      final vm = HistorialViewModel(
        service: servicio,
        inventario: inventarioDePrueba(),
      );
      await vm.cargar();
      return vm;
    }

    testWidgets('mes con encabezados de lunes, indicadores y leyenda', (
      tester,
    ) async {
      final vm = await conDatos(FakeHistoryService());
      await tester.pumpWidget(_app(vm));

      expect(find.byKey(const ValueKey('calendario-mes')), findsOneWidget);
      expect(find.byKey(const ValueKey('calendario-anterior')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('calendario-siguiente')),
        findsOneWidget,
      );
      expect(find.text('L'), findsOneWidget);
      expect(find.text('M'), findsOneWidget);
      expect(find.text('X'), findsOneWidget);
      final hoy = FechaCivil.hoy();
      final plan = FechaCivil.aTexto(DateTime(hoy.year, hoy.month, 20));
      final uso = FechaCivil.aTexto(DateTime(hoy.year, hoy.month, 18));
      expect(find.byKey(ValueKey('celda-$plan')), findsOneWidget);
      expect(find.byKey(ValueKey('celda-$uso')), findsOneWidget);
      expect(find.byType(IndicadorCalendario), findsWidgets);
      expect(find.textContaining('Planificado'), findsWidgets);
      expect(find.text('Usado'), findsOneWidget);
      expect(
        find.text('Las fechas se muestran según tu dispositivo.'),
        findsNothing,
      );
      expect(find.text('Hoy'), findsNothing);
      expect(find.text('Año anterior'), findsNothing);
      expect(find.text('Año siguiente'), findsNothing);
    });

    testWidgets('seleccionar día abre plano con plan y uso separados', (
      tester,
    ) async {
      final vm = await conDatos(FakeHistoryService());
      await tester.pumpWidget(_app(vm));
      final hoy = FechaCivil.hoy();
      final plan = FechaCivil.aTexto(DateTime(hoy.year, hoy.month, 20));
      final uso = FechaCivil.aTexto(DateTime(hoy.year, hoy.month, 18));

      await tester.tap(find.byKey(ValueKey('celda-$plan')));
      await tester.pumpAndSettle();
      expect(
        find.text('Outfits del ${FechaCivil.legible(plan)}'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('fila-dia-plan-o-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('mover-plan-p-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('cancelar-plan-p-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('fila-dia-uso-o-1')), findsNothing);

      await tester.tap(find.byKey(ValueKey('celda-$uso')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('fila-dia-uso-o-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('corregir-uso-e-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('deshacer-uso-e-1')), findsOneWidget);
    });

    testWidgets('día sin datos ofrece ir a guardados, no error', (
      tester,
    ) async {
      final vm = await conDatos(FakeHistoryService());
      var guardados = 0;
      await tester.pumpWidget(_app(vm, onVerGuardados: () => guardados++));
      final hoy = FechaCivil.hoy();
      final libre = FechaCivil.aTexto(DateTime(hoy.year, hoy.month, 2));
      await tester.tap(find.byKey(ValueKey('celda-$libre')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('dia-sin-datos')), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('ver-guardados-dia')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ver-guardados-dia')));
      expect(guardados, 1);
    });

    testWidgets('vista semana: siete filas de ancho completo y 48 px', (
      tester,
    ) async {
      final vm = await conDatos(FakeHistoryService());
      await tester.pumpWidget(_app(vm));
      await tester.tap(find.byKey(const ValueKey('calendario-semana')));
      await tester.pumpAndSettle();
      final celdas = find.byWidgetPredicate(
        (widget) =>
            widget is GestureDetector &&
            widget.key is ValueKey<String> &&
            (widget.key as ValueKey<String>).value.startsWith('celda-'),
      );
      expect(celdas, findsNWidgets(7));
      for (final elemento in celdas.evaluate().toList()) {
        final celda = elemento.widget as GestureDetector;
        expect(celda.behavior, HitTestBehavior.opaque);
      }
      final contenedores = find.descendant(
        of: celdas.first,
        matching: find.byType(Container),
      );
      expect(
        tester.widget<Container>(contenedores.first).constraints?.maxHeight,
        48,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('navegación cambia el periodo sin UTC', (tester) async {
      final vm = await conDatos(FakeHistoryService());
      await tester.pumpWidget(_app(vm));
      final antes = find.textContaining('de ${FechaCivil.hoy().year}');
      expect(antes, findsWidgets);
      await tester.tap(find.byKey(const ValueKey('calendario-siguiente')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('calendario-siguiente')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('error del calendario con reintento', (tester) async {
      final servicio = FakeHistoryService()..fallarOperacion = 'cargar';
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();
      await tester.pumpWidget(_app(vm));
      expect(find.text('No pudimos cargar tu calendario'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('reintentar-calendario')),
        findsOneWidget,
      );
    });

    testWidgets('celda mensual compacta conserva área táctil de 48 px', (
      tester,
    ) async {
      final vm = await conDatos(FakeHistoryService());
      await tester.pumpWidget(_app(vm));
      final hoy = FechaCivil.hoy();
      final plan = FechaCivil.aTexto(DateTime(hoy.year, hoy.month, 20));

      final area = tester.getSize(find.byKey(ValueKey('celda-$plan')));
      final cuadro = tester.getSize(find.byKey(ValueKey('cuadro-$plan')));
      expect(area.height, 48);
      expect(cuadro.width, lessThanOrEqualTo(28));
      expect(cuadro.height, lessThanOrEqualTo(28));
      expect(cuadro.width, lessThan(area.width));
      expect(cuadro.height, lessThan(area.height));
    });

    testWidgets('selector: Semana antes que Mes y segmentos iguales', (
      tester,
    ) async {
      final vm = await conDatos(FakeHistoryService());
      await tester.pumpWidget(_app(vm));
      final semana = find.byKey(const ValueKey('calendario-semana'));
      final mes = find.byKey(const ValueKey('calendario-mes'));
      expect(semana, findsOneWidget);
      expect(mes, findsOneWidget);
      expect(tester.getTopLeft(semana).dx, lessThan(tester.getTopLeft(mes).dx));
      expect(tester.getSize(semana).width, tester.getSize(mes).width);
      expect(tester.getSize(semana).height, 48);
      expect(tester.getSize(mes).height, 48);
    });

    testWidgets('leyenda: contorno planificado, relleno usado y cuadrado', (
      tester,
    ) async {
      final vm = await conDatos(FakeHistoryService());
      await tester.pumpWidget(_app(vm));
      final leyenda = find.byKey(const ValueKey('calendario-leyenda'));
      expect(leyenda, findsOneWidget);
      for (final texto in <String>['Planificado', 'Usado', 'Sin eventos']) {
        expect(
          find.descendant(of: leyenda, matching: find.text(texto)),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(
          of: leyenda,
          matching: find.byKey(const ValueKey('indicador-planificado')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: leyenda,
          matching: find.byKey(const ValueKey('indicador-usado')),
        ),
        findsOneWidget,
      );
    });

    testWidgets('segmentos del historial con tipografía uniforme', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: Scaffold(
            body: Row(
              children: [
                for (final (clave, etiqueta) in <(String, String)>[
                  ('seg-historial', 'Historial'),
                  ('seg-calendario', 'Calendario'),
                  ('seg-estadisticas', 'Estadísticas'),
                ])
                  Expanded(
                    child: HistorialSegmento(
                      clave: clave,
                      etiqueta: etiqueta,
                      seleccionado: clave == 'seg-calendario',
                      onTap: () {},
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      for (final etiqueta in <String>[
        'Historial',
        'Calendario',
        'Estadísticas',
      ]) {
        final texto = tester.widget<Text>(find.text(etiqueta));
        expect(texto.style?.fontSize, 12);
        expect(
          find.ancestor(
            of: find.text(etiqueta),
            matching: find.byType(FittedBox),
          ),
          findsNothing,
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin desbordes a 320 dp en mes y semana', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final vm = await conDatos(FakeHistoryService());
      await tester.pumpWidget(_app(vm));
      expect(tester.takeException(), isNull);

      final hoy = FechaCivil.hoy();
      final plan = FechaCivil.aTexto(DateTime(hoy.year, hoy.month, 20));
      expect(tester.getSize(find.byKey(ValueKey('celda-$plan'))).height, 48);
      expect(
        tester.getSize(find.byKey(ValueKey('cuadro-$plan'))).width,
        lessThanOrEqualTo(28),
      );

      await tester.tap(find.byKey(const ValueKey('calendario-semana')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
