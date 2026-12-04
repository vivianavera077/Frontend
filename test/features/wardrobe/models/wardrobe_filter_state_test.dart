import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/models/wardrobe_filter_state.dart';

void main() {
  test('estado inicial inactivo y clear restaura', () {
    const initial = WardrobeFilterState();
    expect(initial.isActive, isFalse);
    expect(initial.activeChips(), isEmpty);

    final active = initial
        .toggle(WardrobeFilterState.dimensionCategoria, 'pantalones')
        .toggle(WardrobeFilterState.dimensionColor, 'rojo');
    expect(active.isActive, isTrue);
    expect(active.clear(), const WardrobeFilterState());
    expect(active.clear().isActive, isFalse);
  });

  test('OR intra-dimensión y AND entre dimensiones', () {
    final filters = WardrobeFilterState(
      categorias: const <String>{'pantalones', 'faldas'},
      estilos: const <String>{'casual'},
    );
    expect(filters.matches(categoria: 'pantalones', estilo: 'casual'), isTrue);
    expect(filters.matches(categoria: 'faldas', estilo: 'formal'), isFalse);
    expect(filters.matches(categoria: 'vestidos', estilo: 'casual'), isFalse);
  });

  test('color compara nombre exacto personalizado y slug', () {
    final palette = WardrobeFilterState(colores: const <String>{'rojo'});
    expect(
      palette.matches(
        categoria: 'x',
        color: 'Rojo oscuro',
        colorDominante: 'rojo',
      ),
      isTrue,
    );
    expect(
      palette.matches(categoria: 'x', color: null, colorDominante: 'rojo'),
      isTrue,
    );

    final custom = WardrobeFilterState(colores: const <String>{'Azul Marino'});
    expect(custom.matches(categoria: 'x', color: 'Azul Marino'), isTrue);
    expect(
      custom.matches(categoria: 'x', color: 'Azul', colorDominante: 'azul'),
      isFalse,
    );
  });

  test('vacíos no excluyen salvo selección activa', () {
    const idle = WardrobeFilterState();
    expect(idle.matches(categoria: 'x'), isTrue);

    final occasions = WardrobeFilterState(ocasiones: const <String>{'trabajo'});
    expect(occasions.matches(categoria: 'x'), isFalse);
    expect(
      occasions.matches(categoria: 'x', ocasiones: const <String>['trabajo']),
      isTrue,
    );

    final favorites = WardrobeFilterState(favoritas: true);
    expect(favorites.matches(categoria: 'x', esFavorita: false), isFalse);
    expect(favorites.matches(categoria: 'x', esFavorita: true), isTrue);

    const notFavorite = WardrobeFilterState(favoritas: false);
    expect(notFavorite.matches(categoria: 'x'), isTrue);
  });

  test('clima por tokens y ocasión por intersección', () {
    final filters = WardrobeFilterState(
      climas: const <String>{'frío'},
      ocasiones: const <String>{'diario'},
    );
    expect(
      filters.matches(
        categoria: 'x',
        clima: 'cálido, frío',
        ocasiones: const <String>['diario', 'trabajo'],
      ),
      isTrue,
    );
    expect(
      filters.matches(
        categoria: 'x',
        clima: 'cálido',
        ocasiones: const <String>['diario'],
      ),
      isFalse,
    );
  });

  test('toggle alterna valores y activeChips identifica dimensión', () {
    final selected = const WardrobeFilterState()
        .toggle(WardrobeFilterState.dimensionCategoria, 'faldas')
        .toggle(WardrobeFilterState.dimensionCategoria, 'pantalones');
    expect(selected.categorias, <String>{'faldas', 'pantalones'});

    final one = selected.toggle(
      WardrobeFilterState.dimensionCategoria,
      'faldas',
    );
    expect(one.activeChips(), <WardrobeFilterChip>[
      const WardrobeFilterChip(
        dimension: WardrobeFilterState.dimensionCategoria,
        value: 'pantalones',
      ),
    ]);

    final favorite = one.toggle(WardrobeFilterState.dimensionFavoritas, 'true');
    expect(favorite.favoritas, isTrue);
    expect(
      favorite.toggle(WardrobeFilterState.dimensionFavoritas, 'true').favoritas,
      isNull,
    );
  });
}
