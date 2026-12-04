import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/models/maquillaje.dart';

/// TASK-051/M5: parser TOTAL del contrato v3. Sin red, BD, cámara ni perfil.
Map<String, Object?> _jsonValido() => <String, Object?>{
  'look': <String, Object?>{
    'id': 'elegante',
    'nombre': 'Elegante',
    'explicacion': 'Evento formal con tonos neutros del outfit.',
  },
  'labiales': <Object?>[
    <String, Object?>{
      'nombre': 'Nude',
      'color': '#D9A38B',
      'explicacion': 'Familia cálida discreta.',
    },
  ],
  'sombras': <Object?>[
    <String, Object?>{'nombre': 'Beige', 'color': '#D7C4A3'},
  ],
  'consejo': 'Puedes omitirlo sin afectar tu outfit.',
  'general': false,
  'reglas_version': 1,
};

Map<String, Object?> _con(
  Map<String, Object?> base,
  String clave,
  Object? valor,
) => <String, Object?>{...base, clave: valor};

void main() {
  group('TASK-051 — modelo/parser de data.maquillaje', () {
    test('parsea look, labiales, sombras, consejo y versión de reglas', () {
      final maquillaje = Maquillaje.fromJson(_jsonValido());

      expect(maquillaje, isNotNull);
      expect(maquillaje!.look.id, 'elegante');
      expect(maquillaje.look.nombre, 'Elegante');
      expect(maquillaje.look.explicacion, contains('Evento formal'));
      expect(maquillaje.labiales.single.nombre, 'Nude');
      expect(maquillaje.labiales.single.color, '#D9A38B');
      expect(
        maquillaje.labiales.single.explicacion,
        'Familia cálida discreta.',
      );
      expect(maquillaje.sombras.single.nombre, 'Beige');
      expect(maquillaje.consejo, contains('sin afectar tu outfit'));
      expect(maquillaje.general, isFalse);
      expect(maquillaje.reglasVersion, 1);
    });

    test('ausencia o tipo inesperado devuelve null sin lanzar', () {
      expect(Maquillaje.fromJson(null), isNull);
      expect(Maquillaje.fromJson('texto'), isNull);
      expect(Maquillaje.fromJson(<String, Object?>{}), isNull);
      expect(
        Maquillaje.fromJson(_con(_jsonValido(), 'labiales', null)),
        isNull,
      );
    });

    test('hexadecimal inválido y nombre vacío se rechazan', () {
      final sinAlmohadilla = Map<String, Object?>.from(_jsonValido());
      sinAlmohadilla['labiales'] = <Object?>[
        <String, Object?>{'nombre': 'Nude', 'color': 'D9A38B'},
      ];
      expect(Maquillaje.fromJson(sinAlmohadilla), isNull);

      final corto = Map<String, Object?>.from(_jsonValido());
      corto['sombras'] = <Object?>[
        <String, Object?>{'nombre': 'Beige', 'color': '#FFF'},
      ];
      expect(Maquillaje.fromJson(corto), isNull);

      final vacio = Map<String, Object?>.from(_jsonValido());
      vacio['labiales'] = <Object?>[
        <String, Object?>{'nombre': '   ', 'color': '#D9A38B'},
      ];
      expect(Maquillaje.fromJson(vacio), isNull);
    });

    test('look fuera del catálogo, listas vacías y exceso de longitud', () {
      final look = Map<String, Object?>.from(_jsonValido());
      look['look'] = <String, Object?>{
        'id': 'fantasia',
        'nombre': 'Fantasía',
        'explicacion': 'Sin catálogo.',
      };
      expect(Maquillaje.fromJson(look), isNull);

      expect(
        Maquillaje.fromJson(_con(_jsonValido(), 'sombras', <Object?>[])),
        isNull,
      );

      final muchosLabiales = List<Object?>.generate(5, (i) {
        return <String, Object?>{'nombre': 'Labial $i', 'color': '#D9A38B'};
      });
      expect(
        Maquillaje.fromJson(_con(_jsonValido(), 'labiales', muchosLabiales)),
        isNull,
      );

      final consejoLargo = _jsonValido();
      expect(
        Maquillaje.fromJson(_con(consejoLargo, 'consejo', 'x' * 281)),
        isNull,
      );
    });

    test(
      'toJson conserva las claves del contrato y nunca datos biométricos',
      () {
        final maquillaje = Maquillaje.fromJson(_jsonValido())!;
        final serializado = maquillaje.toJson();

        expect(serializado.keys.toSet(), <String>{
          'look',
          'labiales',
          'sombras',
          'consejo',
          'general',
          'reglas_version',
        });
        final texto = serializado.toString().toLowerCase();
        expect(texto, isNot(contains('tonopiel')));
        expect(texto, isNot(contains('tono_piel')));
        expect(texto, isNot(contains('selfie')));
        expect(texto, isNot(contains('biometr')));
        expect(
          Maquillaje.fromJson(serializado),
          maquillaje,
          reason: 'ida y vuelta sin perder la instantánea',
        );
        expect(
          () => maquillaje.labiales.add(
            const MuestraLabial(nombre: 'Otro', color: '#FFFFFF'),
          ),
          throwsUnsupportedError,
        );
      },
    );
  });
}
