import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/shared_wardrobe.dart';

class _FakeService extends GarmentService {
  int calls = 0;

  @override
  Future<List<Garment>> listMine(String uid) async {
    calls++;
    return <Garment>[];
  }

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();
}

void main() {
  test('misma instancia para el mismo UID de sesión', () {
    final holder = SharedWardrobe();
    final service = _FakeService();
    final primero = holder.forSession(uid: 'u-1', garmentService: service);
    final segundo = holder.forSession(uid: 'u-1', garmentService: service);

    expect(segundo, same(primero));
    expect(holder.actual, same(primero));
    holder.dispose();
  });

  test('cambio de UID descarta la instancia anterior: sin prendas ajenas', () {
    final holder = SharedWardrobe();
    final service = _FakeService();
    final anterior = holder.forSession(uid: 'u-1', garmentService: service);
    final siguiente = holder.forSession(uid: 'u-2', garmentService: service);

    expect(siguiente, isNot(same(anterior)));
    expect(siguiente.uid, 'u-2');
    expect(holder.actual, same(siguiente));
    holder.dispose();
  });

  test(
    'una mutación en la instancia compartida se ve desde otra referencia',
    () async {
      final holder = SharedWardrobe();
      final service = _FakeService();
      final compartido = holder.forSession(uid: 'u-1', garmentService: service);
      final otraReferencia = holder.forSession(
        uid: 'u-1',
        garmentService: service,
      );
      await compartido.load();

      compartido.markInvalido();
      expect(otraReferencia.invalido, isTrue);
      expect(await otraReferencia.reloadIfInvalid(), isTrue);
      expect(service.calls, 2);
      expect(compartido.invalido, isFalse);
      holder.dispose();
    },
  );
}
