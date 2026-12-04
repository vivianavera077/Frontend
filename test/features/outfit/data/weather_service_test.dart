import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/features/outfit/data/weather_service.dart';

/// Cliente falso basado en `MockClient`: `http.Client` no tiene constructor
/// generativo, por eso no se puede extender directamente.
class FakeHttp {
  FakeHttp(this.statusCode, this.body, {this.fallar});

  final int statusCode;
  final String body;
  final Object? fallar;
  Uri? ultimaUri;

  late final http.Client client = MockClient((request) async {
    ultimaUri = request.url;
    if (fallar != null) {
      throw fallar!;
    }
    return http.Response(body, statusCode);
  });
}

void main() {
  test(
    'éxito: parseo defensivo y URI sin clave ni datos persistentes',
    () async {
      final http = FakeHttp(
        200,
        jsonEncode(<String, Object?>{
          'current': <String, Object?>{
            'temperature_2m': 18.4,
            'precipitation': 0,
            'weather_code': 2,
          },
        }),
      );
      final servicio = WeatherService(client: http.client);

      final lectura = await servicio.obtenerClima(
        latitud: -0.1807,
        longitud: -78.4678,
      );

      expect(lectura, isNotNull);
      expect(lectura!.temperatura, 18.4);
      expect(lectura.precipitacion, 0);
      expect(lectura.codigoWmo, 2);
      expect(http.ultimaUri!.host, 'api.open-meteo.com');
      expect(http.ultimaUri!.path, '/v1/forecast');
      final params = http.ultimaUri!.queryParameters;
      expect(params['latitude'], '-0.1807');
      expect(params['longitude'], '-78.4678');
      expect(params['current'], contains('temperature_2m'));
      expect(params['timezone'], 'auto');
      expect(params.containsKey('apikey'), isFalse);
      expect(params.containsKey('api_key'), isFalse);
      expect(params.containsKey('start_date'), isFalse);
    },
  );

  test(
    'fecha dentro del pronóstico usa daily; fuera de rango usa current',
    () async {
      final fecha = DateTime(2026, 11, 25, 23, 30);
      final http = FakeHttp(
        200,
        jsonEncode(<String, Object?>{
          'current': <String, Object?>{
            'temperature_2m': 31,
            'precipitation': 0,
            'weather_code': 0,
          },
          'daily': <String, Object?>{
            'time': <String>['2026-11-24', '2026-11-25'],
            'weather_code': <int>[3, 61],
            'temperature_2m_max': <double>[22, 12],
            'precipitation_sum': <double>[0, 1.4],
          },
        }),
      );
      final servicio = WeatherService(client: http.client);

      final dentro = await servicio.obtenerClima(
        latitud: 1,
        longitud: 2,
        fecha: fecha,
      );
      expect(dentro!.temperatura, 12);
      expect(dentro.codigoWmo, 61);
      expect(http.ultimaUri!.queryParameters['start_date'], '2026-11-25');
      expect(http.ultimaUri!.queryParameters['end_date'], '2026-11-25');

      final httpFuera = FakeHttp(
        200,
        jsonEncode(<String, Object?>{
          'current': <String, Object?>{
            'temperature_2m': 31,
            'precipitation': 0,
            'weather_code': 0,
          },
          'daily': <String, Object?>{
            'time': <String>['2026-11-24'],
            'weather_code': <int>[61],
            'temperature_2m_max': <double>[12],
            'precipitation_sum': <double>[1.4],
          },
        }),
      );
      final fuera = await WeatherService(client: httpFuera.client)
          .obtenerClima(latitud: 1, longitud: 2, fecha: DateTime(2026, 12, 20));
      expect(fuera!.temperatura, 31);
      expect(fuera.codigoWmo, 0);
    },
  );

  test('error HTTP, red caída y sin pronóstico degradan a null', () async {
    final errorHTTP = await WeatherService(client: FakeHttp(500, '{}').client)
        .obtenerClima(latitud: 1, longitud: 2);
    expect(errorHTTP, isNull);

    final red = await WeatherService(
      client: FakeHttp(200, '', fallar: StateError('sin red')).client,
    ).obtenerClima(latitud: 1, longitud: 2);
    expect(red, isNull);

    final sinDatos = await WeatherService(
      client: FakeHttp(200, jsonEncode(<String, Object?>{})).client,
    ).obtenerClima(latitud: 1, longitud: 2);
    expect(sinDatos, isNull);

    final cuerpoRoto = await WeatherService(
      client: FakeHttp(200, '{no es json').client,
    ).obtenerClima(latitud: 1, longitud: 2);
    expect(cuerpoRoto, isNull);
  });
}
