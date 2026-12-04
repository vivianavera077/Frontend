import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

/// Un único `WardrobeViewModel` por sesión, compartido por el armario (P11) y
/// el asistente de outfits (P18/P19, TASK-016 corrección).
///
/// Compartir la instancia hace que altas, bajas, ediciones y cambios de
/// disponibilidad repercutan en `contexto.prendasElegibles` sin recargar el
/// navegador. Si cambia el UID se descarta la instancia anterior: nunca se
/// reutiliza el inventario ni los filtros de otra cuenta.
class SharedWardrobe {
  WardrobeViewModel? _actual;

  /// Instancia vigente, o `null` si aún no se ha pedido para ninguna sesión.
  WardrobeViewModel? get actual => _actual;

  /// Devuelve siempre la misma instancia mientras el UID de sesión no cambie.
  WardrobeViewModel forSession({
    required String uid,
    required GarmentService garmentService,
  }) {
    final actual = _actual;
    if (actual != null && actual.uid == uid) {
      return actual;
    }
    actual?.dispose();
    final siguiente = WardrobeViewModel(
      garmentService: garmentService,
      uid: uid,
    );
    _actual = siguiente;
    return siguiente;
  }

  void dispose() {
    _actual?.dispose();
    _actual = null;
  }
}
