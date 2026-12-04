import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/models/subcategoria_catalog.dart';
import 'package:stylemate/features/wardrobe/models/wardrobe_filter_state.dart';

const PreparedPhoto _foto = PreparedPhoto(
  localPath: '/tmp/f.jpg',
  storagePath: 'u/f.jpg',
  signedUrl: 'https://firma.invalid/f.jpg',
);

GarmentFormState _form({
  String categoria = 'blusas-tops',
  String? subcategoria,
  String estilo = '',
}) => GarmentFormState(
  photo: _foto,
  categoria: categoria,
  subcategoria: subcategoria,
  estilo: estilo,
);

void main() {
  group('TASK-044 — catálogo único de subcategorías', () {
    test('un concepto, un ID y sinónimos de solo lectura', () {
      expect(SubcategoriaCatalog.canonico(' Collar '), 'cadena');
      expect(SubcategoriaCatalog.canonico('moño'), 'mono');
      expect(SubcategoriaCatalog.canonico('lunares'), 'puntos');
      expect(SubcategoriaCatalog.etiqueta('cinturon'), 'Cinturón');
      expect(SubcategoriaCatalog.accesorios, contains('vincha'));
      expect(SubcategoriaCatalog.accesorios, contains('coletero'));
      // `cartera` pertenece a su categoría: no se ofrece dos veces.
      expect(SubcategoriaCatalog.accesorios, isNot(contains('cartera')));
      expect(SubcategoriaCatalog.carteras, <String>['cartera']);
    });

    test('el estampado solo se persiste en categorías base', () {
      final base = _form(subcategoria: 'rayas');
      expect(base.patronValue, 'rayas');
      expect(base.subcategoriasDisponibles, SubcategoriaCatalog.patrones);

      final calzado = _form(categoria: 'calzado', subcategoria: 'botas');
      expect(calzado.patronValue, isNull);
      expect(calzado.subcategoriasDisponibles, contains('botas'));

      final accesorio = _form(categoria: 'accesorios', subcategoria: 'vincha');
      expect(accesorio.patronValue, isNull);
      expect(accesorio.subcategoriasDisponibles, contains('vincha'));
    });

    test(
      'el cabello usa la categoría accesorios: no se crea otra categoría',
      () {
        expect(GarmentFormState.categorias, hasLength(9));
        expect(
          GarmentFormState.categorias,
          isNot(contains(anyOf('cabello', 'accesorios-cabello'))),
        );
        final opciones = _form(categoria: 'accesorios')
            .subcategoriasDisponibles;
        expect(
          opciones,
          containsAll(<String>[
            'vincha',
            'lazo',
            'mono',
            'pinza',
            'broche_cabello',
            'coletero',
            'otro',
          ]),
        );
        final prenda = Garment.fromMap(<String, dynamic>{
          'id': 'g-cabello',
          'photo_path': 'u/vincha.jpg',
          'categoria': 'accesorios',
          'subcategoria': 'vincha',
          'created_at': '2026-11-21T10:00:00Z',
        });
        expect(prenda.categoria, 'accesorios');
        expect(prenda.subcategoria, 'vincha');
        expect(prenda.patron, isNull);
        expect(GarmentFormState.fromGarment(prenda).subcategoria, 'vincha');
      },
    );

    test('multi-estilo sin migración y retrocompatible con un solo ID', () {
      expect(_form(estilo: 'casual').estilosValue, <String>['casual']);
      final multi = _form(estilo: 'casual, formal');
      expect(multi.estilosValue, <String>['casual', 'formal']);
      expect(multi.estiloValue, 'casual, formal');
      final sinDuplicados = _form(estilo: 'casual, formal, casual');
      expect(sinDuplicados.estilosValue, <String>['casual', 'formal']);

      final agregado = multi.copyWith(
        estilos: <String>['formal', 'deportivo', 'formal'],
      );
      expect(agregado.estilo, 'formal, deportivo');
    });

    test('cambiar de categoría no deja un subtipo oculto', () {
      final accesorio = _form(categoria: 'accesorios', subcategoria: 'pinza');
      expect(accesorio.copyWith(categoria: 'vestidos').subcategoria, isNull);
      expect(
        _form(
          categoria: 'faldas',
          subcategoria: 'floral',
        ).copyWith(categoria: 'vestidos').subcategoria,
        'floral',
      );
    });

    test(
      'Garment conserva los estilos históricos y solo expone patrones base',
      () {
        final prenda = Garment.fromMap(<String, dynamic>{
          'id': 'g-1',
          'photo_path': 'u/g.jpg',
          'categoria': 'blusas-tops',
          'estilo': 'casual, formal',
          'subcategoria': 'floral',
          'created_at': '2026-11-21T10:00:00Z',
        });
        expect(prenda.estilosIds, <String>['casual', 'formal']);
        expect(prenda.patron, 'floral');

        final calzado = Garment.fromMap(<String, dynamic>{
          'id': 'g-2',
          'photo_path': 'u/z.jpg',
          'categoria': 'calzado',
          'subcategoria': 'botas',
          'created_at': '2026-11-21T10:00:00Z',
        });
        expect(calzado.patron, isNull);
      },
    );

    test('filtro exacto de estampado y subtipos', () {
      const base = WardrobeFilterState();
      final filtrado = base.toggle(
        WardrobeFilterState.dimensionSubcategoria,
        'vincha',
      );
      expect(
        filtrado.matches(categoria: 'accesorios', subcategoria: 'vincha'),
        isTrue,
      );
      expect(
        filtrado.matches(categoria: 'accesorios', subcategoria: 'reloj'),
        isFalse,
      );
      expect(filtrado.activeChips(), hasLength(1));

      final multi = base.copyWith(estilos: <String>{'formal'});
      expect(
        multi.matches(
          categoria: 'faldas',
          estilos: <String>['casual', 'formal'],
        ),
        isTrue,
      );
      expect(multi.matches(categoria: 'faldas', estilo: 'casual'), isFalse);
    });
  });
}
