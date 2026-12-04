import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Servicio sin red: el asistente nunca consulta un endpoint en esta fase.
class FakeOutfitGarmentService extends GarmentService {
  FakeOutfitGarmentService(this.rows);

  final List<Garment> rows;
  int listCalls = 0;

  @override
  Future<List<Garment>> listMine(String uid) async {
    listCalls++;
    return rows;
  }

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError('El asistente no sube fotos.');
}

Garment prendaDePrueba(
  String id, {
  bool activa = true,
  String disponibilidad = Disponibilidad.disponible,
  List<String> ocasiones = const <String>[],
  String? clima,
}) => Garment(
  id: id,
  photoPath: 'uid/$id.jpg',
  categoria: 'blusas-tops',
  createdAt: DateTime(2026),
  activa: activa,
  disponibilidad: disponibilidad,
  ocasiones: ocasiones,
  clima: clima,
);
