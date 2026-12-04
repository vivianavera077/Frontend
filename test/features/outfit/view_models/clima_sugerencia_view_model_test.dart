import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/data/location_provider.dart';
import 'package:stylemate/features/outfit/data/weather_service.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';
import '../support/fakes_clima.dart';

Future<OutfitGenerationViewModel> _vm({
  required FakeLocation ubicacion,
  required FakeWeather clima,
}) async {
  final armario = WardrobeViewModel(
    garmentService: FakeOutfitGarmentService(const []),
    uid: 'u-1',
  );
  await armario.load();
  return OutfitGenerationViewModel(
    uid: 'u-1',
    wardrobe: armario,
    locationProvider: ubicacion,
    weatherFetcher: clima,
  );
}

final LocationResult _autorizada = LocationResult(
  status: LocationStatus.autorizada,
  latitud: -0.1807,
  longitud: -78.4678,
);

void main() {
  test('abrir P18 no pide permiso: solo lo hace el botón', () async {
    final ubicacion = FakeLocation(_autorizada);
    final clima = FakeWeather(
      const WeatherReading(temperatura: 18, precipitacion: 0, codigoWmo: 2),
    );
    final vm = await _vm(ubicacion: ubicacion, clima: clima);
    expect(ubicacion.llamadas, 0);
    expect(vm.estadoClima, EstadoClima.idle);
    expect(vm.mensajeClima, isEmpty);
  });

  test('sugerencia exitosa es editable y confirmarla fija el clima', () async {
    final ubicacion = FakeLocation(_autorizada);
    final clima = FakeWeather(
      const WeatherReading(temperatura: 18, precipitacion: 0, codigoWmo: 2),
    );
    final vm = await _vm(ubicacion: ubicacion, clima: clima);

    await vm.sugerirClimaPorUbicacion();
    expect(ubicacion.llamadas, 1);
    expect(clima.llamadas, 1);
    expect(clima.latitud, -0.1807);
    expect(clima.longitud, -78.4678);
    expect(vm.estadoClima, EstadoClima.sugerido);
    expect(vm.sugerenciaClima, 'templado');
    expect(vm.mensajeClima, contains('Templado'));
    expect(vm.clima, isNull, reason: 'la sugerencia no fija el clima sola');
    expect(vm.puedeConfirmarSugerencia, isTrue);

    vm.confirmarSugerencia();
    expect(vm.clima, 'templado');
    expect(vm.estadoClima, EstadoClima.idle);

    vm.cambiarManualmente();
    expect(vm.clima, 'templado');
    expect(vm.mensajeClima, isEmpty);
  });

  test('la elección manual prevalece y no se pide permiso', () async {
    final ubicacion = FakeLocation(_autorizada);
    final clima = FakeWeather(
      const WeatherReading(temperatura: 30, precipitacion: 0, codigoWmo: 0),
    );
    final vm = await _vm(ubicacion: ubicacion, clima: clima);
    vm.setClima('frio');

    await vm.sugerirClimaPorUbicacion();
    expect(ubicacion.llamadas, 0);
    expect(clima.llamadas, 0);
    expect(vm.clima, 'frio');
    expect(vm.estadoClima, EstadoClima.manual);
    expect(vm.mensajeClima, contains('Frío'));
    expect(vm.puedeConfirmarSugerencia, isFalse);
  });

  test('denegación, red caída y sin datos degradan sin bloquear', () async {
    final denegada = FakeLocation(
      const LocationResult(status: LocationStatus.denegada),
    );
    final vmDenegada = await _vm(
      ubicacion: denegada,
      clima: FakeWeather(
        const WeatherReading(temperatura: 18, precipitacion: 0, codigoWmo: 2),
      ),
    );
    await vmDenegada.sugerirClimaPorUbicacion();
    expect(vmDenegada.estadoClima, EstadoClima.error);
    expect(vmDenegada.mensajeClima, contains('Puedes elegirlo manualmente'));
    expect(vmDenegada.puedeContinuar, isFalse);

    final sinDatos = await _vm(
      ubicacion: FakeLocation(_autorizada),
      clima: FakeWeather(null),
    );
    await sinDatos.sugerirClimaPorUbicacion();
    expect(sinDatos.estadoClima, EstadoClima.error);
    expect(sinDatos.mensajeClima, isNotEmpty);
    expect(sinDatos.mensajeClima, isNot(contains('Exception')));

    sinDatos.setOcasion('trabajo');
    sinDatos.setClima('frio');
    expect(sinDatos.puedeContinuar, isTrue);
  });

  test(
    'doble pulsación mientras consulta no pide dos veces la ubicación',
    () async {
      final ubicacion = FakeLocation(_autorizada);
      ubicacion.espera = Completer<LocationResult>();
      final vm = await _vm(
        ubicacion: ubicacion,
        clima: FakeWeather(
          const WeatherReading(temperatura: 18, precipitacion: 0, codigoWmo: 2),
        ),
      );

      final primera = vm.sugerirClimaPorUbicacion();
      final segunda = vm.sugerirClimaPorUbicacion();
      expect(ubicacion.llamadas, 1);
      ubicacion.espera!.complete(_autorizada);
      await Future.wait(<Future<void>>[primera, segunda]);
    },
  );
}
