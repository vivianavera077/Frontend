import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/features/outfit/data/generate_outfit_service.dart';

String _cuerpoValido() => jsonEncode(<String, Object?>{
  'propuestas': <Object?>[
    for (var i = 0; i < 5; i++)
      <String, Object?>{
        'id': 'prop-$i',
        'prendas': <Object?>[
          <String, Object?>{'garmentId': 'top-1', 'rol': 'superior'},
          <String, Object?>{'garmentId': 'pantalon-1', 'rol': 'inferior'},
          <String, Object?>{'garmentId': 'z-tenis', 'rol': 'calzado'},
        ],
        'explicacion': 'Conjunto $i',
      },
  ],
});

void main() {
  test('envía JWT y cuerpo del contrato al endpoint configurable', () async {
    late http.Request capturada;
    final cliente = MockClient((request) async {
      capturada = request;
      return http.Response(_cuerpoValido(), 200);
    });
    final servicio = GenerateOutfitService(
      client: cliente,
      baseUrl: 'https://api.test/',
      accessTokenProvider: () => 'jwt-1',
    );

    final respuesta = await servicio.generar(
      clima: 'lluvioso',
      estilo: const <String>['casual'],
      excluirFirmas: const <String>{'firma-1'},
    );

    expect(respuesta.propuestas, hasLength(5));
    expect(respuesta.propuestas.first.prendas, hasLength(3));
    expect(capturada.method, 'POST');
    expect(capturada.url.toString(), 'https://api.test/api/v1/generate-outfit');
    expect(capturada.headers['Authorization'], 'Bearer jwt-1');
    final cuerpo = jsonDecode(capturada.body) as Map<String, dynamic>;
    expect(cuerpo['clima'], 'lluvioso');
    expect(cuerpo['estilo'], <String>['casual']);
    expect(cuerpo['excluirFirmas'], <String>['firma-1']);
    // La clave de IA vive solo en el backend.
    expect(capturada.body, isNot(contains('GROQ')));
  });

  test('traduce 503, 502, 401 y red a fallos controlados', () async {
    Future<Object> fallo(
      Future<http.Response> Function(http.Request) responder,
    ) async {
      final servicio = GenerateOutfitService(
        client: MockClient(responder),
        baseUrl: 'https://api.test',
        accessTokenProvider: () => 'jwt',
      );
      try {
        await servicio.generar();
        fail('Debió lanzar un fallo controlado');
      } catch (error) {
        return error;
      }
    }

    expect(
      await fallo((_) async => http.Response('{}', 503)),
      isA<GenerateOutfitNoConfigurado>(),
    );
    expect(
      await fallo((_) async => http.Response('{}', 502)),
      isA<GenerateOutfitErrorServidor>(),
    );
    expect(
      await fallo((_) async => http.Response('{}', 401)),
      isA<GenerateOutfitSinSesion>(),
    );
    expect(
      await fallo((_) async => throw http.ClientException('caída')),
      isA<GenerateOutfitSinConexion>(),
    );
  });

  test('sin base o sin sesión no inventa una petición', () async {
    var llamadas = 0;
    final cliente = MockClient((_) async {
      llamadas++;
      return http.Response(_cuerpoValido(), 200);
    });
    final sinBase = GenerateOutfitService(
      client: cliente,
      baseUrl: '',
      accessTokenProvider: () => 'jwt',
    );
    await expectLater(
      sinBase.generar(),
      throwsA(isA<GenerateOutfitNoConfigurado>()),
    );
    final sinSesion = GenerateOutfitService(
      client: cliente,
      baseUrl: 'https://api.test',
      accessTokenProvider: () => null,
    );
    await expectLater(
      sinSesion.generar(),
      throwsA(isA<GenerateOutfitSinSesion>()),
    );
    expect(llamadas, 0);
  });

  test('una respuesta incompleta o inválida activa el respaldo', () async {
    final servicio = GenerateOutfitService(
      client: MockClient(
        (_) async =>
            http.Response(jsonEncode(<String, Object?>{'propuestas': []}), 200),
      ),
      baseUrl: 'https://api.test',
      accessTokenProvider: () => 'jwt',
    );
    await expectLater(
      servicio.generar(),
      throwsA(isA<GenerateOutfitErrorServidor>()),
    );
  });
}
