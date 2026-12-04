import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:stylemate/core/config/api_config_service.dart';
import 'package:stylemate/core/config/app_config.dart';
import 'package:stylemate/core/config/supabase_bootstrap.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_product.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Mensaje de error de la capa de maquillaje. Nunca contiene URL, IP, token,
/// código HTTP ni cuerpo de la respuesta: esos datos son técnicos o sensibles.
class MakeupServiceException implements Exception {
  const MakeupServiceException(this.message);

  final String message;

  @override
  String toString() => 'MakeupServiceException($message)';
}

/// Puerto de inventario propio (AMM-01…04). El usuario se deriva del JWT; por
/// eso ninguna firma acepta `user_id` ni lo envía en el cuerpo.
abstract class MakeupProductService {
  Future<List<MakeupProduct>> listMine({String? categoria, bool? activa});

  Future<MakeupProduct> create(Map<String, Object?> campos);

  Future<MakeupProduct> update(String id, Map<String, Object?> campos);

  /// Baja lógica: `DELETE /:id` conserva la fila y la foto.
  Future<MakeupProduct> deactivate(String id);
}

/// Cliente HTTP de `/api/v1/makeup/products` con el access token del SDK
/// oficial de Supabase. Sin cache de tokens, sin credenciales administrativas.
class HttpMakeupProductService implements MakeupProductService {
  HttpMakeupProductService({
    http.Client? client,
    String? baseUrl,
    String? Function()? accessTokenProvider,
    ApiBaseUrlProvider? apiBaseUrlProvider,
  }) : _client = client ?? http.Client(),
       _baseUrlFijo = baseUrl == null
           ? null
           : AppConfig.normalizeBaseUrl(baseUrl),
       _apiBaseUrlProvider = apiBaseUrlProvider ?? ApiConfigService.instance,
       _accessTokenProvider = accessTokenProvider ?? defaultAccessToken;

  static const String productsPath = '/api/v1/makeup/products';
  static const Duration requestTimeout = Duration(seconds: 20);

  static const String _errorConexion =
      'No pudimos conectar con el servidor. Revisa tu conexión e inténtalo otra vez.';
  static const String _errorSesion =
      'Tu sesión no está disponible. Vuelve a iniciar sesión para continuar.';
  static const String _errorServidor =
      'El servidor no pudo completar la operación. Inténtalo de nuevo.';
  static const String _errorRespuesta =
      'La respuesta del servidor no fue válida. Inténtalo de nuevo.';

  final http.Client _client;
  final String? _baseUrlFijo;
  final ApiBaseUrlProvider _apiBaseUrlProvider;
  final String? Function() _accessTokenProvider;

  String get baseUrl => _baseUrlFijo ?? _apiBaseUrlProvider.baseUrl;

  /// Lee el token de la sesión vigente del SDK; sin SDK devuelve `null`.
  static String? defaultAccessToken() {
    try {
      return Supabase.instance.client.auth.currentSession?.accessToken;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<MakeupProduct>> listMine({
    String? categoria,
    bool? activa,
  }) async {
    final consulta = <String, String>{
      if (categoria != null && categoria.isNotEmpty) 'categoria': categoria,
      if (activa != null) 'activa': activa.toString(),
    };
    final uri = Uri.parse('$baseUrl$productsPath')
        .replace(queryParameters: consulta.isEmpty ? null : consulta);
    final response = await _request(() => _client.get(uri, headers: _headers));
    final crudos = _listaDeRespuesta(response.body);
    final productos = <MakeupProduct>[];
    for (final entrada in crudos) {
      final producto = MakeupProduct.fromJson(entrada);
      if (producto != null) {
        productos.add(producto);
      }
    }
    return List<MakeupProduct>.unmodifiable(productos);
  }

  @override
  Future<MakeupProduct> create(Map<String, Object?> campos) async {
    final response = await _request(
      () => _client.post(
        Uri.parse('$baseUrl$productsPath'),
        headers: _headers,
        body: jsonEncode(_cuerpo(campos)),
      ),
    );
    return _productoDeRespuesta(response.body);
  }

  @override
  Future<MakeupProduct> update(String id, Map<String, Object?> campos) async {
    if (id.trim().isEmpty) {
      throw const MakeupServiceException(_errorRespuesta);
    }
    final response = await _request(
      () => _client.patch(
        Uri.parse('$baseUrl$productsPath/${Uri.encodeComponent(id.trim())}'),
        headers: _headers,
        body: jsonEncode(_cuerpo(campos)),
      ),
    );
    return _productoDeRespuesta(response.body);
  }

  @override
  Future<MakeupProduct> deactivate(String id) async {
    if (id.trim().isEmpty) {
      throw const MakeupServiceException(_errorRespuesta);
    }
    final response = await _request(
      () => _client.delete(
        Uri.parse('$baseUrl$productsPath/${Uri.encodeComponent(id.trim())}'),
      ),
    );
    return _productoDeRespuesta(response.body);
  }

  Map<String, String> get _headers => <String, String>{
    'Authorization': 'Bearer $_token',
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  String get _token {
    final token = _accessTokenProvider();
    if (token == null || token.isEmpty) {
      throw const MakeupServiceException(_errorSesion);
    }
    return token;
  }

  /// Normaliza el cuerpo: quita claves prohibidas aunque el llamador las haya
  /// incluido por error. Ninguna petición viaja con identidad de otra cuenta.
  static Map<String, Object?> _cuerpo(Map<String, Object?> campos) {
    const permitidas = <String>{
      'categoria',
      'nombre',
      'color',
      'color_hex',
      'acabado',
      'disponibilidad',
      'foto_path',
      'tonos',
      'activa',
    };
    return Map<String, Object?>.fromEntries(
      campos.entries.where((entrada) => permitidas.contains(entrada.key)),
    );
  }

  Future<http.Response> _request(
    Future<http.Response> Function() accion,
  ) async {
    if (baseUrl.trim().isEmpty) {
      throw const MakeupServiceException(_errorConexion);
    }
    // El token se valida antes de Abrir la petición para GET y para el resto.
    _token;
    http.Response response;
    try {
      response = await accion().timeout(requestTimeout);
    } on TimeoutException catch (_) {
      throw const MakeupServiceException(_errorConexion);
    } on http.ClientException catch (_) {
      throw const MakeupServiceException(_errorConexion);
    } on SocketException catch (_) {
      throw const MakeupServiceException(_errorConexion);
    } catch (_) {
      throw const MakeupServiceException(_errorServidor);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      // 401/403 se nombran sin exponer el código: la usuaria debe saber que
      // tiene que iniciar sesión, no leer detalles del servidor.
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const MakeupServiceException(_errorSesion);
      }
      throw const MakeupServiceException(_errorServidor);
    }
    return response;
  }

  static Object? _raiz(String cuerpo) {
    try {
      final decodificado = jsonDecode(cuerpo);
      if (decodificado is Map) {
        final mapa = Map<String, dynamic>.from(decodificado);
        final data = mapa['data'];
        if (data is Map || data is List) {
          return data;
        }
        return mapa;
      }
      if (decodificado is List) {
        return decodificado;
      }
    } catch (_) {
      // Cuerpo no JSON: se degrada a respuesta inválida.
    }
    return null;
  }

  static List<Object?> _listaDeRespuesta(String cuerpo) {
    final raiz = _raiz(cuerpo);
    if (raiz is List) {
      return raiz;
    }
    if (raiz is Map) {
      for (final clave in <String>['products', 'productos', 'items']) {
        final lista = raiz[clave];
        if (lista is List) {
          return lista;
        }
      }
      // Una sola fila también es aceptable como listado de un producto.
      if (raiz.containsKey('id')) {
        return <Object?>[raiz];
      }
    }
    throw const MakeupServiceException(_errorRespuesta);
  }

  static MakeupProduct _productoDeRespuesta(String cuerpo) {
    final raiz = _raiz(cuerpo);
    final mapa = raiz is Map
        ? raiz
        : (raiz is List && raiz.isNotEmpty && raiz.first is Map
              ? raiz.first as Map
              : null);
    final producto = mapa == null
        ? null
        : MakeupProduct.fromJson(Map<String, dynamic>.from(mapa));
    if (producto == null) {
      throw const MakeupServiceException(_errorRespuesta);
    }
    return producto;
  }
}

/// Acceso al bucket privado `makeup-photos` de Supabase Storage.
///
/// La UI recibe solo URLs firmadas de caducidad corta; nunca muestra ni
/// guarda la ruta interna del objeto.
abstract class MakeupPhotoStore {
  static const String bucket = 'makeup-photos';
  static const int ttlSeconds = 3600;

  /// Sube los bytes ya validados/comprimidos bajo `<uid>/...` y devuelve la
  /// ruta privada que se envía a la API.
  Future<String> uploadBytes({
    required String uid,
    required String extension,
    required Uint8List bytes,
  });

  /// Resuelve una URL firmada para mostrar una foto propia.
  Future<String> signedUrl(String path, {int expiresInSeconds = ttlSeconds});
}

/// Adaptador real sobre el SDK oficial. Sin inicializar, falla con un mensaje
/// controlado en lugar de lanzar una excepción del plugin hacia la interfaz.
class SupabaseMakeupPhotoStore implements MakeupPhotoStore {
  SupabaseMakeupPhotoStore({SupabaseClient? client})
    : _clientInyectado = client;

  final SupabaseClient? _clientInyectado;

  SupabaseClient get _clientActual {
    final inyectado = _clientInyectado;
    if (inyectado != null) {
      return inyectado;
    }
    if (!SupabaseBootstrap.canUseAuth) {
      throw const MakeupServiceException(
        'Tu sesión no está disponible. Vuelve a iniciar sesión para continuar.',
      );
    }
    return Supabase.instance.client;
  }

  @override
  Future<String> uploadBytes({
    required String uid,
    required String extension,
    required Uint8List bytes,
  }) async {
    if (uid.trim().isEmpty || bytes.isEmpty) {
      throw const MakeupServiceException(
        'No pudimos guardar la foto. Inténtalo de nuevo.',
      );
    }
    final ext = extension.toLowerCase();
    if (!<String>{'jpg', 'jpeg', 'png'}.contains(ext)) {
      throw const MakeupServiceException('Formato de foto no admitido.');
    }
    final id =
        '${DateTime.now().microsecondsSinceEpoch}_${DateTime.now().microsecond}';
    final path = '${uid.trim()}/$id.${ext == 'jpeg' ? 'jpg' : ext}';
    try {
      await _clientActual.storage
          .from(MakeupPhotoStore.bucket)
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              contentType: ext == 'png' ? 'image/png' : 'image/jpeg',
              upsert: false,
            ),
          );
      return path;
    } catch (_) {
      throw const MakeupServiceException(
        'No pudimos guardar la foto en tu almacenamiento privado. '
        'Inténtalo de nuevo.',
      );
    }
  }

  @override
  Future<String> signedUrl(String path, {int expiresInSeconds = 3600}) async {
    if (path.trim().isEmpty) {
      throw const MakeupServiceException('Esta foto ya no está disponible.');
    }
    try {
      return await _clientActual.storage
          .from(MakeupPhotoStore.bucket)
          .createSignedUrl(path, expiresInSeconds);
    } catch (_) {
      throw const MakeupServiceException('No pudimos cargar la foto.');
    }
  }
}
