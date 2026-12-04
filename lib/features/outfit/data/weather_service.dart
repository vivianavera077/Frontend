import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Lectura mínima y real del pronóstico. No guarda coordenadas ni expone la
/// respuesta cruda del proveedor a la interfaz.
@immutable
class WeatherReading {
  const WeatherReading({this.temperatura, this.precipitacion, this.codigoWmo});

  final double? temperatura;
  final double? precipitacion;
  final int? codigoWmo;
}

/// Contrato inyectable: la interfaz nunca llama a `http` directamente.
abstract class WeatherFetcher {
  Future<WeatherReading?> obtenerClima({
    required double latitud,
    required double longitud,
    DateTime? fecha,
  });
}

/// Clima exterior opcional (RF-304) con el cliente `http` ya existente.
///
/// Las coordenadas entran como argumentos de la petición y viven solo en
/// variables locales: no se guardan, no se registran y nunca se envían a
/// Supabase. Ante cualquier fallo se devuelve `null` para degradar a selección
/// manual sin mensaje técnico.
class WeatherService implements WeatherFetcher {
  WeatherService({
    http.Client? client,
    this.timeout = const Duration(seconds: 8),
  }) : _clienteInyectado = client;

  final http.Client? _clienteInyectado;
  http.Client? _clienteLocal;

  /// El cliente se crea solo si se usa: construir el ViewModel no abre red.
  http.Client get _client =>
      _clienteInyectado ?? (_clienteLocal ??= http.Client());

  final Duration timeout;

  static const String host = 'api.open-meteo.com';
  static const String path = '/v1/forecast';
  static const String _camposActuales =
      'temperature_2m,precipitation,weather_code';
  static const String _camposDiarios =
      'weather_code,temperature_2m_max,precipitation_sum';

  /// URI pública y sin clave. Con fecha se pide también el pronóstico diario;
  /// si la fecha queda fuera del rango, el llamador usa los valores `current`.
  Uri construirUri({
    required double latitud,
    required double longitud,
    DateTime? fecha,
  }) {
    final parametros = <String, String>{
      'latitude': latitud.toStringAsFixed(4),
      'longitude': longitud.toStringAsFixed(4),
      'current': _camposActuales,
      'timezone': 'auto',
    };
    final fechaCivil = _fechaCivil(fecha);
    if (fechaCivil != null) {
      parametros['daily'] = _camposDiarios;
      parametros['start_date'] = fechaCivil;
      parametros['end_date'] = fechaCivil;
    }
    return Uri.https(host, path, parametros);
  }

  @override
  Future<WeatherReading?> obtenerClima({
    required double latitud,
    required double longitud,
    DateTime? fecha,
  }) async {
    if (latitud.isNaN ||
        latitud.isInfinite ||
        longitud.isNaN ||
        longitud.isInfinite) {
      return null;
    }
    final uri = construirUri(
      latitud: latitud,
      longitud: longitud,
      fecha: fecha,
    );
    try {
      final respuesta = await _client.get(uri).timeout(timeout);
      if (respuesta.statusCode != 200) {
        return null;
      }
      final dynamic decodificado;
      try {
        decodificado = jsonDecode(respuesta.body);
      } on FormatException {
        return null;
      }
      return _leer(decodificado, fecha);
    } catch (_) {
      return null;
    }
  }

  WeatherReading? _leer(Object? decodificado, DateTime? fecha) {
    if (decodificado is! Map) {
      return null;
    }
    final actual = decodificado['current'];
    double? temperatura;
    double? precipitacion;
    int? codigoWmo;
    if (actual is Map) {
      temperatura = _numero(actual['temperature_2m'])?.toDouble();
      precipitacion = _numero(actual['precipitation'])?.toDouble();
      codigoWmo = _entero(actual['weather_code']);
    }

    final fechaCivil = _fechaCivil(fecha);
    if (fechaCivil != null) {
      final diario = decodificado['daily'];
      if (diario is Map && diario['time'] is List) {
        final tiempos = diario['time'] as List;
        final indice = tiempos.indexWhere(
          (valor) => valor is String && valor.startsWith(fechaCivil),
        );
        if (indice >= 0) {
          final tempDia = _numero(
            _enLista(diario['temperature_2m_max'], indice),
          )?.toDouble();
          final lluviaDia = _numero(
            _enLista(diario['precipitation_sum'], indice),
          )?.toDouble();
          final codigoDia = _entero(_enLista(diario['weather_code'], indice));
          if (tempDia != null || lluviaDia != null || codigoDia != null) {
            temperatura = tempDia ?? temperatura;
            precipitacion = lluviaDia ?? precipitacion;
            codigoWmo = codigoDia ?? codigoWmo;
          }
        }
      }
    }

    if (temperatura == null && precipitacion == null && codigoWmo == null) {
      return null;
    }
    return WeatherReading(
      temperatura: temperatura,
      precipitacion: precipitacion,
      codigoWmo: codigoWmo,
    );
  }

  static Object? _enLista(Object? valor, int indice) =>
      valor is List && indice < valor.length ? valor[indice] : null;

  static num? _numero(Object? valor) {
    if (valor is num) {
      return valor;
    }
    if (valor is String) {
      return num.tryParse(valor);
    }
    return null;
  }

  static int? _entero(Object? valor) => _numero(valor)?.round();

  static String? _fechaCivil(DateTime? fecha) {
    if (fecha == null) {
      return null;
    }
    final anio = fecha.year.toString().padLeft(4, '0');
    final mes = fecha.month.toString().padLeft(2, '0');
    final dia = fecha.day.toString().padLeft(2, '0');
    return '$anio-$mes-$dia';
  }
}
