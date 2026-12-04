import 'package:flutter/foundation.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Estados del selector de disponibilidad (RF-217, P11/P15).
enum DisponibilidadState { listo, cargando, error }

/// ViewModel de una sola prenda para el estado de disponibilidad.
///
/// Escribe el valor elegido con el UID de sesión. Mientras la petición está en
/// curso el selector se desactiva, de modo que no puede haber doble envío. Ante
/// un fallo conserva el estado anterior y expone un mensaje comprensible.
class DisponibilidadViewModel extends ChangeNotifier {
  DisponibilidadViewModel({
    required this.garmentService,
    required this.uid,
    required Garment initialGarment,
    this.onUpdated,
  }) : _garment = initialGarment;

  final GarmentService garmentService;
  final String uid;
  final void Function(Garment garment)? onUpdated;

  Garment _garment;
  DisponibilidadState _state = DisponibilidadState.listo;
  String? _errorMessage;
  bool _disposed = false;

  Garment get garment => _garment;
  String get valor => _garment.disponibilidad;
  String get etiqueta => Disponibilidad.etiqueta(valor);
  bool get isLoading => _state == DisponibilidadState.cargando;
  bool get hasError => _state == DisponibilidadState.error;
  String? get errorMessage => _errorMessage;

  void _emit() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Resincroniza la instantánea tras recargar `listMine`, sin sobrescribir una
  /// petición en curso (mismo criterio que el corazón, TASK-010).
  void updateGarment(Garment next) {
    if (isLoading) {
      return;
    }
    _garment = next;
    _emit();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<bool> cambiar(String valor) async {
    if (isLoading || _disposed) {
      return false;
    }
    final canonico = Disponibilidad.normalizar(valor);
    if (canonico == null) {
      _fail(WardrobeMessages.disponibilidadInvalida);
      return false;
    }
    if (uid.isEmpty) {
      _fail(WardrobeMessages.noSession);
      return false;
    }
    if (canonico == _garment.disponibilidad) {
      return true;
    }

    // La UPDATE no devuelve la URL firmada: se conserva para que la tarjeta no
    // pierda la foto al cambiar el estado (patrón TASK-010 de favorita).
    final photoUrlPrevio = _garment.photoUrl;
    _state = DisponibilidadState.cargando;
    _errorMessage = null;
    _emit();
    try {
      final actualizado = await garmentService.setDisponibilidad(
        uid: uid,
        id: _garment.id,
        valor: canonico,
      );
      if (_disposed) {
        return false;
      }
      _garment = actualizado.copyWith(
        photoUrl: actualizado.photoUrl ?? photoUrlPrevio,
        disponibilidad: canonico,
      );
      _state = DisponibilidadState.listo;
      _emit();
      onUpdated?.call(_garment);
      return true;
    } on GarmentServiceException catch (error) {
      _fail(error.message);
      return false;
    } catch (_) {
      _fail(WardrobeMessages.disponibilidadError);
      return false;
    }
  }

  void _fail(String message) {
    if (_disposed) {
      return;
    }
    _errorMessage = message;
    _state = DisponibilidadState.error;
    _emit();
  }
}
