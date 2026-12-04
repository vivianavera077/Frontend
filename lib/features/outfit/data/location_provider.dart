import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Resultado de la única acción que puede pedir ubicación en P18.
enum LocationStatus { autorizada, denegada, sinServicio, error }

@immutable
class LocationResult {
  const LocationResult({required this.status, this.latitud, this.longitud});

  final LocationStatus status;
  final double? latitud;
  final double? longitud;

  bool get ok =>
      status == LocationStatus.autorizada &&
      latitud != null &&
      longitud != null;
}

/// Contrato inyectable: permite probar la degradación sin permisos reales.
abstract class LocationProvider {
  Future<LocationResult> ubicacionBajoDemanda();
}

/// Implementación Android/Web con `geolocator`.
///
/// El permiso se solicita **solo** cuando se invoca este método desde el botón
/// «Usar mi ubicación». En Web, `geolocator_web` usa el permiso del navegador:
/// no hay permiso nativo ni entrada adicional en el manifiesto Android.
class GeolocatorLocationProvider implements LocationProvider {
  const GeolocatorLocationProvider();

  @override
  Future<LocationResult> ubicacionBajoDemanda() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult(status: LocationStatus.sinServicio);
      }

      var permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
      }
      if (permiso != LocationPermission.always &&
          permiso != LocationPermission.whileInUse) {
        return const LocationResult(status: LocationStatus.denegada);
      }

      final posicion = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
      return LocationResult(
        status: LocationStatus.autorizada,
        latitud: posicion.latitude,
        longitud: posicion.longitude,
      );
    } catch (_) {
      return const LocationResult(status: LocationStatus.error);
    }
  }
}
