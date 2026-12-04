import 'package:flutter/foundation.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';

/// Estados de P20 «Mis outfits guardados», con carga, vacío, error y reintento.
enum EstadoGuardados { cargando, listo, vacio, error }

/// TASK-025/Fase C: textos exactos de la eliminación confirmada (P20).
const String mensajeEliminarExito = 'Outfit eliminado de tu lista.';
const String mensajeEliminarSinConexion =
    'No pudimos eliminar el outfit porque no hay conexión. Tu lista sigue '
    'igual.';
const String mensajeEliminarError =
    'No pudimos eliminar el outfit. Tu lista sigue igual.';

/// Lista de guardados de la sesión. Las fotos se resuelven por `garment_id`
/// contra el inventario vigente: nunca se copian ni se duplican.
class SavedOutfitsViewModel extends ChangeNotifier {
  SavedOutfitsViewModel({
    required this.service,
    required this.uid,
    Map<String, Garment> inventario = const <String, Garment>{},
  }) : _inventario = Map<String, Garment>.unmodifiable(inventario);

  final SavedOutfitService service;
  final String uid;

  Map<String, Garment> _inventario;
  EstadoGuardados _estado = EstadoGuardados.cargando;
  List<SavedOutfit> _outfits = const <SavedOutfit>[];
  String? _mensajeError;
  bool _disposed = false;

  // TASK-025/Fase C (P20): borrado acotado a un ID confirmado. El error
  // conserva la tarjeta y permite reabrir la confirmación del mismo outfit.
  String? _eliminandoId;
  String? _idConErrorEliminar;
  String? _mensajeErrorEliminar;
  String? _avisoEliminar;

  EstadoGuardados get estado => _estado;
  List<SavedOutfit> get outfits => List<SavedOutfit>.unmodifiable(_outfits);
  String? get mensajeError => _mensajeError;

  /// P20: aviso breve tras una eliminación confirmada con éxito.
  String? get avisoEliminar => _avisoEliminar;

  /// P20: ID del outfit cuyo borrado falló; la tarjeta sigue en la lista.
  String? get idConErrorEliminar => _idConErrorEliminar;

  String? get mensajeErrorEliminar => _mensajeErrorEliminar;

  bool eliminando(String id) => _eliminandoId == id;

  /// Foto firmada ya obtenida por el inventario compartido; no se vuelve a
  /// pedir una URL por cada tarjeta ni por cada prenda repetida.
  String? fotoDe(String garmentId) => _inventario[garmentId]?.photoUrl;

  String etiquetaDe(String garmentId) {
    final prenda = _inventario[garmentId];
    if (prenda == null) {
      return 'Prenda';
    }
    final nombre = prenda.nombreEtiqueta?.trim() ?? '';
    return nombre.isNotEmpty
        ? nombre
        : GarmentFormState.etiqueta(prenda.categoria.trim().toLowerCase());
  }

  /// Una prenda dada de baja ya no está en el inventario vigente. El historial
  /// se conserva y se avisa; no se falsea su estado ni se ofrece de nuevo.
  bool sigueDisponible(String garmentId) => _inventario.containsKey(garmentId);

  bool get hayPrendasBajas => _outfits.any(
    (outfit) => outfit.items.any((item) => !sigueDisponible(item.garmentId)),
  );

  /// El inventario compartido puede recargarse después de montar P20.
  void actualizarInventario(Map<String, Garment> inventario) {
    _inventario = Map<String, Garment>.unmodifiable(inventario);
    _emit();
  }

  Future<void> cargar() async {
    _estado = EstadoGuardados.cargando;
    _mensajeError = null;
    _avisoEliminar = null;
    _idConErrorEliminar = null;
    _mensajeErrorEliminar = null;
    _emit();
    try {
      final filas = await service.listMine(uid);
      _outfits = filas;
      _estado = filas.isEmpty ? EstadoGuardados.vacio : EstadoGuardados.listo;
    } on SavedOutfitServiceException catch (error) {
      _outfits = const <SavedOutfit>[];
      _mensajeError = error.message;
      _estado = EstadoGuardados.error;
    } catch (_) {
      _outfits = const <SavedOutfit>[];
      _mensajeError = SavedOutfitMessages.loadError;
      _estado = EstadoGuardados.error;
    }
    _emit();
  }

  /// TASK-025/Fase C (P20): elimina SOLO el outfit confirmado, usando el
  /// servicio existente con el UID de la sesión (RLS y filtro por usuario).
  /// No toca prendas, fotos, preferencias, valoraciones ni otros outfits.
  /// Ante error conserva la tarjeta para permitir el reintento.
  Future<void> eliminarOutfit(String id) async {
    if (_disposed ||
        id.isEmpty ||
        uid.isEmpty ||
        _eliminandoId != null ||
        !_outfits.any((outfit) => outfit.id == id)) {
      return;
    }
    _eliminandoId = id;
    _avisoEliminar = null;
    _idConErrorEliminar = null;
    _mensajeErrorEliminar = null;
    _emit();
    try {
      await service.remove(id, uid);
      if (_disposed) {
        return;
      }
      _outfits = _outfits
          .where((outfit) => outfit.id != id)
          .toList(growable: false);
      _estado = _outfits.isEmpty
          ? EstadoGuardados.vacio
          : EstadoGuardados.listo;
      _avisoEliminar = mensajeEliminarExito;
    } on SavedOutfitServiceException catch (error) {
      _idConErrorEliminar = id;
      _mensajeErrorEliminar = _esErrorConexion(error.message)
          ? mensajeEliminarSinConexion
          : mensajeEliminarError;
    } catch (_) {
      _idConErrorEliminar = id;
      _mensajeErrorEliminar = mensajeEliminarError;
    }
    if (_disposed) {
      return;
    }
    _eliminandoId = null;
    _emit();
  }

  static bool _esErrorConexion(String mensaje) {
    final texto = mensaje.toLowerCase();
    return texto.contains('conexión') ||
        texto.contains('conexion') ||
        texto.contains('socket') ||
        texto.contains('network') ||
        texto.contains('timeout');
  }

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
}
