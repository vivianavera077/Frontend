import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/data/weather_normalizer.dart';

void main() {
  test('cuatro climas canónicos por temperatura', () {
    expect(WeatherNormalizer.normalizar(temperatura: 30), 'calido');
    expect(WeatherNormalizer.normalizar(temperatura: 18), 'templado');
    expect(WeatherNormalizer.normalizar(temperatura: 5), 'frio');
    expect(WeatherNormalizer.normalizar(temperatura: 10), 'templado');
    expect(WeatherNormalizer.normalizar(temperatura: 24), 'templado');
    expect(WeatherNormalizer.normalizar(temperatura: 24.1), 'calido');
  });

  test('precipitación o código WMO de lluvia gana sobre la temperatura', () {
    expect(
      WeatherNormalizer.normalizar(temperatura: 20, precipitacion: 0.2),
      'lluvioso',
    );
    for (final codigo in <int>[51, 61, 67, 80, 82, 95, 99]) {
      expect(
        WeatherNormalizer.normalizar(temperatura: 20, codigoWmo: codigo),
        'lluvioso',
        reason: 'WMO $codigo debe ser lluvioso',
      );
    }
    expect(
      WeatherNormalizer.normalizar(temperatura: 20, codigoWmo: 0),
      'templado',
    );
  });

  test('sin datos suficientes no se inventa un clima', () {
    expect(WeatherNormalizer.normalizar(), isNull);
    expect(WeatherNormalizer.normalizar(temperatura: double.nan), isNull);
    expect(WeatherNormalizer.normalizar(precipitacion: 0), isNull);
  });
}
