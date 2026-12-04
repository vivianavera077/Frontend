import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/wardrobe_filter_state.dart';

void main() {
  group('RF-219 — filtro de disponibilidad (7.ª dimensión)', () {
    test('OR intra-dimensión y etiqueta legible del estado', () {
      final filters = WardrobeFilterState(
        disponibilidad: const <String>{
          Disponibilidad.lavanderia,
          Disponibilidad.prestada,
        },
      );
      expect(filters.isActive, isTrue);
      expect(
        filters.matches(
          categoria: 'x',
          estadoDisponibilidad: Disponibilidad.lavanderia,
        ),
        isTrue,
      );
      expect(
        filters.matches(
          categoria: 'x',
          estadoDisponibilidad: Disponibilidad.prestada,
        ),
        isTrue,
      );
      expect(
        filters.matches(
          categoria: 'x',
          estadoDisponibilidad: Disponibilidad.disponible,
        ),
        isFalse,
      );
      expect(
        Disponibilidad.etiqueta(Disponibilidad.guardadaTemporada),
        'Guardada por temporada',
      );
    });

    test('AND entre disponibilidad y categoría; chip con su dimensión', () {
      final filters = const WardrobeFilterState()
          .toggle(
            WardrobeFilterState.dimensionDisponibilidad,
            Disponibilidad.disponible,
          )
          .toggle(WardrobeFilterState.dimensionCategoria, 'faldas');

      expect(
        filters.matches(
          categoria: 'faldas',
          estadoDisponibilidad: Disponibilidad.disponible,
        ),
        isTrue,
      );
      expect(
        filters.matches(
          categoria: 'pantalones',
          estadoDisponibilidad: Disponibilidad.disponible,
        ),
        isFalse,
      );
      expect(
        filters.matches(
          categoria: 'faldas',
          estadoDisponibilidad: Disponibilidad.prestada,
        ),
        isFalse,
      );
      expect(
        filters.activeChips(),
        contains(
          const WardrobeFilterChip(
            dimension: WardrobeFilterState.dimensionDisponibilidad,
            value: Disponibilidad.disponible,
          ),
        ),
      );
      expect(filters.clear().isActive, isFalse);
    });
  });

  group('RF-221 — subcategoría de calzado (comparación exacta)', () {
    test('botas no satisface tacones; no calzado queda fuera', () {
      final tacones = WardrobeFilterState(
        subcategoriaCalzado: const <String>{'tacones'},
      );
      expect(
        tacones.matches(categoria: 'calzado', subcategoria: 'tacones'),
        isTrue,
      );
      expect(
        tacones.matches(categoria: 'calzado', subcategoria: 'botas'),
        isFalse,
      );
      expect(
        tacones.matches(categoria: 'faldas', subcategoria: 'tacones'),
        isFalse,
      );
      expect(
        tacones.matches(categoria: 'calzado', subcategoria: null),
        isFalse,
      );
    });

    test('OR entre subcategorías y chip activo con su dimensión', () {
      final filters = const WardrobeFilterState()
          .toggle(WardrobeFilterState.dimensionSubcategoriaCalzado, 'botas')
          .toggle(
            WardrobeFilterState.dimensionSubcategoriaCalzado,
            'sandalias',
          );

      expect(
        filters.matches(categoria: 'calzado', subcategoria: 'botas'),
        isTrue,
      );
      expect(
        filters.matches(categoria: 'calzado', subcategoria: 'sandalias'),
        isTrue,
      );
      expect(
        filters.matches(categoria: 'calzado', subcategoria: 'tenis'),
        isFalse,
      );
      expect(
        filters.activeChips(),
        containsAll(<WardrobeFilterChip>[
          const WardrobeFilterChip(
            dimension: WardrobeFilterState.dimensionSubcategoriaCalzado,
            value: 'botas',
          ),
          const WardrobeFilterChip(
            dimension: WardrobeFilterState.dimensionSubcategoriaCalzado,
            value: 'sandalias',
          ),
        ]),
      );
    });
  });
}
