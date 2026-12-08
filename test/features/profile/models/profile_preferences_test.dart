import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';

/// IDs normalizados y etiquetas legibles acordados en el contrato TASK-005.
void main() {
  group('ProfilePreferenceCatalog (RF-107/108/109)', () {
    test('estilos y colores usan los IDs del contrato', () {
      expect(ProfilePreferenceCatalog.estiloIds, <String>[
        'casual',
        'formal',
        'deportivo',
      ]);
      expect(ProfilePreferenceCatalog.colorIds, <String>[
        'negro',
        'blanco',
        'gris',
        'azul',
        'rojo',
        'verde',
        'amarillo',
        'rosa',
        'morado',
        'beige',
        'cafe',
        'dorado',
        'plateado',
        'vino',
      ]);
    });

    test('tono ofrece seis opciones, la última es «prefiero no indicarlo»', () {
      expect(ProfilePreferenceCatalog.tonoIds, <String>[
        'claro',
        'medio-claro',
        'medio',
        'medio-oscuro',
        'oscuro',
        'prefiero-no-indicarlo',
      ]);
      expect(
        ProfilePreferenceCatalog.tonoLabels['prefiero-no-indicarlo'],
        'Prefiero no indicarlo',
      );
    });

    test('cada ID de color tiene nombre legible y muestra', () {
      for (final id in ProfilePreferenceCatalog.colorIds) {
        expect(
          ProfilePreferenceCatalog.colorLabels[id],
          isNotNull,
          reason: 'falta etiqueta para $id',
        );
        expect(
          ProfilePreferenceCatalog.colorSwatches[id],
          isNotNull,
          reason: 'falta muestra para $id',
        );
      }
      expect(ProfilePreferenceCatalog.colorLabels['cafe'], 'Café');
    });

    test('normalizar descarta desconocidos y duplicados sin inventar IDs', () {
      expect(
        ProfilePreferenceCatalog.normalizeEstilos(<String>[
          'desconocido',
          'formal',
          'casual',
          'formal',
        ]),
        <String>['casual', 'formal'],
      );
      expect(
        ProfilePreferenceCatalog.normalizeColores(<String>[
          'rojo',
          'rojo',
          'x',
        ]),
        <String>['rojo'],
      );
    });

    test('el resumen indica «Ninguno» cuando no hay selección', () {
      expect(
        ProfilePreferenceCatalog.summary(
          <String>[],
          ProfilePreferenceCatalog.estiloLabels,
        ),
        'Ninguno',
      );
      expect(
        ProfilePreferenceCatalog.summary(const <String>[
          'casual',
          'formal',
        ], ProfilePreferenceCatalog.estiloLabels),
        'Casual, Formal',
      );
    });
  });
}
