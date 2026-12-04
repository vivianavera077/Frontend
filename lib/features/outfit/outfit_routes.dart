/// Rutas del asistente de outfits (TASK-014, RF-301/302/303).
///
/// Se alcanza desde el área privada; el `AuthGate` retira la ruta al cerrar
/// sesión, igual que ocurre con el armario y el perfil.
abstract final class OutfitRoutes {
  /// P18 — asistente «Generar outfit»; prepara una selección, no genera outfits.
  static const String generar = '/outfits/generar';

  /// P19 — resultados del motor. Se apila sobre P18; no añade destino a la
  /// navegación inferior, donde Perfil sigue siempre al final.
  static const String resultados = '/outfits/resultados';
}
