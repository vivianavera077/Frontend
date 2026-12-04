import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/wardrobe_filter_state.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

class _FakeGarmentService extends GarmentService {
  _FakeGarmentService({this.rows = const [], this.error});

  List<Garment> rows;
  Object? error;
  int calls = 0;

  @override
  Future<List<Garment>> listMine(String uid) async {
    calls++;
    if (error != null) {
      throw error!;
    }
    return rows;
  }

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) async => throw UnimplementedError();
}

Garment _garment(String id) => Garment(
  id: id,
  photoPath: 'uid/$id.jpg',
  categoria: 'Camisa',
  createdAt: DateTime(2026),
);

Garment _detailGarment(
  String id, {
  String categoria = 'blusas-tops',
  String? nombreEtiqueta,
  String? photoUrl,
  String? color,
  String? colorDominante,
  String? estilo,
  String? clima,
  List<String> ocasiones = const <String>[],
  bool esFavorita = false,
}) => Garment(
  id: id,
  photoPath: 'uid/$id.jpg',
  categoria: categoria,
  createdAt: DateTime(2026),
  nombreEtiqueta: nombreEtiqueta,
  photoUrl: photoUrl,
  color: color,
  colorDominante: colorDominante,
  estilo: estilo,
  clima: clima,
  ocasiones: ocasiones,
  esFavorita: esFavorita,
);

List<String> _ids(List<Garment> garments) =>
    garments.map((garment) => garment.id).toList();

void main() {
  test('cuenta vacía muestra estado empty', () async {
    final vm = WardrobeViewModel(
      garmentService: _FakeGarmentService(),
      uid: 'uid',
    );
    await vm.load();
    expect(vm.status, WardrobeStatus.empty);
    expect(vm.garments, isEmpty);
  });

  test('con filas muestra ready y expone prendas', () async {
    final vm = WardrobeViewModel(
      garmentService: _FakeGarmentService(rows: [_garment('a'), _garment('b')]),
      uid: 'uid',
    );
    await vm.load();
    expect(vm.status, WardrobeStatus.ready);
    expect(vm.garments, hasLength(2));
  });

  test('error expone mensaje y reintento recupera', () async {
    final service = _FakeGarmentService(error: Exception('network'));
    final vm = WardrobeViewModel(garmentService: service, uid: 'uid');
    await vm.load();
    expect(vm.status, WardrobeStatus.error);
    expect(vm.errorMessage, WardrobeMessages.loadError);

    service.error = null;
    service.rows = [_garment('a')];
    await vm.load();
    expect(vm.status, WardrobeStatus.ready);
    expect(service.calls, 2);
  });

  test('sin uid no consulta el servicio y avisa de sesión', () async {
    final service = _FakeGarmentService();
    final vm = WardrobeViewModel(garmentService: service, uid: '');
    await vm.load();
    expect(vm.status, WardrobeStatus.error);
    expect(vm.errorMessage, WardrobeMessages.noSession);
    expect(service.calls, 0);
  });

  group('TASK-011 RF-213/214 — vista derivada en memoria', () {
    Future<WardrobeViewModel> loaded(List<Garment> rows) async {
      final vm = WardrobeViewModel(
        garmentService: _FakeGarmentService(rows: rows),
        uid: 'uid',
      );
      await vm.load();
      return vm;
    }

    test('búsqueda case-insensitive por nombre o categoría', () async {
      final vm = await loaded(<Garment>[
        _detailGarment('a', nombreEtiqueta: 'Camisa Azul'),
        _detailGarment(
          'b',
          categoria: 'pantalones',
          nombreEtiqueta: 'Pantalón',
        ),
      ]);

      vm.setQuery('CAMISA');
      expect(_ids(vm.visibleGarments), <String>['a']);
      vm.setQuery('pantalones');
      expect(_ids(vm.visibleGarments), <String>['b']);
      vm.setQuery('  azul  ');
      expect(_ids(vm.visibleGarments), <String>['a']);
    });

    test(
      'búsqueda y filtros se combinan; sin resultados es derivado',
      () async {
        final vm = await loaded(<Garment>[
          _detailGarment(
            'a',
            nombreEtiqueta: 'Camisa',
            color: 'Rojo',
            colorDominante: 'rojo',
          ),
          _detailGarment('b', nombreEtiqueta: 'Camisa', color: 'Azul'),
        ]);

        expect(vm.hasNoResults, isFalse);
        vm.setQuery('camisa');
        vm.toggleFilter(WardrobeFilterState.dimensionColor, 'rojo');
        expect(_ids(vm.visibleGarments), <String>['a']);
        vm.setQuery('inexistente');
        expect(vm.visibleGarments, isEmpty);
        expect(vm.garments, hasLength(2));
        expect(vm.hasNoResults, isTrue);
      },
    );

    test('limpiar notifica sin recargar ni llamar a listMine', () async {
      final service = _FakeGarmentService(
        rows: <Garment>[_detailGarment('a', nombreEtiqueta: 'Camisa')],
      );
      final vm = WardrobeViewModel(garmentService: service, uid: 'uid');
      await vm.load();
      var notifications = 0;
      vm.addListener(() => notifications++);

      vm.setQuery('camisa');
      vm.toggleFilter(WardrobeFilterState.dimensionCategoria, 'blusas-tops');
      vm.setFilters(
        const WardrobeFilterState(categorias: <String>{'pantalones'}),
      );
      vm.clearFilters();
      vm.clearSearchAndFilters();

      expect(service.calls, 1);
      expect(notifications, 5);
      expect(vm.query, isEmpty);
      expect(vm.filters.isActive, isFalse);
      expect(_ids(vm.visibleGarments), <String>['a']);
    });

    test(
      'la vista filtrada conserva el Garment original y su photoUrl',
      () async {
        final original = _detailGarment(
          'a',
          nombreEtiqueta: 'Camisa Azul',
          photoUrl: 'https://firma.invalid/a.png?token=abc',
        );
        final vm = await loaded(<Garment>[
          original,
          _detailGarment('b', nombreEtiqueta: 'Pantalón'),
        ]);

        vm.setQuery('azul');
        expect(vm.visibleGarments, hasLength(1));
        expect(identical(vm.visibleGarments.first, original), isTrue);
        expect(
          vm.visibleGarments.first.photoUrl,
          'https://firma.invalid/a.png?token=abc',
        );
      },
    );
  });

  group('TASK-016 CORRECCIÓN — invalidación bajo demanda y URLs', () {
    test('marca sucio sin consultar y reloadIfInvalid solo recarga si hay mutación', () async {
      final service = _FakeGarmentService(rows: <Garment>[_detailGarment('a')]);
      final vm = WardrobeViewModel(garmentService: service, uid: 'uid');
      await vm.load();
      expect(service.calls, 1);
      expect(vm.cargaSolicitada, isTrue);
      expect(vm.invalido, isFalse);

      expect(await vm.reloadIfInvalid(), isFalse);
      expect(service.calls, 1);

      vm.markInvalido();
      expect(vm.invalido, isTrue);
      expect(await vm.reloadIfInvalid(), isTrue);
      expect(service.calls, 2);
      expect(vm.invalido, isFalse);
    });

    test('conserva la URL firmada si el ID y la foto no cambiaron', () async {
      final service = _FakeGarmentService();
      service.rows = <Garment>[
        _detailGarment('a', photoUrl: 'https://firma.invalid/a?t=1'),
      ];
      final vm = WardrobeViewModel(garmentService: service, uid: 'uid');
      await vm.load();
      final original = vm.garments.single;

      // `listMine` regenera la firma de la MISMA foto.
      service.rows = <Garment>[
        _detailGarment('a', photoUrl: 'https://firma.invalid/a?t=2'),
      ];
      await vm.load();
      expect(vm.garments.single.photoUrl, original.photoUrl);

      // Edición con la misma foto: conserva URL pero toma el dato nuevo.
      service.rows = <Garment>[
        _detailGarment(
          'a',
          nombreEtiqueta: 'Camisa nueva',
          photoUrl: 'https://firma.invalid/a?t=3',
        ),
      ];
      await vm.load();
      expect(vm.garments.single.photoUrl, original.photoUrl);
      expect(vm.garments.single.nombreEtiqueta, 'Camisa nueva');

      // Foto nueva: sí se usa la URL del servicio.
      service.rows = <Garment>[
        _detailGarment(
          'a',
          photoUrl: 'https://firma.invalid/nueva?t=1',
        ).copyWith(photoPath: 'uid/a-nueva.jpg'),
      ];
      await vm.load();
      expect(vm.garments.single.photoUrl, 'https://firma.invalid/nueva?t=1');
    });
  });
}
