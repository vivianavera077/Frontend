import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:stylemate/core/config/supabase_bootstrap.dart';
import 'package:stylemate/features/wardrobe/data/native_file_stub.dart'
    if (dart.library.io) 'native_file_io.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Puerto de bajo nivel que envuelve al cliente de Supabase (PostgREST +
/// Storage). Permite probar [DefaultGarmentService] con un fake sin red.
abstract class GarmentRemote {
  Future<List<Map<String, dynamic>>> selectMine(String uid);

  /// Subida nativa por ruta de archivo (`dart:io.File` en Android).
  Future<String> uploadFile({
    required String path,
    required String filePath,
    required String contentType,
  });

  /// Subida de bytes en memoria, necesaria en Web donde `dart:io.File` no
  /// existe. Es miembro del puerto (no una extensión) para que la llamada con
  /// tipo estático [GarmentRemote] despache al adaptador real: una extensión
  /// se resuelve en tiempo de compilación y delegaba a `uploadFile`, que en
  /// Web lanza desde el stub nativo. Los fakes que extiendan el puerto heredan
  /// este valor por defecto y siguen delegando en su `uploadFile`.
  Future<String> uploadBytes({
    required String path,
    required String filePath,
    required Uint8List bytes,
    required String contentType,
  }) => uploadFile(path: path, filePath: filePath, contentType: contentType);

  Future<String> signedUrl(String path, int expiresInSeconds);

  /// UPDATE por `id` **y** `user_id`: devuelve 1 fila o falla; nunca inserta,
  /// por lo que no puede duplicar una prenda. `updated_at` se añade en el
  /// adaptador porque `garments` no tiene trigger que lo actualice.
  Future<Map<String, dynamic>> updateGarment({
    required String uid,
    required String id,
    required Map<String, dynamic> campos,
  }) => throw UnimplementedError('updateGarment requiere un adaptador real.');

  /// INSERT atómico de la prenda con el UID de sesión. Devuelve la fila creada
  /// gracias a `.select().single()`. Valores por defecto para fakes antiguos.
  Future<Map<String, dynamic>> insertGarment({
    required String uid,
    required String photoPath,
    required String categoria,
    String? color,
    String? estilo,
    String? marca,
    bool esFavorita = false,
    String? nombreEtiqueta,
    String? subcategoria,
    String? clima,
    List<String>? ocasiones,
    String? colorId,
  }) => throw UnimplementedError('insertGarment requiere un adaptante real.');

  /// Compensación: borra solo el objeto indicado si se subió en este flujo.
  Future<void> removeStoredPhoto(String path) async {}
}

/// Convierte el texto de `garments.estilo` (IDs separados por coma) en una
/// lista de IDs. Conserva el orden canónico y descarta vacíos; es una utilidad
/// de lectura para el agente, **no** una columna de la base: `garments` solo
/// tiene `estilo` y nunca debe recibir una clave `estilos` en INSERT/UPDATE.
List<String> estilosDesdeTexto(String? texto) {
  if (texto == null) {
    return const <String>[];
  }
  return texto
      .split(',')
      .map((valor) => valor.trim())
      .where((valor) => valor.isNotEmpty)
      .toList(growable: false);
}

/// Adaptador real sobre `Supabase.instance.client`.
///
/// Usa la sesión vigente del SDK: no recibe tokens ni claves. El filtro por
/// usuario se construye con el UID de la sesión y RLS protege el resto.
class SupabaseGarmentRemote implements GarmentRemote {
  /// Tope de filas por listado para no descargar un armario ilimitado.
  static const int limiteListado = 300;

  SupabaseGarmentRemote({SupabaseClient? client}) : _injectedClient = client;

  final SupabaseClient? _injectedClient;

  SupabaseClient get _client {
    final injected = _injectedClient;
    if (injected != null) {
      return injected;
    }
    if (!SupabaseBootstrap.canUseAuth) {
      throw const GarmentServiceException(WardrobeMessages.unavailable);
    }
    return Supabase.instance.client;
  }

  @override
  Future<List<Map<String, dynamic>>> selectMine(String uid) async {
    final rows = await _client
        .from(Garment.tableName)
        .select(Garment.columns.join(','))
        .eq('user_id', uid)
        // RF-211: la baja lógica oculta la prenda sin DELETE físico.
        .eq('activa', true)
        .order('created_at', ascending: false)
        // Tope de seguridad: evita descargar un armario enorme de golpe.
        .limit(limiteListado);
    return rows
        .map<Map<String, dynamic>>(
          (row) => Map<String, dynamic>.from(row as Map),
        )
        .toList(growable: false);
  }

  @override
  Future<String> uploadFile({
    required String path,
    required String filePath,
    required String contentType,
  }) async {
    return _client.storage
        .from(Garment.storageBucket)
        .upload(
          path,
          nativeFile(filePath),
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );
  }

  /// Implementación real que sustituye al valor por defecto del puerto.
  @override
  Future<String> uploadBytes({
    required String path,
    required String filePath,
    required Uint8List bytes,
    required String contentType,
  }) async {
    return _client.storage
        .from(Garment.storageBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );
  }

  @override
  Future<String> signedUrl(String path, int expiresInSeconds) {
    return _client.storage
        .from(Garment.storageBucket)
        .createSignedUrl(path, expiresInSeconds);
  }

  @override
  Future<Map<String, dynamic>> insertGarment({
    required String uid,
    required String photoPath,
    required String categoria,
    String? color,
    String? estilo,
    String? marca,
    bool esFavorita = false,
    String? nombreEtiqueta,
    String? subcategoria,
    String? clima,
    List<String>? ocasiones,
    String? colorId,
  }) async {
    // Sin `id` ni fechas: los genera la base. El UID es el de la sesión; RLS
    // exige que coincida con auth.uid(). Una sola fila o excepción.
    // `color_dominante` guarda el ID de la paleta; `color` se reutiliza como
    // respaldo según el contrato TASK-009 Fase 3.
    // RF-204/205: `garments` solo tiene la columna `estilo` (texto con IDs
    // separados por coma). Enviar `estilos` provoca un error de vinculación de
    // columna y deja el registro sin persistir; por eso nunca se incluye.
    final row = await _client
        .from(Garment.tableName)
        .insert(
          buildGarmentInsertPayload(
            uid: uid,
            photoPath: photoPath,
            categoria: categoria,
            color: color,
            estilo: estilo,
            marca: marca,
            esFavorita: esFavorita,
            nombreEtiqueta: nombreEtiqueta,
            subcategoria: subcategoria,
            clima: clima,
            ocasiones: ocasiones,
            colorId: colorId,
          ),
        )
        .select(Garment.columns.join(','))
        .single();
    return Map<String, dynamic>.from(row as Map);
  }

  @override
  Future<Map<String, dynamic>> updateGarment({
    required String uid,
    required String id,
    required Map<String, dynamic> campos,
  }) async {
    final row = await _client
        .from(Garment.tableName)
        .update(buildGarmentUpdatePayload(campos))
        .eq('id', id)
        .eq('user_id', uid)
        .select(Garment.columns.join(','))
        .single();
    return Map<String, dynamic>.from(row as Map);
  }

  @override
  Future<void> removeStoredPhoto(String path) async {
    await _client.storage.from(Garment.storageBucket).remove(<String>[path]);
  }
}

/// Payload del INSERT de `garments`, aislado como función pura para verificar
/// sin red que solo se escriben columnas reales. TASK-085: nunca `estilos`.
Map<String, dynamic> buildGarmentInsertPayload({
  required String uid,
  required String photoPath,
  required String categoria,
  String? color,
  String? estilo,
  String? marca,
  bool esFavorita = false,
  String? nombreEtiqueta,
  String? subcategoria,
  String? clima,
  List<String>? ocasiones,
  String? colorId,
}) => <String, dynamic>{
  'user_id': uid,
  'photo_path': photoPath,
  'categoria': categoria,
  'color': ?color,
  'estilo': ?estilo,
  'marca': ?marca,
  'es_favorita': esFavorita,
  'nombre_etiqueta': ?nombreEtiqueta,
  'subcategoria': ?subcategoria,
  'clima': ?clima,
  'ocasiones': ocasiones ?? const <String>[],
  'color_dominante': ?colorId,
};

/// Payload de todo UPDATE de `garments`: incluye `updated_at` porque la tabla
/// no tiene trigger. Se aísla como función pura para poder comprobarlo sin red.
Map<String, dynamic> buildGarmentUpdatePayload(
  Map<String, dynamic> campos, {
  DateTime? now,
}) => <String, dynamic>{
  ...campos,
  'updated_at': (now ?? DateTime.now()).toUtc().toIso8601String(),
};

/// Servicio de prendas inyectable en ViewModels (RF-201/202/203).
abstract class GarmentService {
  /// Lista únicamente las prendas de [uid], ordenadas por fecha descendente.
  Future<List<Garment>> listMine(String uid);

  /// Regenera las URLs firmadas de la instantánea ya cargada, sin volver a
  /// consultar `garments`. Se usa al reanudar la app o volver a una pestaña:
  /// una URL con TTL corto caduca aunque la prenda siga en el armario.
  /// Valor por defecto para no romper fakes: devolver la lista sin cambios.
  Future<List<Garment>> refreshPhotoUrls({
    required String uid,
    required List<Garment> garments,
  }) async => garments;

  /// Sube la foto al bucket privado bajo `<uid>/...` y devuelve una URL firmada
  /// de caducidad corta. No inserta el registro completo de la prenda.
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  });

  /// Variante Web: recibe los bytes leídos del `XFile`. Es miembro del puerto
  /// para que la llamada desde los ViewModels (tipo [GarmentService]) llegue a
  /// [DefaultGarmentService] en lugar de resolverse como extensión estática.
  Future<PreparedPhoto> storePhotoBytes({
    required String uid,
    required String localPath,
    required String extension,
    required Uint8List bytes,
  }) => storePhoto(uid: uid, localPath: localPath, extension: extension);

  /// Vincula una foto ya subida con una nueva fila propia (RF-205).
  /// Valores por defecto para no romper fakes que aún no lo implementan.
  Future<Garment> insertGarment({
    required String uid,
    required String photoPath,
    required String categoria,
    String? color,
    String? estilo,
    String? marca,
    bool esFavorita = false,
    String? nombreEtiqueta,
    String? subcategoria,
    String? clima,
    List<String>? ocasiones,
    String? colorId,
  }) => throw UnimplementedError('insertGarment requiere un servicio real.');

  /// RF-210: UPDATE de la prenda existente por `id` + UID de sesión. Nunca
  /// inserta: guardar cambios no puede crear una copia/duplicado.
  Future<Garment> updateGarment({
    required String uid,
    required String id,
    required Map<String, dynamic> campos,
  }) => throw UnimplementedError('updateGarment requiere un servicio real.');

  /// RF-212: escribe el estado deseado calculado desde el estado previo que ya
  /// tiene la tarjeta/ficha. La interfaz desactiva el botón durante la petición
  /// para que no se produzca un doble toggle.
  Future<Garment> setFavorita({
    required String uid,
    required String id,
    required bool valor,
  }) => updateGarment(
    uid: uid,
    id: id,
    campos: <String, dynamic>{'es_favorita': valor},
  );

  /// RF-211: baja lógica. La fila se conserva; `listMine` deja de devolverla.
  Future<Garment> deactivateGarment({
    required String uid,
    required String id,
  }) => updateGarment(
    uid: uid,
    id: id,
    campos: <String, dynamic>{'activa': false},
  );

  /// RF-217: cambia el estado de disponibilidad con el UID de sesión. Valor por
  /// defecto para fakes antiguos; la validación del catálogo vive en la
  /// implementación real.
  Future<Garment> setDisponibilidad({
    required String uid,
    required String id,
    required String valor,
  }) => updateGarment(
    uid: uid,
    id: id,
    campos: <String, dynamic>{
      'disponibilidad': Disponibilidad.normalizar(valor) ?? valor,
    },
  );

  /// Borra el objeto indicado solo cuando la foto se subió en este flujo.
  Future<void> removeStoredPhoto(String path) async {}
}

/// Implementación por defecto sobre [GarmentRemote].
class DefaultGarmentService implements GarmentService {
  /// TASK-085: el TTL pasa de 300 s a 3600 s. Con cinco minutos las fotos
  /// caducaban al reabrir la app y aparecían iconos rotos en todas las pantallas.
  DefaultGarmentService({GarmentRemote? remote, int signedUrlTtlSeconds = 3600})
    : _remote = remote ?? SupabaseGarmentRemote(),
      _ttl = signedUrlTtlSeconds;

  final GarmentRemote _remote;
  final int _ttl;
  final Random _random = Random();

  static const Set<String> allowedExtensions = <String>{'jpg', 'jpeg', 'png'};

  String _contentType(String extension) =>
      extension == 'png' ? 'image/png' : 'image/jpeg';

  /// Nombre único dentro de la carpeta de la usuaria. Se usa hora en
  /// microsegundos + aleatorio para no depender de paquetes no autorizados.
  String _objectPath(String uid, String extension) {
    final id =
        '${DateTime.now().microsecondsSinceEpoch}_${_random.nextInt(1 << 30)}';
    return '$uid/$id.$extension';
  }

  @override
  Future<List<Garment>> listMine(String uid) async {
    try {
      final rows = await _remote.selectMine(uid);
      final garments = <Garment>[];
      for (final row in rows) {
        final photoPath = row['photo_path'] as String? ?? '';
        String? url;
        if (photoPath.isNotEmpty) {
          try {
            url = await _remote.signedUrl(photoPath, _ttl);
          } catch (_) {
            // Una foto cuyo objeto ya no existe no debe impedir listar el
            // resto: se muestra la tarjeta sin miniatura.
            url = null;
          }
        }
        garments.add(Garment.fromMap(row, photoUrl: url));
      }
      return garments;
    } on GarmentServiceException {
      rethrow;
    } catch (_) {
      throw const GarmentServiceException(WardrobeMessages.loadError);
    }
  }

  @override
  Future<List<Garment>> refreshPhotoUrls({
    required String uid,
    required List<Garment> garments,
  }) async {
    if (uid.isEmpty || garments.isEmpty) {
      return garments;
    }
    final resultado = <Garment>[];
    for (final prenda in garments) {
      final path = prenda.photoPath;
      if (path.isEmpty) {
        resultado.add(prenda);
        continue;
      }
      try {
        final url = await _remote.signedUrl(path, _ttl);
        resultado.add(prenda.copyWith(photoUrl: url));
      } catch (_) {
        // Si una foto ya no existe, se conserva la URL previa: una tarjeta no
        // debe desaparecer del armario por un objeto de Storage ausente.
        resultado.add(prenda);
      }
    }
    return List<Garment>.unmodifiable(resultado);
  }

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => _store(uid: uid, localPath: localPath, extension: extension);

  /// Implementación real que sustituye al valor por defecto del puerto.
  @override
  Future<PreparedPhoto> storePhotoBytes({
    required String uid,
    required String localPath,
    required String extension,
    required Uint8List bytes,
  }) => _store(
    uid: uid,
    localPath: localPath,
    extension: extension,
    bytes: bytes,
  );

  Future<PreparedPhoto> _store({
    required String uid,
    required String localPath,
    required String extension,
    Uint8List? bytes,
  }) async {
    final ext = extension.toLowerCase();
    if (!allowedExtensions.contains(ext)) {
      throw const GarmentServiceException(WardrobeMessages.unsupportedImage);
    }
    // En Web no existe `dart:io.File`: sin bytes la única ruta posible sería
    // el stub nativo, que lanza. Explicitamos la causa antes de intentarla.
    if (kIsWeb && bytes == null) {
      throw const GarmentServiceException(
        WardrobeMessages.uploadWebBytesMissing,
      );
    }
    final path = _objectPath(uid, ext);
    try {
      if (kIsWeb) {
        await _remote.uploadBytes(
          path: path,
          filePath: localPath,
          bytes: bytes!,
          contentType: _contentType(ext),
        );
      } else {
        await _remote.uploadFile(
          path: path,
          filePath: localPath,
          contentType: _contentType(ext),
        );
      }
      final url = await _remote.signedUrl(path, _ttl);
      return PreparedPhoto(
        localPath: localPath,
        storagePath: path,
        signedUrl: url,
      );
    } on GarmentServiceException {
      rethrow;
    } catch (error) {
      throw GarmentServiceException(mapGarmentUploadError(error));
    }
  }

  @override
  Future<Garment> insertGarment({
    required String uid,
    required String photoPath,
    required String categoria,
    String? color,
    String? estilo,
    String? marca,
    bool esFavorita = false,
    String? nombreEtiqueta,
    String? subcategoria,
    String? clima,
    List<String>? ocasiones,
    String? colorId,
  }) async {
    if (uid.isEmpty) {
      throw const GarmentServiceException(WardrobeMessages.noSession);
    }
    if (photoPath.isEmpty) {
      throw const GarmentServiceException(
        WardrobeMessages.registerMissingPhoto,
      );
    }
    final cleanCategory = categoria.trim();
    if (cleanCategory.isEmpty) {
      throw const GarmentServiceException(WardrobeMessages.categoryRequired);
    }
    try {
      final row = await _remote.insertGarment(
        uid: uid,
        photoPath: photoPath,
        categoria: cleanCategory,
        color: color,
        estilo: estilo,
        marca: marca,
        esFavorita: esFavorita,
        nombreEtiqueta: nombreEtiqueta,
        subcategoria: subcategoria,
        clima: clima,
        ocasiones: ocasiones,
        colorId: colorId,
      );
      final created = Garment.fromMap(row, photoUrl: null);
      if (created.id.isEmpty || created.photoPath.isEmpty) {
        throw const GarmentServiceException(WardrobeMessages.registerError);
      }
      return created;
    } on GarmentServiceException {
      rethrow;
    } catch (error) {
      throw GarmentServiceException(mapGarmentInsertError(error));
    }
  }

  @override
  Future<Garment> setFavorita({
    required String uid,
    required String id,
    required bool valor,
  }) => updateGarment(
    uid: uid,
    id: id,
    campos: <String, dynamic>{'es_favorita': valor},
  );

  @override
  Future<Garment> deactivateGarment({
    required String uid,
    required String id,
  }) => updateGarment(
    uid: uid,
    id: id,
    campos: <String, dynamic>{'activa': false},
  );

  @override
  Future<Garment> setDisponibilidad({
    required String uid,
    required String id,
    required String valor,
  }) {
    final canonico = Disponibilidad.normalizar(valor);
    if (canonico == null) {
      throw const GarmentServiceException(
        WardrobeMessages.disponibilidadInvalida,
      );
    }
    return updateGarment(
      uid: uid,
      id: id,
      campos: <String, dynamic>{'disponibilidad': canonico},
    );
  }

  @override
  Future<Garment> updateGarment({
    required String uid,
    required String id,
    required Map<String, dynamic> campos,
  }) async {
    if (uid.isEmpty) {
      throw const GarmentServiceException(WardrobeMessages.noSession);
    }
    if (id.isEmpty) {
      throw const GarmentServiceException(WardrobeMessages.missingId);
    }
    if (campos.isEmpty) {
      throw const GarmentServiceException(WardrobeMessages.editError);
    }
    try {
      final row = await _remote.updateGarment(uid: uid, id: id, campos: campos);
      final updated = Garment.fromMap(row);
      if (updated.id.isEmpty) {
        throw const GarmentServiceException(WardrobeMessages.editError);
      }
      return updated;
    } on GarmentServiceException {
      rethrow;
    } catch (error) {
      throw GarmentServiceException(
        mapGarmentOperationError(error, fallback: _updateFallback(campos)),
      );
    }
  }

  /// Mensaje acorde a la operación real, sin exponer códigos HTTP.
  String _updateFallback(Map<String, dynamic> campos) {
    if (campos['activa'] == false) {
      return WardrobeMessages.deactivateError;
    }
    if (campos.containsKey('es_favorita')) {
      return WardrobeMessages.favoriteError;
    }
    if (campos.containsKey('disponibilidad')) {
      return WardrobeMessages.disponibilidadError;
    }
    return WardrobeMessages.editError;
  }

  @override
  Future<void> removeStoredPhoto(String path) async {
    if (path.isEmpty) {
      return;
    }
    try {
      await _remote.removeStoredPhoto(path);
    } catch (_) {
      // Nunca simular éxito: el ViewModel decide cómo informar el fallo.
      throw const GarmentServiceException(WardrobeMessages.rollbackError);
    }
  }
}

/// Convierte un fallo real del INSERT en un mensaje concreto, sin exponer
/// códigos HTTP al usuario y sin inventar una prenda registrada.
String mapGarmentInsertError(Object error) {
  final status = int.tryParse(
    error is StorageException ? error.statusCode ?? '' : '',
  );
  if (status == 401 || status == 403) {
    return WardrobeMessages.registerForbidden;
  }
  if (status != null && status >= 500) {
    return WardrobeMessages.registerServer;
  }
  final text = error.toString().toLowerCase();
  if (text.contains('socket') ||
      text.contains('network') ||
      text.contains('failed to fetch') ||
      text.contains('connection') ||
      text.contains('timeout') ||
      text.contains('timed out')) {
    return WardrobeMessages.registerNetwork;
  }
  return WardrobeMessages.registerError;
}

/// Convierte un fallo real de UPDATE en un mensaje concreto. Conserva el
/// mensaje de la operación (edición, favorita o baja) como texto de reserva.
String mapGarmentOperationError(Object error, {required String fallback}) {
  final status = int.tryParse(
    error is StorageException ? error.statusCode ?? '' : '',
  );
  if (status == 401 || status == 403) {
    return WardrobeMessages.forbidden;
  }
  if (status != null && status >= 500) {
    return WardrobeMessages.operationServer;
  }
  final text = error.toString().toLowerCase();
  if (text.contains('socket') ||
      text.contains('network') ||
      text.contains('failed to fetch') ||
      text.contains('connection') ||
      text.contains('timeout') ||
      text.contains('timed out')) {
    return WardrobeMessages.operationNetwork;
  }
  return fallback;
}

/// Convierte un fallo real de Storage en un mensaje concreto y accionable, en
/// lugar del texto genérico que ocultaba el código HTTP. Puro y sin red: se
/// prueba directamente con [StorageException] y errores de conexión simulados.
String mapGarmentUploadError(Object error) {
  final status = int.tryParse(
    error is StorageException ? error.statusCode ?? '' : '',
  );
  if (status == 401 || status == 403) {
    return WardrobeMessages.uploadForbidden;
  }
  if (status == 404) {
    return WardrobeMessages.uploadStorageMissing;
  }
  if (status == 409) {
    return WardrobeMessages.uploadConflict;
  }
  if (status == 413) {
    return WardrobeMessages.uploadTooLarge;
  }
  if (status != null && status >= 500) {
    return WardrobeMessages.uploadServer;
  }
  final text = error.toString().toLowerCase();
  if (text.contains('socket') ||
      text.contains('network') ||
      text.contains('failed to fetch') ||
      text.contains('connection') ||
      text.contains('timeout') ||
      text.contains('timed out')) {
    return WardrobeMessages.uploadNetwork;
  }
  return WardrobeMessages.uploadError;
}
