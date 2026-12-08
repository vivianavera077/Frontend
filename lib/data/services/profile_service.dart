import 'package:stylemate/core/config/supabase_bootstrap.dart';
import 'package:stylemate/features/history/models/repeticion_umbral.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Fila mínima y propia de `public.profiles` (RF-107/108/109, TASK-005).
///
/// Solo contiene nombre y preferencias. Nunca expone `estado`: esa columna
/// pertenece al trigger de confirmación y no tiene grant de UPDATE al cliente.
class ProfileRow {
  const ProfileRow({
    this.nombre,
    this.estilos = const <String>[],
    this.colores = const <String>[],
    this.tono,
    this.repeticionUmbralDias = UmbralRepeticion.predeterminado,
  });

  static const String tableName = 'profiles';

  /// TASK-067: la columna viaja en la MISMA lectura que el resto del perfil
  /// para que la vista nunca tenga dos orígenes desincronizados.
  static const String umbralColumn = 'repeticion_umbral_dias';
  static const List<String> columns = <String>[
    'nombre',
    'estilos_favoritos',
    'colores_favoritos',
    'tono_piel',
    umbralColumn,
  ];

  /// Valor legible guardado en `profiles.nombre`, o `null` si está vacío.
  final String? nombre;
  final List<String> estilos;
  final List<String> colores;
  final String? tono;

  /// RF-609: 3/7/14/30 leídos de la misma fila; 7 si la columna falta o es inválida.
  final int repeticionUmbralDias;

  /// Decodifica un `text[]` de Postgres.
  ///
  /// PostgREST entrega normalmente un `List<dynamic>` JSON; se acepta también
  /// el literal `{a,b}` y valores nulos para no inventar preferencias.
  static List<String> decodeTextArray(Object? value) {
    if (value == null) {
      return const <String>[];
    }
    if (value is List) {
      return value
          .map((item) => item is String ? item.trim() : '')
          .where((text) => text.isNotEmpty)
          .toList(growable: false);
    }
    if (value is String) {
      var text = value.trim();
      if (text.length >= 2 && text.startsWith('{') && text.endsWith('}')) {
        text = text.substring(1, text.length - 1);
      }
      if (text.isEmpty) {
        return const <String>[];
      }
      return text
          .split(',')
          .map((part) => _unquote(part.trim()))
          .where((item) => item.isNotEmpty)
          .toList(growable: false);
    }
    return const <String>[];
  }

  static String _unquote(String value) {
    if (value.length >= 2 && value.startsWith('"') && value.endsWith('"')) {
      return value.substring(1, value.length - 1).trim();
    }
    return value;
  }

  static String? decodeText(Object? value) {
    if (value is! String) {
      return null;
    }
    final text = value.trim();
    return text.isEmpty ? null : text;
  }

  factory ProfileRow.fromMap(Map<String, dynamic> map) {
    return ProfileRow(
      nombre: decodeText(map['nombre']),
      estilos: decodeTextArray(map['estilos_favoritos']),
      colores: decodeTextArray(map['colores_favoritos']),
      tono: decodeText(map['tono_piel']),
      repeticionUmbralDias: UmbralRepeticion.normalizar(
        map[umbralColumn] is num ? (map[umbralColumn] as num).toInt() : null,
      ),
    );
  }

  /// Payload admitido por el UPDATE: sin `estado` ni `id`. El umbral se envía
  /// solo cuando el ViewModel lo conserva explícitamente (TASK-067).
  static Map<String, dynamic> toUpdateMap({
    required String? nombre,
    required List<String> estilos,
    required List<String> colores,
    required String? tono,
    int? repeticionUmbralDias,
  }) {
    final payload = <String, dynamic>{
      'nombre': nombre,
      'estilos_favoritos': estilos,
      'colores_favoritos': colores,
      'tono_piel': tono,
    };
    if (repeticionUmbralDias != null) {
      payload[umbralColumn] = repeticionUmbralDias;
    }
    return payload;
  }
}

/// Fallo de comunicación con el servicio de perfil, con mensaje para la UI.
class ProfileServiceException implements Exception {
  const ProfileServiceException(this.message);

  final String message;

  @override
  String toString() => 'ProfileServiceException: $message';
}

/// Puerto inyectable de preferencias: permite probar ViewModels sin Supabase.
abstract class ProfileService {
  /// Lee la fila propia de `profiles` filtrando por el UID de la sesión.
  Future<ProfileRow> fetchOwn(String userId);

  /// Actualiza únicamente nombre, estilos, colores y tono de esa misma fila.
  Future<void> updatePreferences(
    String userId, {
    required String? nombre,
    required List<String> estilos,
    required List<String> colores,
    required String? tono,
    int? repeticionUmbralDias,
  });

  /// RF-609: lee el umbral de aviso de repetición. La implementación por
  /// defecto mantiene 7 días para puertos de prueba y BD sin la columna nueva.
  Future<int> fetchRepeticionUmbral(String userId) async =>
      UmbralRepeticion.predeterminado;

  /// RF-609: escribe el umbral elegido (3/7/14/30). Devuelve `false` cuando la
  /// columna todavía no existe; nunca lanza hacia la interfaz.
  Future<bool> updateRepeticionUmbral(String userId, int dias) async => false;

  /// TASK-067: lectura de vuelta que DISTINGUE «no hay columna/fallo» de un
  /// valor real. `null` significa que no se pudo confirmar la persistencia.
  Future<int?> fetchRepeticionUmbralPersistido(String userId) async =>
      await fetchRepeticionUmbral(userId);
}

/// Adaptador real sobre Supabase PostgREST (`Supabase.instance.client`).
///
/// Usa la sesión ya vigente del SDK: no recibe claves ni tokens. El filtro
/// `eq('id', userId)` se construye con el UID de la sesión autenticada, nunca
/// con un ID externo; RLS y los grants por columna protegen el resto.
class SupabaseProfileService implements ProfileService {
  SupabaseProfileService({SupabaseClient? client}) : _injectedClient = client;

  final SupabaseClient? _injectedClient;

  static const String loadErrorMessage =
      'No pudimos cargar tu perfil. Revisa tu conexión e inténtalo de nuevo.';
  static const String saveErrorMessage =
      'No pudimos guardar tus cambios. Revisa tu conexión e inténtalo de nuevo.';
  static const String missingProfileMessage =
      'No encontramos tu perfil. Vuelve a iniciar sesión.';
  static const String unavailableMessage =
      'La conexión con Supabase todavía no está lista.';

  SupabaseClient get _client {
    final injected = _injectedClient;
    if (injected != null) {
      return injected;
    }
    if (!SupabaseBootstrap.canUseAuth) {
      throw const ProfileServiceException(unavailableMessage);
    }
    return Supabase.instance.client;
  }

  @override
  Future<ProfileRow> fetchOwn(String userId) async {
    try {
      // `maybeSingle()` devuelve el mapa o null; un fallo RLS/red lanza
      // excepción y se normaliza más abajo.
      final data = await _client
          .from(ProfileRow.tableName)
          .select(ProfileRow.columns.join(','))
          .eq('id', userId)
          .maybeSingle();
      if (data == null) {
        throw const ProfileServiceException(missingProfileMessage);
      }
      return ProfileRow.fromMap(data);
    } on ProfileServiceException {
      rethrow;
    } catch (_) {
      // Una base sin la migración del umbral rechazaría la columna y dejaría
      // el perfil sin cargar nunca: se reintenta sin ella con el valor por
      // defecto, sin perder nombre ni preferencias.
      try {
        final columnas = ProfileRow.columns
            .where((columna) => columna != ProfileRow.umbralColumn)
            .join(',');
        final data = await _client
            .from(ProfileRow.tableName)
            .select(columnas)
            .eq('id', userId)
            .maybeSingle();
        if (data == null) {
          throw const ProfileServiceException(missingProfileMessage);
        }
        return ProfileRow.fromMap(data);
      } on ProfileServiceException {
        rethrow;
      } catch (_) {
        throw const ProfileServiceException(loadErrorMessage);
      }
    }
  }

  @override
  Future<void> updatePreferences(
    String userId, {
    required String? nombre,
    required List<String> estilos,
    required List<String> colores,
    required String? tono,
    int? repeticionUmbralDias,
  }) async {
    try {
      final payload = ProfileRow.toUpdateMap(
        nombre: nombre,
        estilos: estilos,
        colores: colores,
        tono: tono,
        repeticionUmbralDias: repeticionUmbralDias,
      );
      // postgrest 2.x no devuelve un wrapper con campo `error`: el UPDATE
      // exitoso (HTTP 204) no produce datos y los fallos se lanzan como
      // PostgrestException. Si `await` termina sin lanzar, el guardado
      // se dio por bueno; el `catch` de abajo normaliza cualquier fallo.
      await _client.from(ProfileRow.tableName).update(payload).eq('id', userId);
    } on ProfileServiceException {
      rethrow;
    } catch (_) {
      throw const ProfileServiceException(saveErrorMessage);
    }
  }

  @override
  Future<int> fetchRepeticionUmbral(String userId) async {
    try {
      final data = await _client
          .from(ProfileRow.tableName)
          .select(ProfileRow.umbralColumn)
          .eq('id', userId)
          .maybeSingle();
      if (data == null) {
        return UmbralRepeticion.predeterminado;
      }
      final valor = data[ProfileRow.umbralColumn];
      return UmbralRepeticion.normalizar(valor is num ? valor.toInt() : null);
    } catch (_) {
      // Columna no migrada, red o permisos: conservar el default sin error.
      return UmbralRepeticion.predeterminado;
    }
  }

  @override
  Future<int?> fetchRepeticionUmbralPersistido(String userId) async {
    try {
      final data = await _client
          .from(ProfileRow.tableName)
          .select(ProfileRow.umbralColumn)
          .eq('id', userId)
          .maybeSingle();
      if (data == null) {
        return null;
      }
      final valor = data[ProfileRow.umbralColumn];
      if (valor is num && UmbralRepeticion.esValido(valor.toInt())) {
        return valor.toInt();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> updateRepeticionUmbral(String userId, int dias) async {
    if (!UmbralRepeticion.esValido(dias)) {
      return false;
    }
    try {
      await _client
          .from(ProfileRow.tableName)
          .update(<String, dynamic>{ProfileRow.umbralColumn: dias})
          .eq('id', userId);
      return true;
    } catch (_) {
      return false;
    }
  }
}
