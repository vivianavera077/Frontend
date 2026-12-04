import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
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

Garment _pieza(
  String id,
  String categoria, {
  bool activa = true,
  String estado = Disponibilidad.disponible,
}) => Garment(
  id: id,
  photoPath: 'uid/$id.jpg',
  categoria: categoria,
  createdAt: DateTime(2026),
  activa: activa,
  disponibilidad: estado,
);

void main() {
  group('RF-216 — esenciales faltantes (función pura)', () {
    test('con superior, inferior y calzado no falta nada', () {
      final faltantes = calcularEsencialesFaltantes(<Garment>[
        _pieza('1', 'blusas-tops'),
        _pieza('2', 'pantalones'),
        _pieza('3', 'calzado'),
      ]);
      expect(faltantes, isEmpty);
      expect(mensajeEsenciales(faltantes), 'Tu armario cubre lo esencial.');
    });

    test('enumera los grupos ausentes en orden estable', () {
      final faltantes = calcularEsencialesFaltantes(<Garment>[
        _pieza('1', 'blusas-tops'),
      ]);
      expect(faltantes, <String>['parte inferior o vestido', 'calzado']);
      expect(
        mensajeEsenciales(faltantes),
        'Te faltan: parte inferior o vestido, calzado.',
      );
    });

    test('un vestido cubre el grupo «parte inferior o vestido»', () {
      expect(
        calcularEsencialesFaltantes(<Garment>[
          _pieza('1', 'vestidos'),
          _pieza('2', 'calzado'),
        ]),
        <String>['parte superior'],
      );
    });

    test('excluye prendas dadas de baja y no disponibles', () {
      final faltantes = calcularEsencialesFaltantes(<Garment>[
        _pieza('1', 'blusas-tops', estado: Disponibilidad.lavanderia),
        _pieza('2', 'pantalones', activa: false),
        _pieza('3', 'calzado', estado: Disponibilidad.prestada),
      ]);
      expect(faltantes, <String>[
        'parte superior',
        'parte inferior o vestido',
        'calzado',
      ]);
    });

    test('una categoría fuera del catálogo no cubre un esencial', () {
      expect(
        calcularEsencialesFaltantes(<Garment>[_pieza('1', 'CAMISA')]),
        hasLength(3),
      );
    });
  });

  group('RF-216 — estado derivado del WardrobeViewModel', () {
    test('usa el inventario propio, no la vista filtrada', () async {
      final vm = WardrobeViewModel(
        garmentService: _Service(<Garment>[
          _pieza('1', 'blusas-tops'),
          _pieza('2', 'pantalones'),
        ]),
        uid: 'uid',
      );
      await vm.load();
      expect(vm.missingEssentials, <String>['calzado']);

      vm.setQuery('blusas');
      expect(vm.visibleGarments, hasLength(1));
      expect(vm.missingEssentials, <String>['calzado']);
    });

    test(
      'cuenta vacía enumera los tres esenciales (P11 muestra el estado vacío)',
      () async {
        final vm = WardrobeViewModel(
          garmentService: _Service(const <Garment>[]),
          uid: 'uid',
        );
        await vm.load();
        expect(vm.status, WardrobeStatus.empty);
        expect(vm.missingEssentials, hasLength(3));
        expect(vm.essentialsMessage, startsWith('Te faltan:'));
      },
    );
  });
}
