import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/auth/validation/auth_validators.dart';

void main() {
  group('AuthValidators — RF-102 (validación de formulario)', () {
    test('acepta correo válido y normaliza trim + dominio', () {
      expect(AuthValidators.validateEmail('ana@ejemplo.com'), isNull);
      expect(
        AuthValidators.normalizeEmail('  Ana@Ejemplo.COM '),
        'Ana@ejemplo.com',
      );
      expect(AuthValidators.validateEmail('ana@corre'), isNotNull);
      expect(AuthValidators.validateEmail(''), isNotNull);
      expect(AuthValidators.validateEmail('a@b.c'), isNotNull);
    });

    test('rechaza correos con longitud mayor a 254 caracteres', () {
      final longEmail = 'a${'x'.padRight(300, 'x')}@ejemplo.com';
      expect(AuthValidators.validateEmail(longEmail), isNotNull);
    });

    test('valida contraseña con mínimo de 8 caracteres sin trim', () {
      expect(AuthValidators.validatePassword(null), isNotNull);
      expect(AuthValidators.validatePassword(''), isNotNull);
      expect(AuthValidators.validatePassword('abc'), isNotNull);
      expect(AuthValidators.validatePassword('Password123'), isNull);
    });

    test('valida confirmación exacta', () {
      expect(
        AuthValidators.validateConfirmPassword('Password123', 'Password123'),
        isNull,
      );
      expect(
        AuthValidators.validateConfirmPassword('Password123', 'Password124'),
        isNotNull,
      );
      expect(
        AuthValidators.validateConfirmPassword('Password123', ''),
        isNotNull,
      );
    });

    test('exige aceptación de términos', () {
      expect(AuthValidators.validateTermsAccepted(false), isNotNull);
      expect(AuthValidators.validateTermsAccepted(true), isNull);
    });
  });
}
