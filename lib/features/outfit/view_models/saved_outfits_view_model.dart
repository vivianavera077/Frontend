import 'package:flutter/foundation.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';

/// Estados de P20 «Mis outfits guardados», con carga, vacío, error y reintento.
enum EstadoGuardados { cargando, listo, vacio, error }

/// TASK-025/Fase C (P20): borrado acotado a un ID confirmado. El error
/// conserva la tarjeta y permite reabrir la confirmación del mismo outfit.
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

  // Uso real M6, separado de guardado y planificación.
  Map<String, List<EventoUso>>? _usosPorOutfit;
  final Set<String> _usoEnCurso = <String>{};
  final Set<String> _usoConError = <String>{};
  final Map<String, _SolicitudUso> _ultimaSolicitud = <String, _SolicitudUso>{};
  final Map<String, String> _mensajeUso = <String, String>{};

  /// P20: borrado acotado a un ID confirmado. El error conserva la tarjeta.
  String? _eliminandoId;
  String? _idConErrorEliminar;
  String? _mensajeErrorEliminar;
  String? _avisoEliminar;

  EstadoGuardados get estado => _estado;
  List<SavedOutfit> get outfits => List<SavedOutfit>.unmodifiable(_outfits);
  String? get mensajeError => _mensajeError;

  /// P20: aviso breve tras una eliminación confirmada con éxito.
  String? get avisoEliminar => _avisoEliminar;
  String? get idConErrorEliminar => _idConErrorEliminar;
  String? get mensajeErrorEliminar => _mensajeErrorEliminar;
  bool eliminando(String id) => _eliminandoId == id;

  /// `null` si no se pudo verificar historial; nunca se asume `Sin usar`.
  bool? usado(String outfitId) {
    final usos = _usosPorOutfit;
    if (usos == null) return null;
    return (usos[outfitId] ?? const <EventoUso>[]).isNotEmpty;
  }

  bool usoEnCurso(String outfitId) => _usoEnCurso.contains(outfitId);
  String? mensajeUso(String outfitId) => _mensajeUso[outfitId];
  bool puedeReintentarUso(String outfitId) =>
      _ultimaSolicitud.containsKey(outfitId) &&
      _usoConError.contains(outfitId) &&
      !_usoEnCurso.contains(outfitId);

  /// Un conjunto incompleto se informa antes de llamar y el backend lo revalida.
  bool conjuntoCompleto(String outfitId) {
    final outfit = _outfits.where((item) => item.id == outfitId);
    if (outfit.isEmpty) return false;
    final roles = <String>{};
    final ids = <String>{};
    for (final item in outfit.first.items) {
      if (item.garmentId.trim().isEmpty || !ids.add(item.garmentId)) {
        return false;
      }
      roles.add(item.rol.trim().toLowerCase());
    }
    final calzado = roles.contains('calzado');
    final base =
        roles.contains('vestido') ||
        (roles.contains('superior') && roles.contains('inferior'));
    return calzado && base;
  }

  bool puedeMarcarComoUsado(String outfitId) =>
      service is SavedOutfitUsageService &&
      conjuntoCompleto(outfitId) &&
      !_usoEnCurso.contains(outfitId);

  SavedOutfitUsageService? get _usageService =>
      service is SavedOutfitUsageService
      ? service as SavedOutfitUsageService
      : null;

  /// Foto firmada ya obtenida por el inventario compartido; no se vuelve a
  /// pedir una URL por cada tarjeta ni por cada prenda repetida.
  String? fotoDe(String garmentId) => _inventario[garmentId]?.photoUrl;

  String etiquetaDe(String garmentId) {
    final prenda = _inventario[garmentId];
    if (prenda == null) return 'Prenda';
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
      try {
        _usosPorOutfit = await _usageService?.cargarEventosUso();
      } catch (_) {
        _usosPorOutfit = null;
      }
    } on SavedOutfitServiceException catch (error) {
      _outfits = const <SavedOutfit>[];
      _mensajeError = error.message;
      _estado = EstadoGuardados.error;
      _usosPorOutfit = null;
    } catch (_) {
      _outfits = const <SavedOutfit>[];
      _mensajeError = SavedOutfitMessages.loadError;
      _estado = EstadoGuardados.error;
      _usosPorOutfit = null;
    }
    _emit();
  }

  /// POST /history/usage con solicitudId estable. No hay doble envío ni
  /// optimismo; sólo una respuesta real produce éxito y refresca M6+M7.
  Future<void> marcarComoUsado({
    required String outfitId,
    required String fechaUso,
    required String solicitudId,
  }) async {
    if (_disposed || _usoEnCurso.contains(outfitId)) return;
    final request = _SolicitudUso(fechaUso: fechaUso, solicitudId: solicitudId);
    _ultimaSolicitud[outfitId] = request;
    await _registrarUso(outfitId, request);
  }

  Future<void> reintentarUso(String outfitId) async {
    final request = _ultimaSolicitud[outfitId];
    if (request == null ||
        !_usoConError.contains(outfitId) ||
        _usoEnCurso.contains(outfitId)) {
      return;
    }
    await _registrarUso(outfitId, request);
  }

  Future<void> _registrarUso(String outfitId, _SolicitudUso request) async {
    _mensajeUso.remove(outfitId);
    _usoConError.remove(outfitId);
    if (!conjuntoCompleto(outfitId)) {
      _mensajeUso[outfitId] = HistoryMessages.conjuntoIncompleto;
      _emit();
      return;
    }
    final fecha = FechaCivil.desdeTexto(request.fechaUso);
    final hoy = hoyEcuador();
    if (fecha == null || request.solicitudId.trim().isEmpty) {
      _mensajeUso[outfitId] = HistoryMessages.fechaInvalida;
      _emit();
      return;
    }
    if (fecha.isAfter(hoy)) {
      _mensajeUso[outfitId] = 'No se permiten fechas futuras.';
      _emit();
      return;
    }
    _usoEnCurso.add(outfitId);
    _emit();
    try {
      final outfit = _outfits.firstWhere((item) => item.id == outfitId);
      await _usageService!.marcarComoUsado(
        outfitId: outfitId,
        fechaUso: request.fechaUso,
        solicitudId: request.solicitudId,
        hoy: FechaCivil.aTexto(hoy),
        garmentIds: outfit.items.map((item) => item.garmentId).toList(),
      );
      _mensajeUso[outfitId] = 'Usado. Las estadísticas se actualizaron.';
      _usoConError.remove(outfitId);
      // Una invalidación M7 por evento real confirmado, no optimista.
      notificarActualizacionUso();
      await cargar();
    } on SavedOutfitServiceException catch (error) {
      _mensajeUso[outfitId] = error.message;
      _usoConError.add(outfitId);
    } on HistoryServiceException catch (error) {
      _mensajeUso[outfitId] = error.message;
      _usoConError.add(outfitId);
    } catch (_) {
      _mensajeUso[outfitId] = HistoryMessages.saveUsageError;
      _usoConError.add(outfitId);
    } finally {
      _usoEnCurso.remove(outfitId);
      _emit();
    }
  }

  Future<void> corregirUso({
    required String eventoId,
    required String fechaUso,
    required String hoy,
  }) async {
    await _usageService!.corregirFechaUso(
      eventoId: eventoId,
      fechaUso: fechaUso,
      hoy: hoy,
    );
    notificarActualizacionUso();
    await cargar();
  }

  Future<void> deshacerUso(String eventoId) async {
    await _usageService!.deshacerUso(eventoId);
    notificarActualizacionUso();
    await cargar();
  }

  /// TASK-025/Fase C (P20): elimina SOLO el outfit confirmado, usando el
  /// servicio existente con el UID de la sesión (RLS y filtro por UID).
  /// No toca prendas, fotos, preferencias, valoraciones ni otros outfits.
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
      if (_disposed) return;
      _outfits = _outfits.where((outfit) => outfit.id != id).toList();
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
    if (_disposed) return;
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
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _SolicitudUso {
  const _SolicitudUso({required this.fechaUso, required this.solicitudId});

  final String fechaUso;
  final String solicitudId;
}
