import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';

GarmentFormState state({String categoria = '', String? subcategoria}) =>
    GarmentFormState(
      photo: const PreparedPhoto(
        localPath: '/tmp/foto.jpg',
        storagePath: 'uid-1/foto.jpg',
        signedUrl: 'https://firmado/foto.jpg',
      ),
      categoria: categoria,
      subcategoria: subcategoria,
    );

void main() {
  group('GarmentFormState (RF-206)', () {
    test('la categoría es obligatoria y el catálogo es cerrado', () {
      expect(state().isValid, isFalse);
      expect(state().validationError, isNotNull);
      expect(state(categoria: 'blusas-tops').isValid, isTrue);
      expect(GarmentFormState.categorias, hasLength(9));
      expect(
        GarmentFormState.categorias,
        containsAll(<String>[
          'blusas-tops',
          'pantalones',
          'faldas',
          'shorts',
          'vestidos',
          'chaquetas',
          'calzado',
          'carteras',
          'accesorios',
        ]),
      );
    });

    test(
      'TASK-044: subcategoría es estampado en base y subtipo en calzado',
      () {
        expect(state().subcategoriasDisponibles, isEmpty);
        expect(
          state(categoria: 'faldas').subcategoriasDisponibles,
          GarmentFormState.patrones,
        );
        expect(
          state(categoria: 'accesorios').subcategoriasDisponibles,
          containsAll(<String>['reloj', 'vincha', 'coletero']),
        );
        expect(
          state(categoria: 'calzado').subcategoriasDisponibles,
          hasLength(6),
        );
        expect(
          GarmentFormState.subcategoriasCalzado,
          containsAll(<String>[
            'tenis',
            'tacones',
            'sandalias',
            'botas',
            'mocasines',
            'otros',
          ]),
        );
        // Calzado sin subcategoría sigue siendo válido: es opcional.
        expect(state(categoria: 'calzado').isValid, isTrue);
      },
    );

    test(
      'copyWith es inmutable y limpia la subcategoría al salir de calzado',
      () {
        final withShoe = state(categoria: 'calzado', subcategoria: 'tenis');
        final changedColor = withShoe.copyWith(color: ' rojo ');
        expect(withShoe.color, '');
        expect(changedColor.color, ' rojo ');
        expect(changedColor.colorValue, 'rojo');

        final other = withShoe.copyWith(categoria: 'vestidos');
        expect(other.subcategoria, isNull);
        expect(withShoe.subcategoria, 'tenis');
      },
    );

    test('los campos vacíos se normalizan a nulo para la base', () {
      final form = state(categoria: 'pantalones');
      expect(form.colorValue, isNull);
      expect(form.estiloValue, isNull);
      expect(form.marcaValue, isNull);
      expect(form.esFavorita, isFalse);
    });
  });
}
