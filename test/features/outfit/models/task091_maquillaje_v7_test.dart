import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/models/maquillaje.dart';

Map<String, Object?> _base() => <String, Object?>{
  'look': <String, Object?>{
    'id': 'natural',
    'nombre': 'Natural',
    'explicacion': 'Look acorde al outfit.',
  },
  'labiales': <Object?>[
    <String, Object?>{'nombre': 'Nude', 'color': '#D9A38B'},
  ],
  'sombras': <Object?>[
    <String, Object?>{'nombre': 'Beige', 'color': '#D7C4A3'},
  ],
  'general': false,
  'reglas_version': 7,
};

void main() {
  group('TASK-091 — contrato v7 de data.maquillaje', () {
    test('parsea origen y productos propios sin inventar ninguno', () {
      final json = _base()
        ..['origen'] = 'propios'
        ..['productos'] = <Object?>[
          <String, Object?>{
            'id': 'prod-1',
            'nombre': 'Labial cereza',
            'categoria': 'labial',
            'color': 'Rojo cereza',
            'color_hex': '#B23A48',
            'tonos': <Object?>['Cereza'],
            'fotoPath': 'u-1/foto.jpg',
          },
        ];

      final maquillaje = Maquillaje.fromJson(json)!;

      expect(maquillaje.origen, 'propios');
      expect(maquillaje.esPropios, isTrue);
      expect(maquillaje.esGeneral, isFalse);
      expect(maquillaje.productos, hasLength(1));
      expect(maquillaje.productos.single.nombre, 'Labial cereza');
      expect(maquillaje.productos.single.colorHex, '#B23A48');
      expect(maquillaje.productos.single.tonoPrincipal, 'Cereza');
    });

    test('origen general se distingue y no muestra productos', () {
      final json = _base()..['origen'] = 'general';
      final maquillaje = Maquillaje.fromJson(json)!;

      expect(maquillaje.esGeneral, isTrue);
      expect(maquillaje.esPropios, isFalse);
      expect(maquillaje.productos, isEmpty);
    });

    test('instantánea v3 sigue serializando solo sus claves', () {
      final maquillaje = Maquillaje.fromJson(_base())!;
      final serializado = maquillaje.toJson();

      expect(serializado.keys.toSet(), <String>{
        'look',
        'labiales',
        'sombras',
        'general',
        'reglas_version',
      });
      expect(Maquillaje.fromJson(serializado), maquillaje);
    });

    test('ida y vuelta v7 conserva origen y productos sin fotoUrl', () {
      final original = Maquillaje.fromJson(<String, Object?>{
        ..._base(),
        'origen': 'propios',
        'productos': <Object?>[
          <String, Object?>{
            'id': 'prod-1',
            'nombre': 'Labial cereza',
            'categoria': 'labial',
            'tonos': <Object?>['Cereza'],
            'fotoPath': 'u-1/foto.jpg',
          },
        ],
      })!;

      final serializado = original.toJson();
      expect(serializado['origen'], 'propios');
      expect(serializado.toString(), isNot(contains('https://')));
      expect(serializado.toString(), isNot(contains('fotoUrl')));
      expect(Maquillaje.fromJson(serializado), original);
    });

    test('valores inesperados degradan sin descartar la recomendación', () {
      final json = _base()
        ..['origen'] = 'inventado'
        ..['productos'] = <Object?>['no es un producto'];
      final maquillaje = Maquillaje.fromJson(json)!;

      expect(maquillaje.origen, isNull);
      expect(maquillaje.productos, isEmpty);
      expect(maquillaje.look.id, 'natural');
    });

    test('conFotos solo cambia memoria, nunca la instantánea', () {
      final original = Maquillaje.fromJson(<String, Object?>{
        ..._base(),
        'origen': 'propios',
        'productos': <Object?>[
          <String, Object?>{
            'id': 'prod-1',
            'nombre': 'Labial',
            'categoria': 'labial',
            'fotoPath': 'u-1/foto.jpg',
          },
        ],
      })!;
      final visible = original.conFotos(<String, String>{
        'u-1/foto.jpg': 'https://firmado.local/foto',
      });

      expect(visible.productos.single.fotoUrl, 'https://firmado.local/foto');
      expect(visible.toJson(), original.toJson());
      expect(original.productos.single.fotoUrl, isNull);
    });
  });
}
