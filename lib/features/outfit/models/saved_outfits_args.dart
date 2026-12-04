/// Origen desde el que se abre P20 «Mis outfits guardados» (TASK-018).
///
/// Sólo determina la etiqueta de la flecha y la salida segura cuando no hay
/// pila que permita `pop()`. No altera el UID, el historial persistido ni las
/// reglas del agente de recomendaciones.
enum OrigenGuardados { perfil, propuestas }

/// Argumento de la ruta `/outfits/guardados`, pasado en `pushNamed`.
class SavedOutfitsArgs {
  const SavedOutfitsArgs(this.origen);

  final OrigenGuardados origen;

  /// Sin argumento se conserva el acceso histórico desde P19 «Tus propuestas».
  static SavedOutfitsArgs from(Object? arguments) {
    if (arguments is SavedOutfitsArgs) {
      return arguments;
    }
    return const SavedOutfitsArgs(OrigenGuardados.propuestas);
  }
}
