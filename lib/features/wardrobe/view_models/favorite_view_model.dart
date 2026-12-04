import 'package:flutter/foundation.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Estados del corazón interactivo (RF-212, P11/P15).
enum FavoriteState { listo, cargando, error }

/// ViewModel de una sola prenda para la favorita.
///
/// Lee el estado previo del [Garment] recibido, calcula el valor contrario y
/// llama a `setFavorita` con el UID de sesión. Mientras la petición está en
/// curso el botón se desactiva, de modo que no puede haber doble toggle. Ante
/// un fallo conserva el estado anterior y expone un mensaje de error.
class FavoriteViewModel extends ChangeNotifier {
  FavoriteViewModel({
    required this.garmentService,
    required this.uid,
    required Garment initialGarment,
    this.onUpdated,
  }) : _garment = initialGarment;

  final GarmentService garmentService;
  final String uid;
  final void Function(Garment garment)? onUpdated;

  Garment _garment;
  FavoriteState _state = FavoriteState.listo;
  String? _errorMessage;
  bool _disposed = false;

  Garment get garment => _garment;
  bool get esFavorita => _garment.esFavorita;
  bool get isLoading => _state == FavoriteState.cargando;
  bool get hasError => _state == FavoriteState.error;
  String? get errorMessage => _errorMessage;

  void _emit() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Tras recargar `listMine`, la tarjeta puede corresponder a otra prenda:
  /// resincroniza la instantánea sin sobrescribir una petición en curso.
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

  /// Alterna la favorita de forma idempotente: ignora nuevas pulsaciones
  /// mientras la anterior todavía está en vuelo.
  Future<bool> toggle() async {
    if (isLoading || _disposed) {
      return false;
    }
    if (uid.isEmpty) {
      _fail(WardrobeMessages.noSession);
      return false;
    }

    final valor = !_garment.esFavorita;
    // La UPDATE de Supabase no devuelve la URL firmada: conservamos la actual
    // para que la tarjeta no pierda la foto al cambiar el corazón (RF-212).
    final photoUrlPrevio = _garment.photoUrl;
    _state = FavoriteState.cargando;
    _errorMessage = null;
    _emit();
    try {
      final actualizado = await garmentService.setFavorita(
        uid: uid,
        id: _garment.id,
        valor: valor,
      );
      if (_disposed) {
        return false;
      }
      _garment = actualizado.copyWith(
        photoUrl: actualizado.photoUrl ?? photoUrlPrevio,
      );
      _state = FavoriteState.listo;
      _emit();
      onUpdated?.call(_garment);
      return true;
    } on GarmentServiceException catch (error) {
      _fail(error.message);
      return false;
    } catch (_) {
      _fail(WardrobeMessages.favoriteError);
      return false;
    }
  }

  void _fail(String message) {
    if (_disposed) {
      return;
    }
    _errorMessage = message;
    _state = FavoriteState.error;
    _emit();
  }
}
