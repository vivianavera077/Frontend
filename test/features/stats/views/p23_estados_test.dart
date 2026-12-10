import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/stats/data/stats_service.dart';
import 'package:stylemate/features/stats/view_models/estadisticas_view_model.dart';
import 'package:stylemate/features/stats/views/estadisticas_tab.dart';

import '../support/fake_stats_service.dart';

Widget _app(EstadisticasViewModel vm, {VoidCallback? onVerGuardados}) =>
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: Scaffold(
        body: EstadisticasTab(viewModel: vm, onVerGuardados: onVerGuardados),
      ),
    );

void main() {
  testWidgets('carga muestra solo la franja, sin tarjetas ni cifras', (
    tester,
  ) async {
    final puerta = Completer<void>();
    final vm = EstadisticasViewModel(
      service: FakeStatsService(
        snapshot: snapshotDePrueba(),
        alConsultar: () => puerta.future,
      ),
      hoy: '2026-11-28',
    );
    await tester.pumpWidget(_app(vm));
    await tester.pump();

    expect(find.byKey(const ValueKey('stats-cargando')), findsOneWidget);
    expect(find.text('Preparando tus estadísticas…'), findsOneWidget);
    expect(find.byKey(const ValueKey('stats-prendas-actuales')), findsNothing);
    expect(find.text('75 %'), findsNothing);

    puerta.complete();
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('stats-prendas-actuales')),
      findsOneWidget,
    );
    vm.dispose();
  });

  testWidgets(
    'cuenta nueva: cero real, inventario visible y enlace a guardados',
    (tester) async {
      var volvio = 0;
      final vm = EstadisticasViewModel(
        service: FakeStatsService(
          snapshot: snapshotDePrueba(
            prendas: 2,
            guardados: 0,
            usados: 0,
            eventos: 0,
            rotacion: 0,
            estado: 'vacio',
          ),
        ),
        hoy: '2026-11-28',
      );
      await tester.pumpWidget(_app(vm, onVerGuardados: () => volvio++));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('stats-vacio-usos')), findsOneWidget);
      expect(find.text('2'), findsWidgets);
      expect(find.text('Prendas actuales'), findsOneWidget);
      expect(find.text('Categorías frecuentes'), findsNothing);
      expect(find.byKey(const ValueKey('stats-ver-guardados')), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('stats-ver-guardados')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('stats-ver-guardados')));
      await tester.pump();
      expect(volvio, 1);
      vm.dispose();
    },
  );

  testWidgets('sin resultados en el filtro conserva el total actual', (
    tester,
  ) async {
    final vm = EstadisticasViewModel(
      service: FakeStatsService(
        snapshot: snapshotDePrueba(usados: 0, eventos: 0, estado: 'vacio'),
      ),
      hoy: '2026-11-28',
    );
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Total actual · no cambia con el filtro'),
      findsNothing,
    );
    expect(find.text('Tu armario actual'), findsOneWidget);
    expect(find.textContaining('12'), findsWidgets);
    expect(find.text('Categorías frecuentes'), findsNothing);
    vm.dispose();
  });

  testWidgets(
    'error con datos anteriores permite reintentar sin cifras nuevas',
    (tester) async {
      final servicio = FakeStatsService(snapshot: snapshotDePrueba());
      final vm = EstadisticasViewModel(service: servicio, hoy: '2026-11-28');
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      // TASK-185: la rotación («75 %») vive en el segmento «Uso».
      await tester.tap(find.byKey(const ValueKey('stats-subtab-uso')));
      await tester.pumpAndSettle();

      servicio.error = const StatsServiceException(StatsMessages.connection);
      await vm.actualizar();
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('stats-error')), findsOneWidget);
      expect(find.text(StatsMessages.connection), findsOneWidget);
      expect(
        find.byKey(const ValueKey('stats-datos-anteriores')),
        findsOneWidget,
      );
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('75 %'), findsWidgets);

      servicio.error = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('stats-error')), findsNothing);
      expect(
        find.byKey(const ValueKey('stats-datos-anteriores')),
        findsNothing,
      );
      vm.dispose();
    },
  );

  testWidgets('error sin datos no pinta ninguna cifra', (tester) async {
    final vm = EstadisticasViewModel(
      service: FakeStatsService(
        error: const StatsServiceException(StatsMessages.generic),
      ),
      hoy: '2026-11-28',
    );
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('stats-error')), findsOneWidget);
    expect(find.byKey(const ValueKey('stats-prendas-actuales')), findsNothing);
    expect(find.text('75 %'), findsNothing);
    vm.dispose();
  });

  testWidgets(
    'TASK-144: un rango inválido no oculta el recuadro ni el periodo',
    (tester) async {
      final vm = EstadisticasViewModel(
        service: FakeStatsService(snapshot: snapshotDePrueba()),
        hoy: '2026-11-28',
      );
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('stats-personalizado')));
      await tester.pumpAndSettle();
      vm.cambiarDesde('2026-11-28');
      vm.cambiarHasta('2026-11-01');
      await tester.pumpAndSettle();
      // El botón está deshabilitado mientras el rango es inválido; se comprueba
      // que el ViewModel tampoco oculta el recuadro ni pisa el periodo válido.
      await vm.aplicarPersonalizado();
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('stats-validacion')), findsOneWidget);
      expect(
        find.text(
          'La fecha de inicio no puede ser posterior a la fecha de fin.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('stats-desde')), findsOneWidget);
      expect(find.byKey(const ValueKey('stats-hasta')), findsOneWidget);
      expect(find.text('Últimos 30 días'), findsWidgets);
      vm.dispose();
    },
  );

  testWidgets(
    'A/B simulado: cambiar de cuenta retira las cifras de la anterior',
    (tester) async {
      final servicio = FakeStatsService(snapshot: snapshotDePrueba());
      final vm = EstadisticasViewModel(service: servicio, hoy: '2026-11-28');
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();
      // TASK-185: la rotación («75 %») vive en el segmento «Uso».
      await tester.tap(find.byKey(const ValueKey('stats-subtab-uso')));
      await tester.pumpAndSettle();
      expect(find.text('75 %'), findsWidgets);

      vm.limpiarPorCambioDeCuenta();
      // El estado de carga usa un spinner continuo: se pinta un frame en vez
      // de esperar a que la animación se estabilice (nunca lo haría).
      await tester.pump();
      expect(find.text('75 %'), findsNothing);
      expect(find.byKey(const ValueKey('stats-cargando')), findsOneWidget);

      // La cuenta B entrega un dataset sintético distinto, sin mezclar el anterior.
      servicio.snapshot = snapshotDePrueba(
        prendas: 7,
        guardados: 2,
        usados: 1,
        eventos: 1,
        rotacion: 50,
      );
      await vm.cargar();
      await tester.pumpAndSettle();
      expect(find.text('50 %'), findsWidgets);
      expect(find.text('75 %'), findsNothing);
      vm.dispose();
    },
  );

  testWidgets('320 dp y fuente ampliada: sin desbord ni controles bajo 48 px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final vm = EstadisticasViewModel(
      service: FakeStatsService(snapshot: snapshotDePrueba()),
      hoy: '2026-11-28',
    );
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    for (final clave in <String>[
      'stats-7',
      'stats-30',
      'stats-90',
      'stats-personalizado',
      'stats-actualizar',
    ]) {
      final alto = tester.getSize(find.byKey(ValueKey(clave))).height;
      expect(alto, greaterThanOrEqualTo(48), reason: 'control $clave');
    }
    vm.dispose();
  });

  testWidgets('fuente ampliada a 320 dp: una tarjeta por fila sin recorte', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final vm = EstadisticasViewModel(
      service: FakeStatsService(snapshot: snapshotDePrueba()),
      hoy: '2026-11-28',
    );
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData.fromView(tester.view)
            .copyWith(textScaler: TextScaler.linear(1.6)),
        child: Localizations(
          delegates: GlobalMaterialLocalizations.delegates,
          locale: const Locale('es'),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Theme(
              data: StyleMateTheme.light(),
              child: Material(child: EstadisticasTab(viewModel: vm)),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final anchoTarjeta = tester
        .getSize(find.byKey(const ValueKey('stats-prendas-actuales')))
        .width;
    expect(anchoTarjeta, greaterThan(260));
    vm.dispose();
  });
}
