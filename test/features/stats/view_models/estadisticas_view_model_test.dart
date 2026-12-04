import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/stats/data/stats_service.dart';
import 'package:stylemate/features/stats/models/stats_models.dart';
import 'package:stylemate/features/stats/view_models/estadisticas_view_model.dart';

import '../support/fake_stats_service.dart';

void main() {
  const hoy = '2026-11-28';

  test(
    'la apertura consulta una sola vez y expone el total del inventario',
    () async {
      final llamadas = <Map<String, String>>[];
      final vm = EstadisticasViewModel(
        service: FakeStatsService(
          snapshot: snapshotDePrueba(),
          llamadas: llamadas,
        ),
        hoy: hoy,
      );
      expect(vm.estado, EstadoCargaEstadisticas.cargando);
      await vm.cargar();
      await vm.cargar();

      expect(llamadas, hasLength(1));
      expect(llamadas.single['hoy'], hoy);
      expect(llamadas.single['desde'], '2026-10-30');
      expect(llamadas.single['hasta'], hoy);
      expect(vm.estado, EstadoCargaEstadisticas.listo);
      expect(vm.snapshot!.totales.prendasActuales, 12);
      expect(vm.periodoVisible, 'Últimos 30 días');
      expect(vm.actualizadoTexto, contains('Actualizado el 28/11/2026'));
      vm.dispose();
    },
  );

  test(
    'cambiar de filtro recalcula la ventana y no duplica la consulta',
    () async {
      final llamadas = <Map<String, String>>[];
      final vm = EstadisticasViewModel(
        service: FakeStatsService(
          snapshot: snapshotDePrueba(),
          llamadas: llamadas,
        ),
        hoy: hoy,
      );
      await vm.cargar();
      await vm.seleccionarPreset(TipoPeriodoStats.siete);
      await vm.seleccionarPreset(TipoPeriodoStats.siete);

      expect(llamadas, hasLength(2));
      expect(llamadas.last['desde'], '2026-11-22');
      expect(vm.tipo, TipoPeriodoStats.siete);
      expect(vm.periodoVisible, 'Últimos 7 días');
      vm.dispose();
    },
  );

  test('doble toque mientras carga no envía dos peticiones', () async {
    final puerta = Completer<void>();
    final llamadas = <Map<String, String>>[];
    final vm = EstadisticasViewModel(
      service: FakeStatsService(
        snapshot: snapshotDePrueba(),
        llamadas: llamadas,
        alConsultar: () => puerta.future,
      ),
      hoy: hoy,
    );
    final primera = vm.cargar();
    final segunda = vm.actualizar();
    puerta.complete();
    await Future.wait(<Future<void>>[primera, segunda]);

    expect(llamadas, hasLength(1));
    vm.dispose();
  });

  test(
    'el rango inválido conserva el último periodo válido y no consulta',
    () async {
      final llamadas = <Map<String, String>>[];
      final vm = EstadisticasViewModel(
        service: FakeStatsService(
          snapshot: snapshotDePrueba(),
          llamadas: llamadas,
        ),
        hoy: hoy,
      );
      await vm.cargar();
      vm.seleccionarPersonalizado();
      vm.cambiarDesde('2026-11-20');
      vm.cambiarHasta('2026-11-02');

      expect(vm.puedeAplicar, isFalse);
      final periodoAntes = vm.periodoVisible;
      await vm.aplicarPersonalizado();

      expect(
        vm.mensajeValidacion,
        'La fecha de inicio no puede ser posterior a la fecha de fin.',
      );
      expect(vm.periodoVisible, periodoAntes);
      expect(llamadas, hasLength(1));
      expect(vm.snapshot!.totales.eventosUso, 5);
      vm.dispose();
    },
  );

  test(
    'aplicar un rango válido envía desde/hasta y actualiza el rótulo',
    () async {
      final llamadas = <Map<String, String>>[];
      final vm = EstadisticasViewModel(
        service: FakeStatsService(
          snapshot: snapshotDePrueba(),
          llamadas: llamadas,
        ),
        hoy: hoy,
      );
      await vm.cargar();
      vm.seleccionarPersonalizado();
      vm.cambiarDesde('2026-11-02');
      vm.cambiarHasta('2026-11-20');
      await vm.aplicarPersonalizado();

      expect(llamadas.last['desde'], '2026-11-02');
      expect(llamadas.last['hasta'], '2026-11-20');
      expect(vm.periodoVisible, 'Del 02/11/2026 al 20/11/2026');
      expect(vm.mensajeValidacion, isNull);
      vm.dispose();
    },
  );

  test(
    'un periodo sin usos mantiene las cifras reales del inventario',
    () async {
      final vm = EstadisticasViewModel(
        service: FakeStatsService(
          snapshot: snapshotDePrueba(
            prendas: 4,
            guardados: 1,
            usados: 0,
            eventos: 0,
            rotacion: 0,
            estado: 'vacio',
          ),
        ),
        hoy: hoy,
      );
      await vm.cargar();
      expect(vm.estado, EstadoCargaEstadisticas.vacio);
      expect(vm.snapshot!.totales.prendasActuales, 4);
      expect(vm.snapshot!.sinUsos, isTrue);
      vm.dispose();
    },
  );

  test(
    'el error conserva datos anteriores y reintenta con el mismo filtro',
    () async {
      final llamadas = <Map<String, String>>[];
      final servicio = FakeStatsService(
        snapshot: snapshotDePrueba(),
        llamadas: llamadas,
      );
      final vm = EstadisticasViewModel(service: servicio, hoy: hoy);
      await vm.cargar();

      servicio.error = const StatsServiceException(StatsMessages.connection);
      await vm.actualizar();
      expect(vm.estado, EstadoCargaEstadisticas.error);
      expect(vm.mensajeError, StatsMessages.connection);
      expect(vm.datosAnteriores, isTrue);
      expect(vm.snapshot, isNotNull);

      servicio.error = null;
      await vm.reintentar();
      expect(vm.estado, EstadoCargaEstadisticas.listo);
      expect(vm.datosAnteriores, isFalse);
      expect(llamadas, hasLength(3));
      expect(llamadas.last['desde'], llamadas.first['desde']);
      vm.dispose();
    },
  );

  test('un error sin datos no deja cifras visibles', () async {
    final vm = EstadisticasViewModel(
      service: FakeStatsService(
        error: const StatsServiceException(StatsMessages.generic),
      ),
      hoy: hoy,
    );
    await vm.cargar();
    expect(vm.estado, EstadoCargaEstadisticas.error);
    expect(vm.snapshot, isNull);
    expect(vm.datosAnteriores, isFalse);
    vm.dispose();
  });

  test('sesión vencida retira las cifras de la identidad anterior', () async {
    final servicio = FakeStatsService(snapshot: snapshotDePrueba());
    final vm = EstadisticasViewModel(service: servicio, hoy: hoy);
    await vm.cargar();
    expect(vm.snapshot, isNotNull);

    servicio.error = const StatsServiceException(
      StatsMessages.sesionVencida,
      sesionVencida: true,
    );
    await vm.actualizar();
    expect(vm.snapshot, isNull);
    expect(vm.datosAnteriores, isFalse);
    expect(vm.mensajeError, StatsMessages.sesionVencida);
    vm.dispose();
  });

  test('limpiar por cambio de cuenta retira el estado privado', () async {
    final vm = EstadisticasViewModel(
      service: FakeStatsService(snapshot: snapshotDePrueba()),
      hoy: hoy,
    );
    await vm.cargar();
    vm.limpiarPorCambioDeCuenta();
    expect(vm.snapshot, isNull);
    expect(vm.estado, EstadoCargaEstadisticas.cargando);
    vm.dispose();
  });
}
