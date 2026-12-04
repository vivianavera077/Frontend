import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/data/services/profile_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

SupabaseClient _client(Future<http.Response> Function(http.Request) handler) =>
    SupabaseClient(
      'http://localhost:54321',
      'clave-publica-de-prueba',
      httpClient: MockClient(handler),
    );

void main() {
  group('RF-609 — degradación sin migración real', () {
    test('columna inexistente: fetch devuelve 7 y no lanza', () async {
      final vistos = <http.Request>[];
      final client = _client((request) async {
        vistos.add(request);
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': 'column does not exist',
            'code': '42703',
          }),
          400,
          request: request,
        );
      });
      addTearDown(client.dispose);
      final servicio = SupabaseProfileService(client: client);

      final umbral = await servicio.fetchRepeticionUmbral('uid-propio');
      expect(umbral, 7);
      expect(
        vistos.single.url.queryParameters['select'],
        'repeticion_umbral_dias',
      );
    });

    test('columna inexistente: update devuelve false y no lanza', () async {
      final client = _client(
        (request) async => http.Response(
          jsonEncode(<String, dynamic>{'message': 'column does not exist'}),
          400,
          request: request,
        ),
      );
      addTearDown(client.dispose);
      final servicio = SupabaseProfileService(client: client);
      expect(await servicio.updateRepeticionUmbral('uid-propio', 14), isFalse);
    });

    test('columna disponible: lee y escribe el valor elegido', () async {
      http.Request? lectura;
      http.Request? escritura;
      final client = _client((request) async {
        if (request.method == 'GET') {
          lectura = request;
          return http.Response(
            jsonEncode(<String, dynamic>{'repeticion_umbral_dias': 30}),
            200,
            request: request,
          );
        }
        escritura = request;
        return httpResponse(request);
      });
      addTearDown(client.dispose);
      final servicio = SupabaseProfileService(client: client);
      expect(await servicio.fetchRepeticionUmbral('uid-propio'), 30);
      expect(await servicio.updateRepeticionUmbral('uid-propio', 3), isTrue);
      expect(jsonDecode(escritura!.body)['repeticion_umbral_dias'], 3);
      expect(lectura!.method, 'GET');
    });
  });
}

http.Response httpResponse(http.Request request) =>
    http.Response('', 204, request: request);
