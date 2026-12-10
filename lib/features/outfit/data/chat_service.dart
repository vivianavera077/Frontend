import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:stylemate/core/config/api_config_service.dart';
import 'package:stylemate/core/config/app_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Mensaje del chat «Asistente de estilo» (contrato TASK-169 §2).
///
/// `role` solo admite `user` o `assistant`; es también el formato que se
/// persiste en la memoria local del dispositivo.
@immutable
class ChatMensaje {
  const ChatMensaje({
    required this.role,
    required this.content,
    this.outfitData,
  });

  const ChatMensaje.usuaria(this.content) : role = 'user', outfitData = null;

  const ChatMensaje.asistente(this.content, {this.outfitData})
    : role = 'assistant';

  final String role;
  final String content;

  /// Outfit opcional que acompañó a este mensaje del asistente. Se conserva
  /// solo en la memoria local: [toJson] (el que viaja a la API) nunca lo envía.
  final OutfitData? outfitData;

  bool get esUsuaria => role == 'user';

  /// Formato exacto de la API: solo `role` y `content`.
  Map<String, Object?> toJson() => <String, Object?>{
    'role': role,
    'content': content,
  };

  /// Formato de la memoria local: añade `outfit_data` cuando existe. Los
  /// historiales anteriores (sin esa clave) siguen cargando igual.
  Map<String, Object?> toMemoryJson() => <String, Object?>{
    ...toJson(),
    if (outfitData != null) 'outfit_data': outfitData!.toJson(),
  };

  /// Devuelve `null` si el registro no cumple el contrato; nunca inventa texto.
  /// `outfit_data` es opcional y uno inválido no descarta el mensaje.
  static ChatMensaje? fromJson(Object? crudo) {
    if (crudo is! Map) {
      return null;
    }
    final role = crudo['role'];
    final content = crudo['content'];
    if (role != 'user' && role != 'assistant') {
      return null;
    }
    if (content is! String || content.trim().isEmpty) {
      return null;
    }
    return ChatMensaje(
      role: role as String,
      content: content,
      outfitData: OutfitData.fromJson(crudo['outfit_data']),
    );
  }
}

/// Prenda real de un outfit sugerido por el chat (contrato TASK-172 §2).
///
/// Solo lleva el ID del armario de la sesión y el rol del catálogo: nunca
/// fotos, URLs ni datos personales.
@immutable
class OutfitDataPrenda {
  const OutfitDataPrenda({required this.garmentId, required this.rol});

  final String garmentId;
  final String rol;

  Map<String, Object?> toJson() => <String, Object?>{
    'garmentId': garmentId,
    'rol': rol,
  };

  static OutfitDataPrenda? fromJson(Object? crudo) {
    if (crudo is! Map) {
      return null;
    }
    final id = crudo['garmentId'];
    final rol = crudo['rol'];
    if (id is! String || id.trim().isEmpty) {
      return null;
    }
    if (rol is! String || rol.trim().isEmpty) {
      return null;
    }
    return OutfitDataPrenda(garmentId: id.trim(), rol: rol.trim());
  }
}

/// Outfit opcional que acompaña a la respuesta del chat.
///
/// Es un dato de presentación: los IDs se resuelven contra el armario cargado
/// y un ID desconocido se descarta en la interfaz, nunca se inventa.
@immutable
class OutfitData {
  const OutfitData({
    required this.titulo,
    this.explicacion,
    required this.prendas,
    this.disponible = true,
  });

  final String titulo;
  final String? explicacion;
  final List<OutfitDataPrenda> prendas;
  final bool disponible;

  Map<String, Object?> toJson() => <String, Object?>{
    'titulo': titulo,
    if (explicacion != null) 'explicacion': explicacion,
    'prendas': <Object?>[for (final prenda in prendas) prenda.toJson()],
    'disponible': disponible,
  };

  /// Tolerante: cualquier campo ausente o inválido usa un valor seguro. Sin
  /// prendas válidas devuelve `null` (no hay tarjeta que dibujar).
  static OutfitData? fromJson(Object? crudo) {
    if (crudo is! Map) {
      return null;
    }
    final crudas = crudo['prendas'];
    if (crudas is! List) {
      return null;
    }
    final prendas = <OutfitDataPrenda>[];
    for (final item in crudas) {
      final prenda = OutfitDataPrenda.fromJson(item);
      if (prenda != null) {
        prendas.add(prenda);
      }
    }
    if (prendas.isEmpty) {
      return null;
    }
    final titulo = crudo['titulo'];
    final explicacion = crudo['explicacion'];
    return OutfitData(
      titulo: titulo is String && titulo.trim().isNotEmpty
          ? titulo.trim()
          : 'Tu look',
      explicacion: explicacion is String && explicacion.trim().isNotEmpty
          ? explicacion.trim()
          : null,
      prendas: List<OutfitDataPrenda>.unmodifiable(prendas),
      disponible: crudo['disponible'] != false,
    );
  }
}

/// Respuesta estructurada del chat: texto para la burbuja y outfit opcional.
@immutable
class ChatRespuesta {
  const ChatRespuesta({required this.message, this.outfitData});

  final String message;
  final OutfitData? outfitData;
}

/// Fallo controlado del chat.
///
/// Nunca contiene URL, token, cuerpo remoto ni detalle técnico: la interfaz
/// solo muestra un aviso breve y honesto.
sealed class ChatException implements Exception {
  const ChatException();

  /// Texto listo para la burbuja de error, en español y sin códigos HTTP.
  String get mensaje;
}

/// No hay sesión vigente (o el servidor la rechazó con 401/403).
class ChatSinSesion extends ChatException {
  const ChatSinSesion();

  @override
  String get mensaje =>
      'Tu sesión no está disponible. Vuelve a iniciar sesión para chatear.';
}

/// Fallo de red o tiempo de espera agotado.
class ChatSinConexion extends ChatException {
  const ChatSinConexion();

  @override
  String get mensaje =>
      'No pudimos conectar con el asistente. Revisa tu conexión e inténtalo '
      'de nuevo.';
}

/// El servicio de IA no está configurado (503 `GROQ_NOT_CONFIGURED`).
class ChatNoConfigurado extends ChatException {
  const ChatNoConfigurado();

  @override
  String get mensaje =>
      'El asistente de estilo no está disponible en este momento.';
}

/// Límite de peticiones excedido (429 `RATE_LIMITED`).
class ChatLimite extends ChatException {
  const ChatLimite();

  @override
  String get mensaje =>
      'Enviaste muchos mensajes seguidos. Espera un momento y vuelve a '
      'intentarlo.';
}

/// El servidor falló o devolvió una respuesta inválida (502/5xx/cuerpo raro).
class ChatErrorServidor extends ChatException {
  const ChatErrorServidor();

  @override
  String get mensaje =>
      'El asistente no pudo responder. Inténtalo de nuevo en un momento.';
}

/// Puerto inyectable del chat: permite probar la pantalla sin red ni sesión.
abstract class ChatPort {
  Future<ChatRespuesta> responder(List<ChatMensaje> mensajes);
}

/// Cliente de `POST /api/v1/chat` (contrato TASK-169 §2–4).
///
/// Envía únicamente el JWT de la sesión vigente y, como máximo, los últimos
/// seis mensajes. La clave de Groq vive solo en el backend: aquí no se lee,
/// no se guarda y no se registra.
class ChatService implements ChatPort {
  ChatService({
    http.Client? client,
    String? baseUrl,
    String? Function()? accessTokenProvider,
    ApiBaseUrlProvider? apiBaseUrlProvider,
  }) : _client = client ?? http.Client(),
       _baseUrlFijo = baseUrl == null
           ? null
           : AppConfig.normalizeBaseUrl(baseUrl),
       _apiBaseUrlProvider = apiBaseUrlProvider ?? ApiConfigService.instance,
       _accessTokenProvider = accessTokenProvider ?? _defaultAccessToken;

  static const String path = '/api/v1/chat';
  static const Duration requestTimeout = Duration(seconds: 20);

  /// Tope del contrato: el cliente nunca envía más de seis mensajes.
  static const int maxMensajesEnviados = 6;

  final http.Client _client;
  final String? _baseUrlFijo;
  final ApiBaseUrlProvider _apiBaseUrlProvider;
  final String? Function() _accessTokenProvider;

  String get baseUrl => _baseUrlFijo ?? _apiBaseUrlProvider.baseUrl;

  static String? _defaultAccessToken() {
    try {
      return Supabase.instance.client.auth.currentSession?.accessToken;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<ChatRespuesta> responder(List<ChatMensaje> mensajes) async {
    if (baseUrl.trim().isEmpty) {
      throw const ChatNoConfigurado();
    }
    final token = _accessTokenProvider();
    if (token == null || token.isEmpty) {
      throw const ChatSinSesion();
    }
    final validos = <ChatMensaje>[
      for (final mensaje in mensajes)
        if (mensaje.content.trim().isNotEmpty) mensaje,
    ];
    if (validos.isEmpty) {
      throw const ChatErrorServidor();
    }
    final ultimos = validos.length > maxMensajesEnviados
        ? validos.sublist(validos.length - maxMensajesEnviados)
        : validos;
    final cuerpo = <String, Object?>{
      'messages': <Object?>[for (final mensaje in ultimos) mensaje.toJson()],
    };

    http.Response respuesta;
    try {
      respuesta = await _client
          .post(
            Uri.parse('$baseUrl$path'),
            headers: <String, String>{
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(cuerpo),
          )
          .timeout(requestTimeout);
    } on TimeoutException {
      throw const ChatSinConexion();
    } on http.ClientException {
      throw const ChatSinConexion();
    }

    final estado = respuesta.statusCode;
    if (estado == 401 || estado == 403) {
      throw const ChatSinSesion();
    }
    if (estado == 429) {
      throw const ChatLimite();
    }
    if (estado == 503) {
      throw const ChatNoConfigurado();
    }
    if (estado == 502 || estado < 200 || estado >= 300) {
      throw const ChatErrorServidor();
    }

    try {
      final decodificado = jsonDecode(respuesta.body);
      final raiz = decodificado is Map ? decodificado : null;
      // `message` es el contrato vigente; `reply` se tolera como alias
      // temporal del cliente anterior (TASK-172 §2).
      final message = _texto(raiz?['message']) ?? _texto(raiz?['reply']);
      if (message == null) {
        throw const FormatException('Sin respuesta');
      }
      return ChatRespuesta(
        message: message,
        // Un `outfit_data` nulo, ausente o inválido no rompe la respuesta.
        outfitData: OutfitData.fromJson(raiz?['outfit_data']),
      );
    } on FormatException {
      throw const ChatErrorServidor();
    }
  }

  static String? _texto(Object? valor) {
    if (valor is! String) {
      return null;
    }
    final texto = valor.trim();
    return texto.isEmpty ? null : texto;
  }
}
