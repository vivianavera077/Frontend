import 'dart:async';

import 'package:stylemate/features/outfit/data/location_provider.dart';
import 'package:stylemate/features/outfit/data/weather_service.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Ubicación controlada: nunca usa el plugin en pruebas.
class FakeLocation extends LocationProvider {
  FakeLocation(this.resultado);

  final LocationResult resultado;
  int llamadas = 0;
  Completer<LocationResult>? espera;

  @override
  Future<LocationResult> ubicacionBajoDemanda() async {
    llamadas++;
    final espera = this.espera;
    if (espera != null) {
      return espera.future;
    }
    return resultado;
  }
}

class FakeWeather extends WeatherFetcher {
  FakeWeather(this.lectura);

  final WeatherReading? lectura;
  int llamadas = 0;
  double? latitud;
  double? longitud;
  DateTime? fecha;

  @override
  Future<WeatherReading?> obtenerClima({
    required double latitud,
    required double longitud,
    DateTime? fecha,
  }) async {
    llamadas++;
    this.latitud = latitud;
    this.longitud = longitud;
    this.fecha = fecha;
    return lectura;
  }
}

/// Prenda de prueba con la categoría real del catálogo (RF-305/306).
Garment prendaCategoria(
  String id, {
  required String categoria,
  String? subcategoria,
  bool activa = true,
  String disponibilidad = Disponibilidad.disponible,
}) => Garment(
  id: id,
  photoPath: 'u/$id.jpg',
  categoria: categoria,
  subcategoria: subcategoria,
  createdAt: DateTime(2026),
  activa: activa,
  disponibilidad: disponibilidad,
);
