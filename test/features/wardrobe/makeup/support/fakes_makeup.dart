import 'dart:typed_data';

import 'package:stylemate/features/wardrobe/makeup/data/makeup_product_service.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_product.dart';

/// Servicio en memoria para pruebas: sin red, sin JWT real y sin Storage.
class FakeMakeupService implements MakeupProductService {
  FakeMakeupService({
    List<MakeupProduct> products = const <MakeupProduct>[],
    this.error,
  }) : _products = List<MakeupProduct>.from(products);

  final List<MakeupProduct> _products;
  Object? error;
  final List<Map<String, Object?>> creados = <Map<String, Object?>>[];
  final List<String> actualizados = <String>[];
  final List<String> bajas = <String>[];
  int listados = 0;

  @override
  Future<List<MakeupProduct>> listMine({
    String? categoria,
    bool? activa,
  }) async {
    listados++;
    if (error != null) {
      throw error is MakeupServiceException
          ? error!
          : const MakeupServiceException('Fallo simulado');
    }
    return List<MakeupProduct>.unmodifiable(_products);
  }

  @override
  Future<MakeupProduct> create(Map<String, Object?> campos) async {
    creados.add(campos);
    final producto = MakeupProduct(
      id: 'prod-nuevo',
      nombre: campos['nombre'] as String,
      categoria: campos['categoria'] as String,
      colorHex: campos['color_hex'] as String?,
      disponibilidad: campos['disponibilidad'] as String? ?? 'disponible',
      fotoPath: campos['foto_path'] as String? ?? '',
    );
    _products.insert(0, producto);
    return producto;
  }

  @override
  Future<MakeupProduct> update(String id, Map<String, Object?> campos) async {
    actualizados.add(id);
    final indice = _products.indexWhere((producto) => producto.id == id);
    if (indice < 0) {
      throw const MakeupServiceException('No encontrado');
    }
    final anterior = _products[indice];
    final actualizado = anterior.copyWith(
      nombre: campos['nombre'] as String?,
      disponibilidad: campos['disponibilidad'] as String?,
      fotoPath: campos['foto_path'] as String?,
    );
    _products[indice] = actualizado;
    return actualizado;
  }

  @override
  Future<MakeupProduct> deactivate(String id) async {
    bajas.add(id);
    final indice = _products.indexWhere((producto) => producto.id == id);
    if (indice < 0) {
      throw const MakeupServiceException('No encontrado');
    }
    // La fila y la foto se conservan: solo cambia `activa`.
    final actualizado = _products[indice].copyWith(activa: false);
    _products[indice] = actualizado;
    return actualizado;
  }
}

/// Storage en memoria: registra subidas y firmas, nunca borra objetos.
class FakeMakeupPhotoStore implements MakeupPhotoStore {
  FakeMakeupPhotoStore({this.fallaFirma = false});

  final bool fallaFirma;
  final List<String> subidas = <String>[];
  final List<String> firmadas = <String>[];

  @override
  Future<String> uploadBytes({
    required String uid,
    required String extension,
    required Uint8List bytes,
  }) async {
    subidas.add('$uid/$extension');
    return '$uid/foto-subida.$extension';
  }

  @override
  Future<String> signedUrl(String path, {int expiresInSeconds = 3600}) async {
    if (fallaFirma) {
      throw const MakeupServiceException('No pudimos cargar la foto.');
    }
    firmadas.add(path);
    return 'https://firmado.local/${path.replaceAll('/', '_')}';
  }
}

MakeupProduct productoPrueba({String id = 'prod-1'}) => MakeupProduct(
  id: id,
  nombre: 'Labial cereza',
  categoria: 'labial',
  color: 'Rojo cereza',
  colorHex: '#B23A48',
  disponibilidad: MakeupProduct.disponible,
  fotoPath: 'u-1/foto.jpg',
  tonos: const <String>['Cereza'],
);
