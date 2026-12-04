import 'package:flutter/foundation.dart';
import 'package:stylemate/features/wardrobe/makeup/data/makeup_product_service.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_form_data.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_product.dart';

/// Estados de la sección «Mi maquillaje» (AMM-01/03).
enum MakeupInventoryStatus { loading, ready, empty, error }

/// MVVM del inventario propio. Expone instantáneas inmutables y nunca guarda
/// tokens, fotos locales ni `user_id` de terceros. La baja es lógica (la foto
/// permanece en el bucket privado) y se confirma en la vista antes de pedirla.
class MakeupInventoryViewModel extends ChangeNotifier {
  MakeupInventoryViewModel({
    required this.service,
    required this.photoStore,
    required this.uid,
  });

  final MakeupProductService service;
  final MakeupPhotoStore photoStore;
  final String uid;

  MakeupInventoryStatus _status = MakeupInventoryStatus.loading;
  String? _mensajeError;
  List<MakeupProduct> _productos = const <MakeupProduct>[];
  String? _categoria;
  bool _soloActivos = true;
  bool _guardando = false;
  bool _disposed = false;

  MakeupInventoryStatus get status => _status;
  String? get mensajeError => _mensajeError;
  bool get guardando => _guardando;
  String? get categoria => _categoria;
  bool get soloActivos => _soloActivos;

  /// La ViewModel solo filtra; nunca pide al servidor una lista de otra cuenta.
  List<MakeupProduct> get productos {
    final visibles = _productos
        .where((producto) {
          final porCategoria =
              _categoria == null ||
              _categoria!.isEmpty ||
              producto.categoria == _categoria;
          final porActiva = !_soloActivos || producto.activa;
          return porCategoria && porActiva;
        })
        .toList(growable: false);
    return List<MakeupProduct>.unmodifiable(visibles);
  }

  int get total => _productos.length;

  void _emit() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Carga el listado propio y resuelve las fotos como URLs firmadas. Una
  /// foto ausente no impide ver el resto de los productos.
  Future<void> load() async {
    if (_guardando) {
      return;
    }
    _status = MakeupInventoryStatus.loading;
    _mensajeError = null;
    _emit();
    try {
      final productos = await service.listMine();
      final resueltos = <MakeupProduct>[];
      for (final producto in productos) {
        if (producto.fotoPath.isEmpty) {
          resueltos.add(producto);
          continue;
        }
        String? url;
        try {
          url = await photoStore.signedUrl(producto.fotoPath);
        } catch (_) {
          // Sin miniatura se muestra el color: el producto sigue existiendo.
        }
        resueltos.add(producto.copyWith(fotoUrl: url));
      }
      _productos = List<MakeupProduct>.unmodifiable(resueltos);
      _status = _productos.isEmpty
          ? MakeupInventoryStatus.empty
          : MakeupInventoryStatus.ready;
    } on MakeupServiceException catch (error) {
      _mensajeError = error.message;
      _status = MakeupInventoryStatus.error;
    } catch (_) {
      _mensajeError = 'No pudimos cargar tu maquillaje. Inténtalo de nuevo.';
      _status = MakeupInventoryStatus.error;
    }
    _emit();
  }

  /// «Reintentar» vuelve a consultar sin borrar filtros ni entradas previas.
  Future<void> reintentar() => load();

  void setCategoria(String? categoria) {
    final nuevo = categoria == null || categoria.isEmpty
        ? null
        : categoria.trim();
    if (nuevo == _categoria) {
      return;
    }
    _categoria = nuevo;
    _emit();
  }

  void setSoloActivos(bool valor) {
    if (valor == _soloActivos) {
      return;
    }
    _soloActivos = valor;
    _emit();
  }

  /// Renueva las URLs firmadas al volver a la pestaña; no vuelve a consultar
  /// la API ni reordena el inventario.
  Future<void> refrescarFotos() async {
    if (_productos.isEmpty) {
      return;
    }
    final actualizados = <MakeupProduct>[];
    for (final producto in _productos) {
      if (producto.fotoPath.isEmpty) {
        actualizados.add(producto);
        continue;
      }
      try {
        actualizados.add(
          producto.copyWith(
            fotoUrl: await photoStore.signedUrl(producto.fotoPath),
          ),
        );
      } catch (_) {
        actualizados.add(producto);
      }
    }
    _productos = List<MakeupProduct>.unmodifiable(actualizados);
    _emit();
  }

  /// Alta o edición. Valida antes de subir la foto; bloquea un doble envío;
  /// conserva los datos del formulario si falla porque la vista sigue viva.
  Future<MakeupProduct?> guardar({
    required MakeupFormData datos,
    required bool esNuevo,
    MakeupProduct? existente,
    Uint8List? bytes,
    String? extension,
  }) async {
    final error = datos.validar();
    if (error != null) {
      _mensajeError = error;
      _emit();
      return null;
    }
    if (_guardando || uid.trim().isEmpty) {
      return null;
    }
    if (esNuevo && (bytes == null || bytes.isEmpty)) {
      _mensajeError = 'Añade una foto del producto antes de guardar.';
      _emit();
      return null;
    }
    _guardando = true;
    _mensajeError = null;
    _emit();
    try {
      var fotoPath = existente?.fotoPath ?? '';
      if (bytes != null && bytes.isNotEmpty) {
        fotoPath = await photoStore.uploadBytes(
          uid: uid,
          extension: extension ?? 'jpg',
          bytes: bytes,
        );
      }
      final campos = <String, Object?>{
        ...datos.aCampos(),
        'foto_path': fotoPath,
      };
      final guardado = esNuevo
          ? await service.create(campos)
          : await service.update(existente!.id, <String, Object?>{
              ...campos,
              'activa': existente.activa,
              if (fotoPath.isNotEmpty) 'foto_path': fotoPath,
            });
      String? url;
      if (guardado.fotoPath.isNotEmpty) {
        try {
          url = await photoStore.signedUrl(guardado.fotoPath);
        } catch (_) {
          // Se conserva el producto aunque la miniatura no se pueda firmar.
        }
      }
      final resultado = guardado.copyWith(fotoUrl: url);
      final indice = _productos.indexWhere((item) => item.id == resultado.id);
      final actualizados = List<MakeupProduct>.from(_productos);
      if (indice >= 0) {
        actualizados[indice] = resultado;
      } else {
        actualizados.insert(0, resultado);
      }
      _productos = List<MakeupProduct>.unmodifiable(actualizados);
      _status = MakeupInventoryStatus.ready;
      _guardando = false;
      _emit();
      return resultado;
    } on MakeupServiceException catch (error) {
      _mensajeError = error.message;
    } catch (_) {
      _mensajeError = 'No pudimos guardar el producto. Inténtalo de nuevo.';
    }
    _guardando = false;
    _emit();
    return null;
  }

  /// Cambia disponibilidad sin tocar la baja lógica ni la foto.
  Future<MakeupProduct?> cambiarDisponibilidad(
    MakeupProduct producto, {
    required bool disponible,
  }) async {
    if (_guardando) {
      return null;
    }
    _guardando = true;
    _emit();
    try {
      final actualizado = await service.update(producto.id, <String, Object?>{
        'disponibilidad': disponible
            ? MakeupProduct.disponible
            : MakeupProduct.noDisponible,
      });
      final resultado = actualizado.copyWith(fotoUrl: producto.fotoUrl);
      _reemplazar(resultado);
      _guardando = false;
      _emit();
      return resultado;
    } on MakeupServiceException catch (error) {
      _mensajeError = error.message;
    } catch (_) {
      _mensajeError =
          'No pudimos cambiar la disponibilidad. Inténtalo de nuevo.';
    }
    _guardando = false;
    _emit();
    return null;
  }

  /// Baja lógica confirmada: la fila sigue en la base y la foto no se borra.
  Future<bool> darDeBaja(MakeupProduct producto) async {
    if (_guardando) {
      return false;
    }
    _guardando = true;
    _emit();
    try {
      final actualizado = await service.deactivate(producto.id);
      final resultado = actualizado.copyWith(fotoUrl: producto.fotoUrl);
      _reemplazar(resultado);
      _guardando = false;
      _emit();
      return true;
    } on MakeupServiceException catch (error) {
      _mensajeError = error.message;
    } catch (_) {
      _mensajeError = 'No pudimos dar de baja el producto. Inténtalo de nuevo.';
    }
    _guardando = false;
    _emit();
    return false;
  }

  void _reemplazar(MakeupProduct producto) {
    final actualizados = List<MakeupProduct>.from(_productos);
    final indice = actualizados.indexWhere((item) => item.id == producto.id);
    if (indice >= 0) {
      actualizados[indice] = producto;
      _productos = List<MakeupProduct>.unmodifiable(actualizados);
    }
  }
}
