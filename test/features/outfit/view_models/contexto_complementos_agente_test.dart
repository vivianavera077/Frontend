import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

class _PuertoSinRed implements AgentRecommendationPort {
  Map<String, dynamic>? ultimoContexto;
  int llamadas = 0;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    llamadas++;
    ultimoContexto = contexto;
    return null;
  }

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async => true;

  @override
  Future<bool> undoFeedback() async => false;

  @override
  Future<bool> resetPreferences() async => true;
}

Future<_PuertoSinRed> _consultar({
  required bool incluirAccesorios,
  required bool incluirCartera,
  String? tipoCartera,
}) async {
  final puerto = _PuertoSinRed();
  final contexto = OutfitContext(
    uid: 'u-1',
    fecha: DateTime(2026, 11, 26),
    ocasion: 'universidad',
    clima: 'templado',
    prendasElegibles: inventarioMotor(),
    incluirAccesorios: incluirAccesorios,
    incluirCartera: incluirCartera,
    tipoCartera: tipoCartera,
    accesoriosElegibles: incluirAccesorios
        ? <Garment>[prendaMotor('ac-1', categoria: 'accesorios')]
        : const <Garment>[],
  );
  final vm = OutfitResultsViewModel(contexto: contexto, agentService: puerto);
  await vm.generar();
  await vm.mejorarConAsistente();
  return puerto;
}

void main() {
  test(
    'RF-403: los tres campos viajan en contexto con los switches activos',
    () async {
      final puerto = await _consultar(
        incluirAccesorios: true,
        incluirCartera: true,
        tipoCartera: 'bolso',
      );

      expect(puerto.llamadas, 1);
      expect(puerto.ultimoContexto!['incluirAccesorios'], isTrue);
      expect(puerto.ultimoContexto!['incluirCartera'], isTrue);
      expect(puerto.ultimoContexto!['tipoCartera'], 'bolso');
    },
  );

  test('RF-403: defaults conservadores false/null sin switches', () async {
    final puerto = await _consultar(
      incluirAccesorios: false,
      incluirCartera: false,
    );

    expect(puerto.ultimoContexto!['incluirAccesorios'], isFalse);
    expect(puerto.ultimoContexto!['incluirCartera'], isFalse);
    expect(puerto.ultimoContexto!['tipoCartera'], isNull);
  });

  test('contrato v1: modo, ruta y propietario no cambian', () async {
    final puerto = await _consultar(
      incluirAccesorios: true,
      incluirCartera: false,
    );

    expect(puerto.ultimoContexto!['modo'], 'completo');
    expect(puerto.ultimoContexto!.containsKey('userId'), isFalse);
    expect(puerto.ultimoContexto!.containsKey('user_id'), isFalse);
  });
}
