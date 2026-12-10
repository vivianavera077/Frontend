import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:stylemate/features/outfit/data/chat_service.dart';

/// Memoria local del historial del chat, aislada por cuenta (contrato §6).
///
/// Claves lógicas `chat_history`, `chat_last_update` y `chat_retention_days`
/// prefijadas con el `uid` autenticado (`stylemate.chat.<uid>.*`). Nunca guarda
/// avisos de error; el historial es del dispositivo, no de Supabase.
class ChatMemoryService {
  ChatMemoryService({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  /// Retención por defecto cuando no hay un valor válido guardado.
  static const int retencionPorDefecto = 1;

  /// Únicos valores aceptados por la interfaz y el contrato.
  static const List<int> retencionesDisponibles = <int>[1, 3, 7, 15, 30];

  /// Tope de mensajes conservados: se descartan los más antiguos.
  static const int maxMensajes = 100;

  static const String prefijo = 'stylemate.chat';

  final DateTime Function() _clock;

  static String claveHistorial(String uid) => '$prefijo.$uid.chat_history';

  static String claveUltimaActualizacion(String uid) =>
      '$prefijo.$uid.chat_last_update';

  static String claveRetencion(String uid) =>
      '$prefijo.$uid.chat_retention_days';

  Future<SharedPreferences?> _prefs() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      // Sin plugin de almacenamiento (pruebas o previsualización) el chat
      // sigue funcionando solo en memoria.
      return null;
    }
  }

  /// Lee el historial si sigue vigente; si expiró o está corrupto, lo borra.
  ///
  /// Se considera expirado cuando `ahora - chat_last_update` alcanza la
  /// retención configurada (a las 24 h exactas con retención de 1 día ya no se
  /// restaura) y también cuando hay historial sin fecha válida.
  Future<List<ChatMensaje>> cargar(String uid) async {
    if (uid.trim().isEmpty) {
      return const <ChatMensaje>[];
    }
    final prefs = await _prefs();
    if (prefs == null) {
      return const <ChatMensaje>[];
    }
    final crudo = prefs.getString(claveHistorial(uid));
    if (crudo == null || crudo.trim().isEmpty) {
      return const <ChatMensaje>[];
    }
    final fechaCruda = prefs.getString(claveUltimaActualizacion(uid));
    final fecha = fechaCruda == null ? null : DateTime.tryParse(fechaCruda);
    if (fecha == null) {
      await _borrarHistorial(prefs, uid);
      return const <ChatMensaje>[];
    }
    final retencion = _normalizarRetencion(prefs.getInt(claveRetencion(uid)));
    if (_clock().difference(fecha) >= Duration(days: retencion)) {
      await _borrarHistorial(prefs, uid);
      return const <ChatMensaje>[];
    }
    try {
      final decodificado = jsonDecode(crudo);
      if (decodificado is! List) {
        throw const FormatException('Historial no es una lista');
      }
      final mensajes = <ChatMensaje>[];
      for (final item in decodificado) {
        final mensaje = ChatMensaje.fromJson(item);
        if (mensaje != null) {
          mensajes.add(mensaje);
        }
      }
      if (mensajes.isEmpty && decodificado.isNotEmpty) {
        throw const FormatException('Historial sin mensajes válidos');
      }
      return recortar(mensajes);
    } on FormatException {
      // JSON corrupto: se limpia sin romper la pantalla.
      await _borrarHistorial(prefs, uid);
      return const <ChatMensaje>[];
    }
  }

  /// Guarda el historial (máximo [maxMensajes]) y actualiza la fecha.
  Future<void> guardar(String uid, List<ChatMensaje> mensajes) async {
    if (uid.trim().isEmpty) {
      return;
    }
    final prefs = await _prefs();
    if (prefs == null) {
      return;
    }
    final recortados = recortar(mensajes);
    try {
      await prefs.setString(
        claveHistorial(uid),
        jsonEncode(<Object?>[
          for (final mensaje in recortados) mensaje.toMemoryJson(),
        ]),
      );
      await prefs.setString(
        claveUltimaActualizacion(uid),
        _clock().toIso8601String(),
      );
    } catch (_) {
      // Sin almacenamiento local el chat sigue funcionando en memoria.
    }
  }

  Future<int> leerRetencion(String uid) async {
    if (uid.trim().isEmpty) {
      return retencionPorDefecto;
    }
    final prefs = await _prefs();
    if (prefs == null) {
      return retencionPorDefecto;
    }
    return _normalizarRetencion(prefs.getInt(claveRetencion(uid)));
  }

  /// Solo acepta 1, 3, 7, 15 o 30; cualquier otro valor no cambia nada.
  Future<bool> guardarRetencion(String uid, int dias) async {
    if (uid.trim().isEmpty || !retencionesDisponibles.contains(dias)) {
      return false;
    }
    final prefs = await _prefs();
    if (prefs == null) {
      return false;
    }
    try {
      return await prefs.setInt(claveRetencion(uid), dias);
    } catch (_) {
      return false;
    }
  }

  /// Borra historial y fecha, conservando la retención elegida.
  Future<void> borrarHistorial(String uid) async {
    if (uid.trim().isEmpty) {
      return;
    }
    final prefs = await _prefs();
    if (prefs == null) {
      return;
    }
    await _borrarHistorial(prefs, uid);
  }

  /// Conserva solo los últimos [maxMensajes].
  static List<ChatMensaje> recortar(List<ChatMensaje> mensajes) {
    if (mensajes.length <= maxMensajes) {
      return List<ChatMensaje>.unmodifiable(mensajes);
    }
    return List<ChatMensaje>.unmodifiable(
      mensajes.sublist(mensajes.length - maxMensajes),
    );
  }

  static int _normalizarRetencion(int? dias) =>
      dias != null && retencionesDisponibles.contains(dias)
      ? dias
      : retencionPorDefecto;

  Future<void> _borrarHistorial(SharedPreferences prefs, String uid) async {
    try {
      await prefs.remove(claveHistorial(uid));
      await prefs.remove(claveUltimaActualizacion(uid));
    } catch (_) {
      // Nada que borrar si el almacenamiento no está disponible.
    }
  }
}
