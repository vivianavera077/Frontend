import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fake_history_service.dart';

void main() {
  group('M6 — ViewModel del historial', () {
    test('carga, vacío y reintento conservan el mensaje real', () async {
      final servicio = FakeHistoryService();
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();
      expect(vm.estado, EstadoCargaHistorial.vacio);

      servicio.outfits = <ResumenOutfitHistorial>[resumenDePrueba()];
      await vm.cargar();
      expect(vm.estado, EstadoCargaHistorial.listo);
      expect(vm.outfits, hasLength(1));

      servicio.fallarOperacion = 'cargar';
      await vm.cargar();
      expect(vm.estado, EstadoCargaHistorial.error);
      expect(vm.mensajeError, HistoryMessages.generic);

      servicio.fallarOperacion = null;
      await vm.cargar();
      expect(vm.estado, EstadoCargaHistorial.listo);
    });

    test('anti-doble toque: un solicitudId produce un solo evento', () async {
      final servicio = FakeHistoryService();
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();

      final primera = vm.registrarUso(
        outfitId: 'o-1',
        fechaUso: '2026-11-12',
        solicitudId: 'solicitud-unica',
        hoy: '2026-11-14',
      );
      final segunda = vm.registrarUso(
        outfitId: 'o-1',
        fechaUso: '2026-11-12',
        solicitudId: 'solicitud-unica',
        hoy: '2026-11-14',
      );
      await Future.wait<void>(<Future<void>>[primera, segunda]);

      expect(servicio.usos, hasLength(1));
      expect(servicio.usos.single.solicitudId, 'solicitud-unica');
      expect(vm.aviso, contains('Uso registrado el 12 de noviembre de 2026'));
      expect(vm.enCurso('uso:solicitud-unica'), isFalse);
    });

    test('duplicado anuncia la fecha ya registrada sin sumar', () async {
      final servicio = FakeHistoryService()..duplicadoAlUsar = true;
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();
      await vm.registrarUso(
        outfitId: 'o-1',
        fechaUso: '2026-11-12',
        solicitudId: 's-1',
        hoy: '2026-11-14',
      );
      expect(servicio.usos, hasLength(1));
      expect(vm.aviso, HistoryMessages.duplicado);
      expect(vm.aviso, isNot(contains('Uso registrado')));
    });

    test('corregir y deshacer avisan del efecto estadístico', () async {
      final servicio = FakeHistoryService();
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();
      await vm.corregirUso(
        eventoId: 'e-1',
        fechaUso: '2026-11-10',
        hoy: '2026-11-14',
      );
      expect(servicio.usosCorregidos, <String>['e-1|2026-11-10']);
      expect(vm.aviso, contains('se recalcularon'));

      await vm.deshacerUso('e-1');
      expect(servicio.usosDeshechos, <String>['e-1']);
      expect(vm.aviso, contains('Uso deshecho'));
    });

    test(
      'planificar no registra uso; mover y cancelar no tocan eventos',
      () async {
        final servicio = FakeHistoryService();
        final vm = HistorialViewModel(service: servicio);
        await vm.cargar();
        await vm.crearPlan(
          outfitId: 'o-1',
          fecha: '2026-11-20',
          hoy: '2026-11-14',
          solicitudId: 'p-1',
        );
        expect(servicio.planesCreados, <String>['o-1|2026-11-20']);
        expect(servicio.usos, isEmpty);
        expect(vm.aviso, contains('No cuenta como uso'));

        await vm.moverPlan(
          planId: 'plan-1',
          fecha: '2026-11-21',
          hoy: '2026-11-14',
          solicitudId: 'p-2',
        );
        expect(servicio.planesMovidos, <String>['plan-1|2026-11-21']);
        await vm.cancelarPlan(planId: 'plan-1', solicitudId: 'p-3');
        expect(servicio.planesCancelados, <String>['plan-1']);
        expect(servicio.usos, isEmpty);
      },
    );

    test('aviso de repetición es en línea, no bloquea y desaparece', () async {
      final servicio = FakeHistoryService()
        ..repeticion = const RepeticionInfo(
          ultimoUso: '2026-11-10',
          avisar: true,
          umbralDias: 7,
        );
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();
      await vm.verificarRepeticion(outfitId: 'o-1');
      expect(servicio.repeticionLlamadas, 1);
      expect(vm.avisoRepeticion, contains('10 de noviembre de 2026'));
      expect(vm.avisoRepeticion, contains('Puedes usarlo de nuevo'));

      // El aviso no impide la acción de origen.
      await vm.crearPlan(
        outfitId: 'o-1',
        fecha: '2026-11-20',
        hoy: '2026-11-14',
        solicitudId: 'p-1',
      );
      expect(servicio.planesCreados, hasLength(1));

      servicio.repeticion = const RepeticionInfo(avisar: false, umbralDias: 7);
      await vm.verificarRepeticion(outfitId: 'o-1');
      expect(vm.avisoRepeticion, isNull);
    });

    test(
      'fallo de acción conserva clave para reabrir la confirmación',
      () async {
        final servicio = FakeHistoryService();
        final vm = HistorialViewModel(service: servicio);
        await vm.cargar();
        servicio.fallarOperacion = 'deshacer';
        await vm.deshacerUso('e-1');
        expect(vm.claveConError, 'deshacer:e-1');
        expect(vm.mensajeErrorAccion, HistoryMessages.generic);
      },
    );

    test('miniaturas y contexto se resuelven del inventario propio', () async {
      final servicio = FakeHistoryService()
        ..outfits = <ResumenOutfitHistorial>[
          resumenDePrueba(
            miniaturaIds: const <String>['g-1', 'g-1', 'g-2', 'g-3', 'g-4'],
          ),
        ];
      final vm = HistorialViewModel(
        service: servicio,
        inventario: inventarioDePrueba(),
      );
      await vm.cargar();
      expect(vm.miniaturasDe(vm.outfits.single), hasLength(4));
      expect(vm.fotoDe('g-1'), contains('https://ejemplo.invalid'));
      expect(vm.etiquetaDe('g-1'), 'Prenda g-1');
      expect(vm.sigueDisponible('g-1'), isTrue);
      expect(vm.sigueDisponible('desconocida'), isFalse);
      expect(
        vm.contextoDe(vm.outfits.single),
        contains('Ocasión: Universidad'),
      );
      expect(vm.contextoDe(vm.outfits.single), contains('Clima: Templado'));

      final sinInventario = <String, Garment>{};
      vm.actualizarInventario(sinInventario);
      expect(vm.sigueDisponible('g-1'), isFalse);
    });
  });
}
