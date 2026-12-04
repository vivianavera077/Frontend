import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/engine/consejo_maquillaje.dart'
    as consejo;
import 'package:stylemate/features/outfit/models/maquillaje.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';

import '../support/fake_saved_outfit_service.dart';

Map<String, Object?> _maquillaje() => <String, Object?>{
  'look': <String, Object?>{
    'id': 'natural',
    'nombre': 'Natural',
    'explicacion': 'Universidad con colores claros del outfit.',
  },
  'labiales': <Object?>[
    <String, Object?>{'nombre': 'Nude', 'color': '#D9A38B'},
  ],
  'sombras': <Object?>[
    <String, Object?>{'nombre': 'Beige', 'color': '#D7C4A3'},
  ],
  'consejo': 'Consejo de la respuesta del agente.',
  'general': true,
  'reglas_version': 1,
};

Object _respuesta({Object? maquillaje, bool conClave = true}) =>
    <String, Object?>{
      'data': <String, Object?>{
        'propuestas': <Object?>[
          <String, Object?>{
            'propuestaIds': <String>['g-top', 'g-pantalon'],
            'razones': <String>['Color compatible'],
          },
        ],
        'explicacion': 'Calculado con tus prendas.',
        if (conClave) 'maquillaje': maquillaje,
      },
    };

void main() {
  group('TASK-051 — agente y OutfitProposal', () {
    test('AgentRecommendation parsea data.maquillaje opcional', () {
      final respuesta = AgentRecommendation.fromJson(
        _respuesta(maquillaje: _maquillaje()),
      );
      expect(respuesta.propuestas, hasLength(1));
      expect(respuesta.maquillaje, isNotNull);
      expect(respuesta.maquillaje!.look.nombre, 'Natural');
      expect(respuesta.maquillaje!.general, isTrue);
    });

    test(
      'maquillaje ausente o inválido conserva las propuestas sin lanzar',
      () {
        final ausente = AgentRecommendation.fromJson(
          _respuesta(conClave: false),
        );
        expect(ausente.maquillaje, isNull);
        expect(ausente.propuestas, hasLength(1));

        final invalido = AgentRecommendation.fromJson(
          _respuesta(maquillaje: <String, Object?>{'look': 'natural'}),
        );
        expect(invalido.maquillaje, isNull);
        expect(invalido.propuestas, hasLength(1));
      },
    );

    test('consejoMaquillaje: instantánea si existe, función pura si no', () {
      final propuesta = propuestaDePrueba();
      final esperadoPuro = consejo.consejoMaquillaje(
        propuesta.criterios.ocasion,
        propuesta.criterios.clima,
      );
      expect(propuesta.maquillaje, isNull);
      expect(propuesta.consejoMaquillaje, esperadoPuro);

      final maquillaje = Maquillaje.fromJson(_maquillaje())!;
      final conMaquillaje = propuesta.copyWith(maquillaje: maquillaje);
      expect(conMaquillaje.maquillaje, maquillaje);
      expect(
        conMaquillaje.consejoMaquillaje,
        'Consejo de la respuesta del agente.',
      );

      final sinConsejo = Maquillaje(
        look: maquillaje.look,
        labiales: maquillaje.labiales,
        sombras: maquillaje.sombras,
      );
      expect(
        propuesta.copyWith(maquillaje: sinConsejo).consejoMaquillaje,
        esperadoPuro,
      );
      expect(
        conMaquillaje.copyWith(maquillaje: null).consejoMaquillaje,
        esperadoPuro,
      );
    });

    test('firma de guardado no cambia al añadir maquillaje', () {
      final propuesta = propuestaDePrueba();
      final contexto = contextoDePrueba();
      final antes = OutfitSaveController.firmaDe(propuesta, contexto);
      final maquillaje = Maquillaje.fromJson(_maquillaje())!;
      expect(
        OutfitSaveController.firmaDe(
          propuesta.copyWith(maquillaje: maquillaje),
          contexto,
        ),
        antes,
      );
    });
  });
}
