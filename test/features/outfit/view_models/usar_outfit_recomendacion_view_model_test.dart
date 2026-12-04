import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

/// TASK-025/Fase C: Puerto del agente 100 % controlado, sin red ni JWT.
class _Puerto implements AgentRecommendationPort {
  _Puerto(this._construir);

  final List<String> Function(List<String> locales) _construir;

  List<String> locales = const <String>[];
  int feedback = 0;
  int resets = 0;
  int undo = 0;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    locales =
        (contexto['prendasActuales'] as List?)
            ?.map((id) => id.toString())
            .toList() ??
        const <String>[];
    return AgentRecommendation(
      propuestas: <AgentProposal>[
        AgentProposal(
          propuestaIds: _construir(locales),
          explicacion: 'Sugerencia de prueba.',
        ),
      ],
      explicacion: 'Sugerencias calculadas con tus prendas.',
    );
  }

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async {
    feedback++;
    return true;
  }

  @override
  Future<bool> resetPreferences() async {
    resets++;
    return true;
  }

  @override
  Future<bool> undoFeedback() async {
    undo++;
    return true;
  }
}

String _otroCalzado(List<String> locales) =>
    locales.contains('z-tenis') ? 'z-tenis-2' : 'z-tenis';

/// Sustituye el calzado actual por el otro par disponible, sea cual sea.
List<String> _conOtroCalzado(List<String> locales) => <String>[
  ...locales.where((id) => !id.startsWith('z-')),
  _otroCalzado(locales),
];

OutfitContext _contexto() => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 24),
  ocasion: 'universidad',
  clima: 'templado',
  anclaId: 'top',
  prendasElegibles: <Garment>[
    prendaMotor(
      'top',
      categoria: 'blusas-tops',
    ).copyWith(nombreEtiqueta: 'Blusa ancla'),
    prendaMotor('pantalon', categoria: 'pantalones'),
    prendaMotor('z-tenis', categoria: 'calzado', subcategoria: 'tenis'),
    prendaMotor('z-tenis-2', categoria: 'calzado', subcategoria: 'tenis'),
    prendaMotor('top-2', categoria: 'blusas-tops'),
  ],
);

Future<OutfitResultsViewModel> _vmConRecomendacion(
  _Puerto puerto, {
  ValidadorRecomendacion? validador,
}) async {
  final vm = OutfitResultsViewModel(
    contexto: _contexto(),
    agentService: puerto,
    validarRecomendacionFn: validador,
  );
  await vm.generar();
  await vm.mejorarConAsistente();
  expect(vm.estado, EstadoResultados.listo);
  expect(vm.instantaneaIA, isNotNull);
  return vm;
}

AgentProposalView _propuesta(OutfitResultsViewModel vm) =>
    vm.instantaneaIA!.propuestas.first;

void main() {
  group('TASK-025/Fase C — P19 en OutfitResultsViewModel', () {
    test(
      'aplica la recomendación completa y conserva ancla e identidad',
      () async {
        final puerto = _Puerto(_conOtroCalzado);
        final vm = await _vmConRecomendacion(puerto);
        final otro = _otroCalzado(puerto.locales);
        final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);
        final idAntes = vm.propuestaActual!.id;
        final semillaAntes = vm.propuestaActual!.semilla;
        final versionAntes = vm.propuestaActual!.versionReglas;

        vm.usarRecomendacion(_propuesta(vm));

        expect(vm.estadoUsarOutfit, EstadoUsarOutfit.aplicado);
        expect(vm.mensajeUsarOutfit, 'Ya estás usando este outfit');
        final despues = vm.propuestaActual!.roles;
        expect(despues[RolPrenda.superior], 'top');
        expect(despues[RolPrenda.inferior], antes[RolPrenda.inferior]);
        expect(despues[RolPrenda.calzado], otro);
        expect(despues.length, antes.length);
        expect(vm.propuestaActual!.id, idAntes);
        expect(vm.propuestaActual!.semilla, semillaAntes);
        expect(vm.propuestaActual!.versionReglas, versionAntes);
        // Fotos y nombres se resuelven por ID real del inventario de la sesión.
        expect(vm.fotoDe(otro), 'https://fotos.stylemate.test/$otro.jpg');
        expect(vm.etiquetaDe('top'), 'Blusa ancla');
      },
    );

    test(
      'ancla que no coincide no aplica nada ni siquiera parcialmente',
      () async {
        final puerto = _Puerto(
          (locales) => <String>[
            ...locales.where((id) => id != 'top'),
            'top-2',
            'z-tenis-2',
          ],
        );
        final vm = await _vmConRecomendacion(puerto);
        final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);

        vm.usarRecomendacion(_propuesta(vm));

        expect(vm.estadoUsarOutfit, EstadoUsarOutfit.anclaIncompatible);
        expect(
          vm.mensajeUsarOutfit,
          'La prenda principal que elegiste no coincide con esta sugerencia. '
          'No aplicamos nada y tu outfit sigue igual.',
        );
        expect(vm.propuestaActual!.roles, antes);
        expect(vm.puedeReintentarUsarOutfit, isFalse);
      },
    );

    test(
      'propuesta ya aplicada solo confirma y no muta ninguna prenda',
      () async {
        final puerto = _Puerto((locales) => locales);
        final vm = await _vmConRecomendacion(puerto);
        final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);

        vm.usarRecomendacion(_propuesta(vm));

        expect(vm.estadoUsarOutfit, EstadoUsarOutfit.yaAplicado);
        expect(
          vm.mensajeUsarOutfit,
          'Este outfit ya está en uso. No hicimos ningún cambio.',
        );
        expect(vm.propuestaActual!.roles, antes);
      },
    );

    test('propuesta incompleta no se aplica y avisa sin reintento', () async {
      final puerto = _Puerto(
        (locales) => locales.where((id) => !id.startsWith('z-')).toList(),
      );
      final vm = await _vmConRecomendacion(puerto);
      final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);

      vm.usarRecomendacion(_propuesta(vm));

      expect(vm.estadoUsarOutfit, EstadoUsarOutfit.incompleta);
      expect(
        vm.mensajeUsarOutfit,
        'Esta sugerencia está incompleta. No aplicamos nada; tu conjunto sigue '
        'igual.',
      );
      expect(vm.propuestaActual!.roles, antes);
      expect(vm.puedeReintentarUsarOutfit, isFalse);
    });

    test('fallo técnico real permite reintentar la misma propuesta', () async {
      final puerto = _Puerto(_conOtroCalzado);
      var llamadas = 0;
      final vm = await _vmConRecomendacion(
        puerto,
        validador:
            ({
              required idsRecomendados,
              required inventario,
              required criterios,
              required anclaId,
              required rolesActuales,
              int? maxAccesorios,
            }) {
              llamadas++;
              if (llamadas == 1) {
                throw StateError('fallo inyectado');
              }
              return validarRecomendacionParaUsar(
                idsRecomendados: idsRecomendados,
                inventario: inventario,
                criterios: criterios,
                anclaId: anclaId,
                rolesActuales: rolesActuales,
                maxAccesorios: maxAccesorios,
              );
            },
      );
      final propuesta = _propuesta(vm);
      final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);

      vm.usarRecomendacion(propuesta);

      expect(vm.estadoUsarOutfit, EstadoUsarOutfit.falloTecnico);
      expect(
        vm.mensajeUsarOutfit,
        'No pudimos aplicar este outfit. Tu conjunto sigue igual.',
      );
      expect(vm.propuestaActual!.roles, antes);
      expect(vm.puedeReintentarUsarOutfit, isTrue);
      expect(vm.idPropuestaUsada, propuesta.id);

      vm.reintentarUsarOutfit();

      expect(llamadas, 2);
      expect(vm.estadoUsarOutfit, EstadoUsarOutfit.aplicado);
      expect(
        vm.propuestaActual!.roles[RolPrenda.calzado],
        _otroCalzado(puerto.locales),
      );
    });

    test('recomendación e instantánea del agente quedan intactas', () async {
      final puerto = _Puerto(_conOtroCalzado);
      final vm = await _vmConRecomendacion(puerto);
      final recomendacion = vm.recomendacionIA;
      final instantanea = vm.instantaneaIA;

      vm.usarRecomendacion(_propuesta(vm));

      expect(vm.recomendacionIA, same(recomendacion));
      expect(vm.instantaneaIA, same(instantanea));
      expect(vm.origenEsAgente, isTrue);
      expect(puerto.feedback, 0);
      expect(puerto.resets, 0);
      expect(puerto.undo, 0);
    });

    test(
      'el selector de Fase B sigue funcionando tras usar un outfit',
      () async {
        final puerto = _Puerto(_conOtroCalzado);
        var consultas = 0;
        final vm = OutfitResultsViewModel(
          contexto: _contexto(),
          agentService: puerto,
          consultarAlternativasFn:
              (propuesta, rol, inventario, criterios, anclaId) {
                consultas++;
                return alternativasCompatibles(
                  propuesta,
                  rol,
                  inventario,
                  criterios,
                  anclaId,
                );
              },
        );
        await vm.generar();
        await vm.mejorarConAsistente();
        vm.usarRecomendacion(_propuesta(vm));

        final aplicado = _otroCalzado(puerto.locales);
        final esperado = aplicado == 'z-tenis' ? 'z-tenis-2' : 'z-tenis';
        final alternativas = vm.alternativasDelRol(RolPrenda.calzado);
        expect(consultas, 1);
        expect(alternativas.map((p) => p.id), contains(esperado));
        expect(alternativas.map((p) => p.id), isNot(contains('top')));

        final elegida = alternativas.firstWhere((p) => p.id == esperado);
        expect(vm.aplicarAlternativa(RolPrenda.calzado, elegida.id), isTrue);
        expect(vm.propuestaActual!.roles[RolPrenda.calzado], esperado);
        expect(vm.propuestaActual!.roles[RolPrenda.superior], 'top');
        expect(vm.avisoCambio, contains('Prenda cambiada'));
      },
    );

    test('una recomendación nueva descarta el aviso anterior', () async {
      final puerto = _Puerto((locales) => locales);
      final vm = await _vmConRecomendacion(puerto);
      vm.usarRecomendacion(_propuesta(vm));
      expect(vm.mensajeUsarOutfit, isNotNull);

      await vm.mejorarConAsistente(forzar: true);

      expect(vm.estadoUsarOutfit, EstadoUsarOutfit.inactivo);
      expect(vm.mensajeUsarOutfit, isNull);
      expect(vm.idPropuestaUsada, isNull);
    });
  });
}
