import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/color_api_service.dart';

void main() {
  group('DetectedColor — normalización de la respuesta del endpoint', () {
    test('lee todos los campos y convierte la confianza a double', () {
      final color = DetectedColor.fromJson(<String, dynamic>{
        'data': <String, dynamic>{
          'color_id': 'verde',
          'color_nombre': ' Verde ',
          'hex_origen': '#2E7D32',
          'confianza': 1,
        },
      });
      expect(color.colorId, 'verde');
      expect(color.colorNombre, 'Verde');
      expect(color.hexOrigen, '#2E7D32');
      expect(color.confianza, isA<double>());
      expect(color.confianza, 1.0);
    });

    test('acepta confianza ausente y rechaza respuestas sin color_id', () {
      final minimal = DetectedColor.fromJson(<String, dynamic>{
        'data': <String, dynamic>{'color_id': 'cafe'},
      });
      expect(minimal.colorNombre, isNull);
      expect(minimal.confianza, isNull);

      expect(
        () => DetectedColor.fromJson(<String, dynamic>{
          'data': <String, dynamic>{'color_id': null},
        }),
        throwsFormatException,
      );
      expect(
        () => DetectedColor.fromJson(<String, dynamic>{'error': 'sin data'}),
        throwsFormatException,
      );
    });
  });
}
