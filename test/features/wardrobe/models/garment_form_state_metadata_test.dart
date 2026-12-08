import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';

GarmentFormState metadataState() => GarmentFormState(
  photo: const PreparedPhoto(
    localPath: '/tmp/foto.jpg',
    storagePath: 'uid-1/foto.jpg',
    signedUrl: 'https://firmado/foto.jpg',
  ),
  categoria: 'blusas-tops',
);

void main() {
  group('GarmentFormState — metadatos RF-207/208/209', () {
    test('solo la categoría es obligatoria; el resto es opcional', () {
      final form = metadataState();
      expect(form.isValid, isTrue);
      expect(form.nombreEtiquetaValue, isNull);
      expect(form.colorDominante, isNull);
      expect(form.climaValue, isNull);
      expect(form.ocasionesValue, isEmpty);
      expect(form.subcategoria, isNull);
    });

    test('reutiliza los catálogos de 3 estilos y 14 colores', () {
      expect(GarmentFormState.estilos, ProfilePreferenceCatalog.estiloIds);
      expect(GarmentFormState.colores, ProfilePreferenceCatalog.colorIds);
      expect(GarmentFormState.estilos, hasLength(3));
      expect(GarmentFormState.colores, hasLength(14));
    });

    test('normaliza nombre, colorId, clima y ocasiones para la base', () {
      final form = metadataState().copyWith(
        nombreEtiqueta: '  Blusa blanca  ',
        colorId: 'blanco',
        estilo: 'casual',
        clima: <String>{' cálido ', '', 'lluvia'},
        ocasiones: <String>{' trabajo ', 'diario'},
      );

      expect(form.nombreEtiquetaValue, 'Blusa blanca');
      expect(form.colorDominante, 'blanco');
      expect(form.colorValue, 'blanco');
      expect(form.estiloValue, 'casual');
      expect(form.climaValue, 'cálido, lluvia');
      expect(form.ocasionesValue, <String>['trabajo', 'diario']);
    });

    test(
      'copyWith permite limpiar colorId y conjuntos sin mutar el original',
      () {
        final original = metadataState().copyWith(
          colorId: 'rojo',
          clima: <String>{'frío'},
          ocasiones: <String>{'fiesta'},
        );
        final cleared = original.copyWith(
          colorId: null,
          clima: <String>{},
          ocasiones: <String>{},
        );

        expect(original.colorDominante, 'rojo');
        expect(original.clima, <String>{'frío'});
        expect(cleared.colorDominante, isNull);
        expect(cleared.climaValue, isNull);
        expect(cleared.ocasionesValue, isEmpty);
      },
    );

    test('accesorios: guarda varios IDs canónicos en la misma columna', () {
      final form = metadataState().copyWith(
        categoria: 'accesorios',
        subcategoria: 'Aretes, cadena, pulsera',
      );

      expect(form.subcategoria, 'aretes,cadena,pulsera');
      // Valor antiguo de un solo ID: se sigue leyendo igual.
      expect(form.copyWith(subcategoria: 'pulsera').subcategoria, 'pulsera');
    });

    test('accesorios: cabello general e IDs históricos conviven', () {
      final form = metadataState().copyWith(
        categoria: 'accesorios',
        subcategoria: 'cabello',
      );

      expect(form.subcategoria, 'cabello');
      expect(form.copyWith(subcategoria: 'moño').subcategoria, 'mono');
      expect(
        form.copyWith(subcategoria: 'lazo, aretes').subcategoria,
        'lazo,aretes',
      );
    });

    test('otras categorías conservan un único valor', () {
      final form = metadataState().copyWith(
        categoria: 'calzado',
        subcategoria: 'tenis',
      );

      expect(form.subcategoria, 'tenis');
      expect(form.copyWith(subcategoria: 'tenis, botas').subcategoria, isNull);
    });
  });
}
