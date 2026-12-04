import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/color_normalizer.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

void main() {
  group('slugColor — normalizador determinista', () {
    test('ejemplos acordados', () {
      expect(slugColor('Rosa pastel'), 'rosa-pastel');
      expect(slugColor('Azul marino'), 'azul-marino');
      expect(slugColor('Beige claro'), 'beige-claro');
    });

    test('quita tildes, ñ, mayúsculas y colapsa separadores', () {
      expect(slugColor('Café con leche'), 'cafe-con-leche');
      expect(slugColor('Piña colada'), 'pina-colada');
      expect(slugColor('  AZUL   marino!!  '), 'azul-marino');
      expect(slugColor('--Rosa__pastel--'), 'rosa-pastel');
    });

    test('la misma entrada produce siempre el mismo slug', () {
      expect(slugColor('Rosa pastel'), slugColor('Rosa pastel'));
      expect(slugColor('Rosa pastel'), slugColor('  rosa PASTEL '));
    });
  });

  group('validarColorPersonalizado', () {
    test('acepta nombres útiles y recorta antes de medir', () {
      expect(validarColorPersonalizado('Rosa pastel'), isNull);
      expect(validarColorPersonalizado('  Verde menta  '.trim()), isNull);
      expect(validarColorPersonalizado('a' * 40), isNull);
    });

    test('rechaza vacío, demasiado largo, solo símbolos y una letra', () {
      expect(
        validarColorPersonalizado('   '),
        WardrobeMessages.customColorEmpty,
      );
      expect(
        validarColorPersonalizado('a' * 41),
        WardrobeMessages.customColorTooLong,
      );
      expect(
        validarColorPersonalizado('123@@'),
        WardrobeMessages.customColorInvalid,
      );
      expect(
        validarColorPersonalizado('a1'),
        WardrobeMessages.customColorTooShort,
      );
    });
  });
}
