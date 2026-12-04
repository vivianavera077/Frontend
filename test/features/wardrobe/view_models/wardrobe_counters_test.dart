import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/wardrobe_filter_state.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

class _Service extends GarmentService {
  _Service(this.rows);

  final List<Garment> rows;

  @override
  Future<List<Garment>> listMine(String uid) async => rows;

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();
}

Garment _pieza(String id, String categoria) => Garment(
  id: id,
  photoPath: 'uid/$id.jpg',
  categoria: categoria,
  createdAt: DateTime(2026),
);

void main() {
  group('RF-220 — contadores de faldas y shorts', () {
    test('cuentan por separado sobre visibleGarments', () async {
      final vm = WardrobeViewModel(
        garmentService: _Service(<Garment>[
          _pieza('1', 'faldas'),
          _pieza('2', 'faldas'),
          _pieza('3', 'shorts'),
          _pieza('4', 'pantalones'),
        ]),
        uid: 'u',
      );
      await vm.load();

      expect(vm.conteoFaldas, 2);
      expect(vm.conteoShorts, 1);

      vm.setFilters(const WardrobeFilterState(categorias: <String>{'shorts'}));
      expect(vm.conteoFaldas, 0);
      expect(vm.conteoShorts, 1);
    });

    test(
      'falda o shorts cubren el esencial inferior (sin generar outfits)',
      () {
        expect(
          calcularEsencialesFaltantes(<Garment>[
            _pieza('1', 'faldas'),
            _pieza('2', 'calzado'),
          ]),
          <String>['parte superior'],
        );
        expect(
          calcularEsencialesFaltantes(<Garment>[
            _pieza('1', 'shorts'),
            _pieza('2', 'calzado'),
          ]),
          <String>['parte superior'],
        );
      },
    );
  });
}
