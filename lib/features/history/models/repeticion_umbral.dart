/// Umbral configurable del aviso de repetición (RF-609, TASK-055 §6).
///
/// Cuatro valores cerrados, sin texto libre. El cliente **no calcula** la
/// ventana: solo envía el valor elegido al backend. Mientras la columna
/// `profiles.repeticion_umbral_dias` no exista en la BD, el servicio degrada a
/// 7 días sin mostrar un error (TASK-054 contrato v4 §1, migración propuesta).
abstract final class UmbralRepeticion {
  static const int predeterminado = 7;
  static const List<int> valores = <int>[3, 7, 14, 30];

  static bool esValido(int dias) => valores.contains(dias);

  static int normalizar(Object? valor) =>
      valor is int && esValido(valor) ? valor : predeterminado;

  static String etiqueta(int dias) => '$dias días';
}
