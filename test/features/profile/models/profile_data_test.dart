import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/services/profile_service.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';

/// Construcción del perfil propio desde la sesión autenticada (RF-106).
///
/// El nombre del metadata es opcional: vacío, en blanco o de tipo inesperado
/// debe mostrar el marcador acordado, nunca un dato inventado ni de otra cuenta.
void main() {
  group('ProfileData.fromSession (RF-106)', () {
    test('usa el nombre del metadata recortando espacios', () {
      final profile = ProfileData.fromSession(
        userId: 'user-1',
        email: 'ana@ejemplo.com',
        metadata: <String, dynamic>{'nombre': '  Ana  '},
      );

      expect(profile.userId, 'user-1');
      expect(profile.name, 'Ana');
      expect(profile.email, 'ana@ejemplo.com');
    });

    test('metadata sin nombre cae en «Sin nombre»', () {
      final profile = ProfileData.fromSession(
        userId: 'user-2',
        metadata: <String, dynamic>{},
      );

      expect(profile.name, ProfileData.fallbackName);
      expect(profile.name, 'Sin nombre');
      expect(profile.email, isNull);
    });

    test('nombre vacío, en blanco o de otro tipo cae en el marcador', () {
      for (final metadata in <Map<String, dynamic>?>[
        <String, dynamic>{'nombre': ''},
        <String, dynamic>{'nombre': '   '},
        <String, dynamic>{'nombre': 42},
        null,
      ]) {
        final profile = ProfileData.fromSession(
          userId: 'user-3',
          metadata: metadata,
        );
        expect(profile.name, 'Sin nombre');
      }
    });

    test('conserva el correo de la sesión o lo deja nulo', () {
      expect(
        ProfileData.fromSession(userId: 'u', email: 'x@y.com').email,
        'x@y.com',
      );
      expect(ProfileData.fromSession(userId: 'u').email, isNull);
    });

    test('expone el mensaje de preferencias vacías acordado', () {
      expect(
        ProfileData.emptyPreferencesMessage,
        'Todavía no has guardado preferencias',
      );
    });
  });

  group('ProfileData.fromRow (TASK-005, RF-107/108/109)', () {
    test('toma nombre y preferencias de profiles, correo de la sesión', () {
      final profile = ProfileData.fromRow(
        userId: 'user-1',
        email: 'ana@ejemplo.com',
        row: const ProfileRow(
          nombre: ' Ana ',
          estilos: <String>['casual', 'formal'],
          colores: <String>['azul'],
          tono: 'medio',
        ),
      );

      expect(profile.userId, 'user-1');
      expect(profile.email, 'ana@ejemplo.com');
      expect(profile.nombre, 'Ana');
      expect(profile.name, 'Ana');
      expect(profile.estilos, <String>['casual', 'formal']);
      expect(profile.colores, <String>['azul']);
      expect(profile.tono, 'medio');
      expect(profile.hasPreferences, isTrue);
    });

    test('nombre vacío conserva el marcador «Sin nombre»', () {
      final profile = ProfileData.fromRow(
        userId: 'user-2',
        email: null,
        row: const ProfileRow(nombre: '   '),
      );

      expect(profile.nombre, isNull);
      expect(profile.name, 'Sin nombre');
      expect(profile.hasPreferences, isFalse);
    });
  });
}
