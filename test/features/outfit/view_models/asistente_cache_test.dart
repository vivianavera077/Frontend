import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';
import '../support/fakes_outfit_engine.dart';

class _Puerto implements AgentRecommendationPort {
  _Puerto({this.respuesta, this.limite, this.pendiente});

  @override
  Future<bool> undoFeedback() async => false;

  AgentRecommendation? respuesta;
  AgentRateLimited? limite;
  Completer<AgentRecommendation?>? pendiente;

  int llamadas = 0;
  final List<Map<String, dynamic>> contextos = <Map<String, dynamic>>[];

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    llamadas++;
    contextos.add(Map<String, dynamic>.from(contexto));
    final limitacion = limite;
    if (limitacion != null) {
      throw limitacion;
    }
    final espera = pendiente;
    if (espera != null) {
      return espera.future;
    }
    return respuesta;
  }

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async => true;

  @override
  Future<bool> resetPreferences() async => true;
}

AgentRecommendation _ejemplo() => AgentRecommendation(
  propuestas: <AgentProposal>[
    AgentProposal(
      propuestaIds: const <String>['top-1', 'pantalon-1', 'z-tenis'],
      explicacion: 'Conjunto formado por tus prendas.',
    ),
  ],
  explicacion: 'Sugerencias ordenadas con tus valoraciones.',
);

OutfitContext _contexto(List<Garment> prendas) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: prendas,
);

Future<OutfitResultsViewModel> _vm(
  _Puerto puerto, {
  WardrobeViewModel? wardrobe,
  DateTime Function()? reloj,
}) async {
  final vm = OutfitResultsViewModel(
    contexto: _contexto(inventarioMotor()),
    agentService: puerto,
    wardrobe: wardrobe,
    reloj: reloj,
  );
  await vm.generar();
  return vm;
}

void main() {
  group('TASK-020 (429) — caché del asistente por contexto', () {
    test(
      'misma firma reutiliza la caché; cambiar prendas pide de nuevo',
      () async {
        final puerto = _Puerto(respuesta: _ejemplo());
        final vm = await _vm(puerto);
        addTearDown(vm.dispose);

        await vm.mejorarConAsistente();
        await vm.mejorarConAsistente();
        expect(puerto.llamadas, 1);
        expect(vm.recomendacionIA, isNotNull);

        final antes = vm.propuestaActual!.roles[RolPrenda.calzado];
        vm.cambiarPiezaDelRol(RolPrenda.calzado);
        final despues = vm.propuestaActual!.roles[RolPrenda.calzado];
        expect(despues, isNot(antes));

        await vm.mejorarConAsistente();
        expect(puerto.llamadas, 2);
        expect(puerto.contextos.last['prendasActuales'], contains(despues));
      },
    );

    test('una petición en vuelo impide otra aunque se regenere', () async {
      final pendiente = Completer<AgentRecommendation?>();
      final puerto = _Puerto(respuesta: _ejemplo(), pendiente: pendiente);
      final vm = await _vm(puerto);
      addTearDown(vm.dispose);

      final primera = vm.mejorarConAsistente();
      await vm.mejorarConAsistente();
      await vm.reproducir();
      await vm.regenerar();
      await vm.mejorarConAsistente();
      expect(puerto.llamadas, 1);

      pendiente.complete(_ejemplo());
      await primera;
      expect(puerto.llamadas, 1);
      // La respuesta llegó tras regenerar: se descarta, nunca se muestra.
      expect(vm.recomendacionIA, isNull);
    });

    test('manual "Actualizar" fuerza una petición nueva', () async {
      final puerto = _Puerto(respuesta: _ejemplo());
      final vm = await _vm(puerto);
      addTearDown(vm.dispose);

      await vm.mejorarConAsistente();
      expect(vm.puedeActualizar, isTrue);
      await vm.mejorarConAsistente();
      expect(puerto.llamadas, 1);

      await vm.actualizarSugerencias();
      expect(puerto.llamadas, 2);
    });

    test('429 bloquea sin reintentos automáticos y vence por tiempo', () async {
      var ahora = DateTime(2026, 11, 22, 10, 0, 0);
      final puerto = _Puerto(limite: const AgentRateLimited(12));
      final vm = await _vm(puerto, reloj: () => ahora);
      addTearDown(vm.dispose);

      await vm.mejorarConAsistente();
      expect(puerto.llamadas, 1);
      expect(vm.bloqueadoIA, isTrue);
      expect(vm.segundosRestantes, 12);
      expect(vm.cargandoIA, isFalse);
      expect(vm.notaIA, isNot(contains('429')));

      await vm.mejorarConAsistente();
      await vm.actualizarSugerencias();
      expect(puerto.llamadas, 1);

      ahora = ahora.add(const Duration(seconds: 4));
      expect(vm.segundosRestantes, 8);
      await vm.mejorarConAsistente();
      expect(puerto.llamadas, 1);

      ahora = ahora.add(const Duration(seconds: 9));
      expect(vm.segundosRestantes, 0);
      expect(vm.bloqueadoIA, isFalse);
      expect(vm.puedeActualizar, isFalse);
      await vm.mejorarConAsistente();
      expect(puerto.llamadas, 2);
    });

    test('el inventario cambiado invalida la caché del agente', () async {
      final servicio = FakeOutfitGarmentService(inventarioMotor());
      final wardrobe = WardrobeViewModel(garmentService: servicio, uid: 'u-1');
      await wardrobe.load();
      final puerto = _Puerto(respuesta: _ejemplo());
      final vm = await _vm(puerto, wardrobe: wardrobe);
      addTearDown(vm.dispose);

      await vm.mejorarConAsistente();
      expect(puerto.llamadas, 1);
      expect(vm.inventarioCambio, isFalse);

      final victima = vm.propuestas.first.roles.values.first;
      servicio.rows.removeWhere((prenda) => prenda.id == victima);
      await wardrobe.load();
      expect(vm.inventarioCambio, isTrue);

      await vm.mejorarConAsistente();
      expect(puerto.llamadas, 2);
    });

    test(
      'el feedback invalida la caché y la degradación conserva el motor',
      () async {
        final puerto = _Puerto(respuesta: _ejemplo());
        final vm = await _vm(puerto);
        addTearDown(vm.dispose);

        await vm.mejorarConAsistente();
        await vm.valorarAsistente(1);
        await vm.mejorarConAsistente();
        expect(puerto.llamadas, 2);

        final caido = _Puerto(respuesta: null);
        final local = await _vm(caido);
        addTearDown(local.dispose);
        final propuestasLocales = local.propuestas.toList();

        await local.mejorarConAsistente();
        expect(local.recomendacionIA, isNull);
        expect(local.propuestas, propuestasLocales);
        expect(local.notaIA, mensajeDegradacionAsistente);
      },
    );
  });
}
