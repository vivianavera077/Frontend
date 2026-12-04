import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

class _PuertoAgente implements AgentRecommendationPort {
  @override
  Future<bool> undoFeedback() async => false;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async => AgentRecommendation(
    propuestas: <AgentProposal>[
      AgentProposal(
        propuestaIds: const <String>['top', 'pantalon', 'z-tenis'],
        explicacion: 'Sugerencia de prueba.',
      ),
    ],
    explicacion: 'Sugerencias calculadas con tus prendas.',
  );

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async => true;

  @override
  Future<bool> resetPreferences() async => true;
}

int _consultas = 0;

List<Garment> _consultar(
  OutfitProposal propuesta,
  RolPrenda rol,
  List<Garment> inventario,
  CriteriosOutfit criterios,
  String? anclaId,
) {
  _consultas++;
  return alternativasCompatibles(
    propuesta,
    rol,
    inventario,
    criterios,
    anclaId,
  );
}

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
    prendaMotor(
      'z-tenis-2',
      categoria: 'calzado',
      subcategoria: 'tenis',
    ).copyWith(nombreEtiqueta: 'Tenis de repuesto'),
  ],
);

Future<OutfitResultsViewModel> _nuevo({AgentRecommendationPort? agente}) async {
  final vm = OutfitResultsViewModel(
    contexto: _contexto(),
    consultarAlternativasFn: _consultar,
    agentService: agente,
  );
  await vm.generar();
  return vm;
}

void main() {
  setUp(() => _consultas = 0);

  test(
    'las alternativas se consultan una sola vez por firma estable',
    () async {
      final vm = await _nuevo();

      final primeras = vm.alternativasDelRol(RolPrenda.calzado);
      final segundas = vm.alternativasDelRol(RolPrenda.calzado);
      vm.alternativasDelRol(RolPrenda.calzado);

      expect(_consultas, 1);
      expect(identical(primeras, segundas), isTrue);
      final actualCalzado = vm.propuestaActual!.roles[RolPrenda.calzado];
      final otroCalzado = actualCalzado == 'z-tenis' ? 'z-tenis-2' : 'z-tenis';
      expect(primeras.map((prenda) => prenda.id), contains(otroCalzado));
      expect(primeras.map((prenda) => prenda.id), isNot(contains('top')));
      expect(
        primeras.map((prenda) => prenda.id),
        isNot(contains(actualCalzado)),
      );
      expect(
        primeras.every((prenda) => prenda.activa && prenda.estaDisponible),
        isTrue,
      );
    },
  );

  test(
    'aplicar una alternativa cambia solo ese rol y conserva ancla e identidad',
    () async {
      final vm = await _nuevo();
      final propuestaAntes = vm.propuestaActual!;
      final antes = Map<RolPrenda, String>.from(propuestaAntes.roles);
      final elegida = vm.alternativasDelRol(RolPrenda.calzado).first;

      final aplicado = vm.aplicarAlternativa(RolPrenda.calzado, elegida.id);

      expect(aplicado, isTrue);
      final despues = vm.propuestaActual!.roles;
      expect(despues[RolPrenda.calzado], elegida.id);
      for (final entrada in antes.entries) {
        if (entrada.key == RolPrenda.calzado) {
          continue;
        }
        expect(despues[entrada.key], entrada.value);
      }
      expect(despues[RolPrenda.superior], 'top');
      expect(vm.propuestaActual!.id, propuestaAntes.id);
      expect(vm.propuestaActual!.semilla, propuestaAntes.semilla);
      expect(vm.propuestaActual!.versionReglas, propuestaAntes.versionReglas);
      expect(vm.avisoCambio, contains('Prenda cambiada'));
      // La firma cambia con los roles: solo entonces se permite otra consulta.
      vm.alternativasDelRol(RolPrenda.calzado);
      expect(_consultas, 2);
    },
  );

  test('un ID no compatible no aplica cambios ni avisos de éxito', () async {
    final vm = await _nuevo();
    final propuestaAntes = vm.propuestaActual;

    final aplicado = vm.aplicarAlternativa(RolPrenda.calzado, 'no-existe');

    expect(aplicado, isFalse);
    expect(vm.propuestaActual, same(propuestaAntes));
    expect(vm.avisoCambio, isNull);
  });

  test(
    'la recomendación y la instantánea del agente no se modifican',
    () async {
      final vm = await _nuevo(agente: _PuertoAgente());
      await vm.mejorarConAsistente();
      final recomendacion = vm.recomendacionIA;
      final instantanea = vm.instantaneaIA;
      expect(recomendacion, isNotNull);
      expect(instantanea, isNotNull);

      final elegida = vm.alternativasDelRol(RolPrenda.calzado).first;
      expect(vm.aplicarAlternativa(RolPrenda.calzado, elegida.id), isTrue);

      expect(vm.recomendacionIA, same(recomendacion));
      expect(vm.instantaneaIA, same(instantanea));
      expect(vm.origenEsAgente, isTrue);
    },
  );
}
