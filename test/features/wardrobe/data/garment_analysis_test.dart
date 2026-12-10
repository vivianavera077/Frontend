// TASK-174: la categoría detectada debe ser la más específica entre las
// etiquetas de ML Kit, no la primera coincidencia, y las etiquetas genéricas no
// deben forzar categoría. La función es pura: se prueba sin dispositivo.

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_analysis.dart';

void main() {
  group('TASK-174 — categoriaDesdeEtiquetas', () {
    test('detecta prendas superiores', () {
      expect(
        categoriaDesdeEtiquetas(const <String>['Clothing', 'T-shirt', 'Top']),
        'blusas-tops',
      );
      expect(
        categoriaDesdeEtiquetas(const <String>['Sweatshirt', 'Sleeve']),
        'blusas-tops',
      );
      expect(
        categoriaDesdeEtiquetas(const <String>['Tank top']),
        'blusas-tops',
      );
      expect(
        categoriaDesdeEtiquetas(const <String>['Cardigan']),
        'blusas-tops',
      );
    });

    test('detecta pantalones', () {
      expect(
        categoriaDesdeEtiquetas(const <String>['Clothing', 'Jeans', 'Denim']),
        'pantalones',
      );
      expect(categoriaDesdeEtiquetas(const <String>['Leggings']), 'pantalones');
      expect(
        categoriaDesdeEtiquetas(const <String>['Cargo pants']),
        'pantalones',
      );
    });

    test('detecta vestidos y prendas de una pieza', () {
      expect(
        categoriaDesdeEtiquetas(const <String>['Clothing', 'Dress']),
        'vestidos',
      );
      expect(
        categoriaDesdeEtiquetas(const <String>['Evening gown']),
        'vestidos',
      );
      expect(categoriaDesdeEtiquetas(const <String>['Jumpsuit']), 'vestidos');
    });

    test('detecta faldas y shorts', () {
      expect(
        categoriaDesdeEtiquetas(const <String>['Clothing', 'Skirt']),
        'faldas',
      );
      expect(categoriaDesdeEtiquetas(const <String>['Shorts']), 'shorts');
      expect(categoriaDesdeEtiquetas(const <String>['Swim trunks']), 'shorts');
    });

    test('detecta chaquetas y abrigos', () {
      expect(
        categoriaDesdeEtiquetas(const <String>['Outerwear', 'Jacket']),
        'chaquetas',
      );
      expect(
        categoriaDesdeEtiquetas(const <String>['Trench coat']),
        'chaquetas',
      );
      expect(categoriaDesdeEtiquetas(const <String>['Blazer']), 'chaquetas');
    });

    test('detecta calzado', () {
      expect(
        categoriaDesdeEtiquetas(const <String>['Footwear', 'Sneakers']),
        'calzado',
      );
      expect(categoriaDesdeEtiquetas(const <String>['Flip-flops']), 'calzado');
      expect(categoriaDesdeEtiquetas(const <String>['High heels']), 'calzado');
    });

    test('detecta carteras', () {
      expect(
        categoriaDesdeEtiquetas(const <String>['Handbag', 'Bag']),
        'carteras',
      );
      expect(categoriaDesdeEtiquetas(const <String>['Backpack']), 'carteras');
      expect(categoriaDesdeEtiquetas(const <String>['Wallet']), 'carteras');
    });

    test('detecta accesorios', () {
      expect(
        categoriaDesdeEtiquetas(const <String>['Sunglasses', 'Jewelry']),
        'accesorios',
      );
      expect(categoriaDesdeEtiquetas(const <String>['Necklace']), 'accesorios');
      expect(
        categoriaDesdeEtiquetas(const <String>['Baseball cap']),
        'accesorios',
      );
    });

    test('solo etiquetas genéricas o desconocidas → null', () {
      expect(
        categoriaDesdeEtiquetas(const <String>[
          'Clothing',
          'Fashion',
          'Pattern',
          'Sleeve',
          'Collar',
          'Button',
        ]),
        isNull,
      );
      expect(
        categoriaDesdeEtiquetas(const <String>['Wall', 'Floor', 'Wood']),
        isNull,
      );
      expect(categoriaDesdeEtiquetas(const <String>[]), isNull);
    });

    test('las genéricas no bloquean una etiqueta específica', () {
      expect(
        categoriaDesdeEtiquetas(const <String>['Clothing', 'Fashion', 'Jeans']),
        'pantalones',
      );
      expect(
        categoriaDesdeEtiquetas(const <String>['Sleeve', 'T-shirt']),
        'blusas-tops',
      );
    });

    test('normaliza plurales y palabras compuestas', () {
      expect(
        categoriaDesdeEtiquetas(const <String>['T-shirts']),
        'blusas-tops',
      );
      expect(categoriaDesdeEtiquetas(const <String>['Dresses']), 'vestidos');
      expect(categoriaDesdeEtiquetas(const <String>['Shoes']), 'calzado');
      expect(categoriaDesdeEtiquetas(const <String>['Earrings']), 'accesorios');
    });

    test('la frase completa gana a una palabra suelta', () {
      // «Dress shirt» es una camisa formal, no un vestido.
      expect(
        categoriaDesdeEtiquetas(const <String>['Dress shirt']),
        'blusas-tops',
      );
      // «Bathing suit» es un traje de baño, no una chaqueta.
      expect(
        categoriaDesdeEtiquetas(const <String>['Bathing suit']),
        'vestidos',
      );
    });

    test('con varias candidatas gana la más específica, no la primera', () {
      // Regla: vestido/calzado > falda/short/pantalón > chaqueta > cartera >
      // accesorio > top.
      expect(
        categoriaDesdeEtiquetas(const <String>['Handbag', 'Dress']),
        'vestidos',
      );
      expect(categoriaDesdeEtiquetas(const <String>['Top', 'Skirt']), 'faldas');
      expect(
        categoriaDesdeEtiquetas(const <String>['T-shirt', 'Jacket']),
        'chaquetas',
      );
      expect(
        categoriaDesdeEtiquetas(const <String>['Top', 'Handbag']),
        'carteras',
      );
      expect(
        categoriaDesdeEtiquetas(const <String>['Necklace', 'Top']),
        'accesorios',
      );
    });

    test('en empate conserva la primera etiqueta (orden de confianza)', () {
      expect(
        categoriaDesdeEtiquetas(const <String>['Sneakers', 'Dress']),
        'calzado',
      );
      expect(
        categoriaDesdeEtiquetas(const <String>['Dress', 'Sneakers']),
        'vestidos',
      );
    });
  });
}
