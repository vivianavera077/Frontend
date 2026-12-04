import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/features/wardrobe/makeup/data/makeup_product_service.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_form_data.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_product.dart';

const String _token = 'jwt-de-sesion';

HttpMakeupProductService _servicio(
  Future<http.Response> Function(http.Request request) handler, {
  String? tokenProvider = _token,
}) => HttpMakeupProductService(
  client: MockClient(handler),
  baseUrl: 'http://localhost:3000/',
  accessTokenProvider: () => tokenProvider,
);

Map<String, Object?> _fila() => <String, Object?>{
  'id': 'prod-1',
  'user_id': 'otra-cuenta-no-debe-ser-modelo',
  'nombre': 'Labial cereza',
  'categoria': 'labial',
  'color': 'Rojo cereza',
  'color_hex': '#B23A48',
  'acabado': 'Mate',
  'disponibilidad': 'disponible',
  'foto_path': 'uid-1/abc.jpg',
  'tonos': <Object?>['Cereza', 'Frambuesa'],
  'activa': true,
};

void main() {
  group('TASK-091 — modelo de producto propio', () {
    test('parsea todos los campos del contrato sin exponer user_id', () {
      final producto = MakeupProduct.fromJson(_fila())!;

      expect(producto.id, 'prod-1');
      expect(producto.nombre, 'Labial cereza');
      expect(producto.categoria, 'labial');
      expect(producto.color, 'Rojo cereza');
      expect(producto.colorHex, '#B23A48');
      expect(producto.acabado, 'Mate');
      expect(producto.disponibilidad, MakeupProduct.disponible);
      expect(producto.fotoPath, 'uid-1/abc.jpg');
      expect(producto.tonos, <String>['Cereza', 'Frambuesa']);
      expect(producto.activa, isTrue);
      expect(producto.toString(), isNot(contains('otra-cuenta')));
    });

    test('rechaza categoría libre, hex inválido y más de 24 tonos', () {
      final categoria = Map<String, Object?>.from(_fila())
        ..['categoria'] = 'inventada';
      expect(MakeupProduct.fromJson(categoria), isNull);

      final hex = Map<String, Object?>.from(_fila())..['color_hex'] = 'B23A48';
      expect(MakeupProduct.fromJson(hex), isNull);

      final tonos = Map<String, Object?>.from(_fila())
        ..['tonos'] = List<Object?>.generate(25, (i) => 'Tono $i');
      expect(MakeupProduct.fromJson(tonos), isNull);
    });

    test('payload de alta no incluye id, user_id ni URL firmada', () {
      final producto = MakeupProduct.fromJson(_fila())!;
      final payload = producto.toInsertMap(fotoPath: 'uid-1/nueva.png');

      expect(payload.containsKey('user_id'), isFalse);
      expect(payload.containsKey('id'), isFalse);
      expect(payload.containsKey('fotoUrl'), isFalse);
      expect(payload['foto_path'], 'uid-1/nueva.png');
      expect(payload['tonos'], <String>['Cereza', 'Frambuesa']);
    });
  });

  group('TASK-091 — formulario de maquillaje', () {
    test('valida nombre, categoría cerrada y hexadecimal manual', () {
      const vacio = MakeupFormData(nombre: '  ', categoria: 'labial');
      expect(vacio.validar(), contains('nombre'));

      const libre = MakeupFormData(nombre: 'Labial', categoria: 'inventada');
      expect(libre.validar(), contains('categoría'));

      const categoria = MakeupFormData(nombre: 'Labial', categoria: 'otro');
      expect(categoria.validar(), isNull);

      const sinHex = MakeupFormData(
        nombre: 'Labial',
        categoria: 'labial',
        colorHex: 'B23A48',
      );
      expect(sinHex.validar(), contains('#RRGGBB'));

      const valido = MakeupFormData(
        nombre: 'Labial',
        categoria: 'labial',
        colorHex: '#B23A48',
      );
      expect(valido.validar(), isNull);
      expect(valido.aCampos()['color_hex'], '#B23A48');
    });

    test('tonos se limitan a 24 y no viajan vacíos', () {
      final muchos = MakeupFormData(
        nombre: 'Sombras',
        categoria: 'sombras',
        colorHex: '#D7C4A3',
        tonos: List<String>.generate(25, (i) => 'Tono $i'),
      );
      expect(muchos.validar(), contains('24'));

      final conVacio = MakeupFormData(
        nombre: 'Sombras',
        categoria: 'sombras',
        colorHex: '#D7C4A3',
        tonos: const <String>['  '],
      );
      expect(conVacio.validar(), contains('vacíos'));
    });
  });

  group('TASK-091 — servicio HTTP con JWT', () {
    test('listMine envía Bearer, filtros y jamás user_id', () async {
      late http.Request capturada;
      final servicio = _servicio((request) async {
        capturada = request;
        return http.Response(
          jsonEncode(<String, Object?>{
            'data': <Object?>[_fila()],
          }),
          200,
        );
      });

      final productos = await servicio.listMine(
        categoria: 'labial',
        activa: true,
      );

      expect(productos, hasLength(1));
      expect(
        capturada.url.toString(),
        'http://localhost:3000/api/v1/makeup/products'
        '?categoria=labial&activa=true',
      );
      expect(capturada.headers['Authorization'], 'Bearer $_token');
      expect(capturada.body.isEmpty, isTrue);
      expect(capturada.url.queryParameters.containsKey('user_id'), isFalse);
    });

    test('alta, edición y baja usan la ruta acordada sin user_id', () async {
      final rutas = <String>[];
      final service = _servicio((request) async {
        rutas.add('${request.method} ${request.url.path}');
        return http.Response(jsonEncode(_fila()), 200);
      });

      await service.create(const <String, Object?>{
        'nombre': 'Labial',
        'categoria': 'labial',
        'foto_path': 'u/f.jpg',
        'user_id': 'no-debe-enviarse',
      });
      await service.update('prod-1', const <String, Object?>{
        'disponibilidad': 'no_disponible',
      });
      await service.deactivate('prod-1');

      expect(rutas, <String>[
        'POST /api/v1/makeup/products',
        'PATCH /api/v1/makeup/products/prod-1',
        'DELETE /api/v1/makeup/products/prod-1',
      ]);
    });

    test('sin token, red caída y 5xx entregan mensajes en español', () async {
      final sinToken = _servicio(
        (request) async => http.Response(jsonEncode(_fila()), 200),
        tokenProvider: null,
      );
      await expectLater(
        sinToken.listMine(),
        throwsA(
          isA<MakeupServiceException>().having(
            (error) => error.message,
            'mensaje',
            contains('sesión'),
          ),
        ),
      );

      final sinRed = _servicio(
        (request) async => throw http.ClientException('x'),
      );
      await expectLater(
        sinRed.listMine(),
        throwsA(isA<MakeupServiceException>()),
      );

      final servidor = _servicio((request) async => http.Response('{}', 503));
      await expectLater(
        servidor.listMine(),
        throwsA(
          isA<MakeupServiceException>().having(
            (error) => error.message,
            'mensaje',
            contains('servidor'),
          ),
        ),
      );
    });
  });
}
