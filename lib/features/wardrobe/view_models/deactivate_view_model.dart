import 'package:flutter/foundation.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Estados del diálogo P17 (RF-211).
enum DeactivateState { confirmacion, bajando, exito, error }

/// ViewModel de la baja lógica confirmada desde P11 o P15.
///
/// No borra la fila ni las fotos: solo escribe `activa=false` y `updated_at`
/// con el UID de sesión. Mantiene el diálogo en `bajando` durante la petición
/// para impedir confirmaciones duplicadas y permite reintentar tras un fallo.
class DeactivateViewModel extends ChangeNotifier {
  DeactivateViewModel({
    required this.garmentService,
    required this.uid,
    required this.garment,
    this.onMutated,
  });

  final GarmentService garmentService;
  final String uid;
  final Garment garment;

  /// TASK-016: se invoca solo tras una baja confirmada para marcar el
  /// inventario compartido como desactualizado. Opcional para pruebas.
  final VoidCallback? onMutated;

  DeactivateState _state = DeactivateState.confirmacion;
  String? _errorMessage;
  bool _disposed = false;

  DeactivateState get state => _state;
  bool get isBajando => _state == DeactivateState.bajando;
  bool get isExito => _state == DeactivateState.exito;
  bool get hasError => _state == DeactivateState.error;
  String? get errorMessage => _errorMessage;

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

  Future<bool> confirm() async {
    if (isBajando || _disposed) {
      return false;
    }
    if (uid.isEmpty) {
      _fail(WardrobeMessages.noSession);
      return false;
    }
    _state = DeactivateState.bajando;
    _errorMessage = null;
    _emit();
    try {
      await garmentService.deactivateGarment(uid: uid, id: garment.id);
      if (_disposed) {
        return false;
      }
      _state = DeactivateState.exito;
      onMutated?.call();
      _emit();
      return true;
    } on GarmentServiceException catch (error) {
      _fail(error.message);
      return false;
    } catch (_) {
      _fail(WardrobeMessages.deactivateError);
      return false;
    }
  }

  Future<bool> retry() => confirm();

  void cancel() {
    _state = DeactivateState.confirmacion;
    _errorMessage = null;
    _emit();
  }

  void _fail(String message) {
    if (_disposed) {
      return;
    }
    _errorMessage = message;
    _state = DeactivateState.error;
    _emit();
  }
}
