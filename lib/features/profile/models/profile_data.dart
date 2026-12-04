import 'package:stylemate/data/services/profile_service.dart';
import 'package:stylemate/features/history/models/repeticion_umbral.dart';

/// Datos del perfil propio (RF-106, RF-107/108/109 en TASK-005).
///
/// La identidad se obtiene exclusivamente de la sesión del usuario
/// autenticado; este modelo nunca acepta un identificador externo ni consulta
/// otras cuentas. Desde TASK-005 el nombre se lee de `profiles.nombre`
/// (el metadata de Auth queda solo como legado) y se acompaña de las
/// preferencias guardadas por la usuaria.
class ProfileData {
  const ProfileData({
    required this.userId,
    required this.email,
    this.nombre,
    this.estilos = const <String>[],
    this.colores = const <String>[],
    this.tono,
    this.repeticionUmbralDias = UmbralRepeticion.predeterminado,
  });

  /// Identificador de la sesión; solo se conserva para trazabilidad local.
  final String userId;
  final String? email;

  /// Nombre normalizado guardado en `profiles.nombre`, o `null` si no hay.
  final String? nombre;

  final List<String> estilos;
  final List<String> colores;
  final String? tono;

  /// RF-609: 3/7/14/30 días; 7 cuando la columna aún no existe en la BD.
  final int repeticionUmbralDias;

  static const String fallbackName = 'Sin nombre';
  static const String emptyPreferencesMessage =
      'Todavía no has guardado preferencias';

  /// Nombre visible: nunca inventado. Si no hay valor, marcador acordado.
  String get name {
    final value = nombre?.trim() ?? '';
    return value.isEmpty ? fallbackName : value;
  }

  /// Hay preferencias guardadas cuando hay estilos, colores o tono.
  bool get hasPreferences =>
      estilos.isNotEmpty || colores.isNotEmpty || tono != null;

  static String? _cleanText(Object? raw) {
    if (raw is! String) {
      return null;
    }
    final text = raw.trim();
    return text.isEmpty ? null : text;
  }

  /// Construye el perfil a partir de la fila propia de `profiles`.
  factory ProfileData.fromRow({
    required String userId,
    required String? email,
    required ProfileRow row,
  }) {
    return ProfileData(
      userId: userId,
      email: email,
      nombre: _cleanText(row.nombre),
      estilos: row.estilos,
      colores: row.colores,
      tono: _cleanText(row.tono),
      repeticionUmbralDias: row.repeticionUmbralDias,
    );
  }

  /// Legacy: nombre tomado del metadata de la sesión anterior a TASK-005.
  ///
  /// `user_metadata['nombre']` es opcional y puede llegar vacío: en ese caso
  /// [name] muestra el marcador acordado, nunca un dato de otra cuenta.
  factory ProfileData.fromSession({
    required String userId,
    String? email,
    Map<String, dynamic>? metadata,
  }) {
    return ProfileData(
      userId: userId,
      email: email,
      nombre: _cleanText(metadata?['nombre']),
    );
  }
}
