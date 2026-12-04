/// Rutas del flujo del armario (TASK-007, RF-201/202/203).
///
/// Se alcanzan desde el área privada; el `AuthGate` retira todas las rutas al
/// cerrar sesión, por lo que ninguna queda accesible con Atrás.
abstract final class WardrobeRoutes {
  static const String wardrobe = '/wardrobe';
  static const String camera = '/wardrobe/camera';
  static const String gallery = '/wardrobe/gallery';

  /// P14 — recibe un `PreparedPhoto` como argumento de navegación.
  static const String register = '/wardrobe/register';

  /// P15 — recibe un `Garment` de `listMine` como argumento de navegación.
  static const String garmentDetail = '/wardrobe/garment';

  /// P16 — edición (RF-210): recibe el `Garment` existente y reutiliza P14B
  /// en modo edición. Devuelve `true` cuando se guardaron los cambios.
  static const String edit = '/wardrobe/edit';

  /// TASK-091 — alta/edición de producto de maquillaje propio. Recibe un
  /// `MakeupProduct` para editar o `null` para dar de alta; devuelve `true`
  /// cuando se guardó. No añade destino a la navegación inferior.
  static const String makeupForm = '/wardrobe/makeup/form';
}
