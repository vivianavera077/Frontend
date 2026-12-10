import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pieza del look de Inicio tal como se persiste.
///
/// Solo viajan el ID real de la prenda, su rol y su posición: nunca fotos,
/// URLs firmadas, rutas de Storage ni datos de la cuenta.
@immutable
class HomeLookCachePiece {
  const HomeLookCachePiece({
    required this.garmentId,
    required this.rol,
    this.posicion = 0,
    this.subtipo,
  });

  final String garmentId;
  final String rol;
  final int posicion;
  final String? subtipo;

  Map<String, Object?> toJson() => <String, Object?>{
    'garmentId': garmentId,
    'rol': rol,
    'posicion': posicion,
    if (subtipo != null) 'subtipo': subtipo,
  };

  static HomeLookCachePiece? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }
    final garmentId = (json['garmentId'] as String? ?? '').trim();
    final rol = (json['rol'] as String? ?? '').trim();
    if (garmentId.isEmpty || rol.isEmpty) {
      return null;
    }
    final posicion = json['posicion'];
    return HomeLookCachePiece(
      garmentId: garmentId,
      rol: rol,
      posicion: posicion is int && posicion >= 0 ? posicion : 0,
      subtipo: json['subtipo'] as String?,
    );
  }
}

/// Look diario guardado para un `uid` concreto y un día civil.
@immutable
class HomeLookCacheEntry {
  const HomeLookCacheEntry({
    required this.uid,
    required this.fecha,
    required this.piezas,
    this.explicacion = '',
    this.clima,
    this.temperatura,
    this.outfitIdGuardado,
  });

  final String uid;

  /// Día civil local en formato `YYYY-MM-DD`.
  final String fecha;
  final List<HomeLookCachePiece> piezas;
  final String explicacion;
  final String? clima;

  /// Temperatura real solo si se consultó el clima; `null` si no hay lectura.
  final double? temperatura;

  /// Outfit ya guardado para este look, para no duplicarlo al planificar.
  final String? outfitIdGuardado;

  bool correspondeA({required String uid, required String fecha}) =>
      this.uid == uid && this.fecha == fecha;

  Map<String, Object?> toJson() => <String, Object?>{
    'uid': uid,
    'fecha': fecha,
    'explicacion': explicacion,
    if (clima != null) 'clima': clima,
    if (temperatura != null) 'temperatura': temperatura,
    if (outfitIdGuardado != null) 'outfitIdGuardado': outfitIdGuardado,
    'piezas': <Object?>[for (final pieza in piezas) pieza.toJson()],
  };

  static HomeLookCacheEntry? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }
    final uid = (json['uid'] as String? ?? '').trim();
    final fecha = (json['fecha'] as String? ?? '').trim();
    final crudas = json['piezas'];
    if (uid.isEmpty || fecha.isEmpty || crudas is! List) {
      return null;
    }
    final piezas = <HomeLookCachePiece>[];
    for (final cruda in crudas) {
      final pieza = HomeLookCachePiece.fromJson(cruda);
      if (pieza == null) {
        return null;
      }
      piezas.add(pieza);
    }
    if (piezas.isEmpty) {
      return null;
    }
    final temperatura = json['temperatura'];
    final guardado = (json['outfitIdGuardado'] as String? ?? '').trim();
    return HomeLookCacheEntry(
      uid: uid,
      fecha: fecha,
      piezas: List<HomeLookCachePiece>.unmodifiable(piezas),
      explicacion: json['explicacion'] as String? ?? '',
      clima: json['clima'] as String?,
      temperatura: temperatura is num ? temperatura.toDouble() : null,
      outfitIdGuardado: guardado.isEmpty ? null : guardado,
    );
  }
}

/// Persistencia local del look diario de Inicio.
///
/// Sigue el patrón de `ProfileCache` y `PendingPhotoStore`: si el
/// almacenamiento local no está disponible degrada sin romper la pantalla
/// (se vuelve a generar el look). Se guarda una entrada por `uid`; la fecha
/// civil decide si sirve o si toca regenerar al día siguiente.
class HomeLookCache {
  const HomeLookCache();

  static const String prefijoClave = 'stylemate.home.look.v1.';

  static String clavePara(String uid) => '$prefijoClave$uid';

  Future<HomeLookCacheEntry?> leer({
    required String uid,
    required String fecha,
  }) async {
    if (uid.isEmpty || fecha.isEmpty) {
      return null;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final crudo = prefs.getString(clavePara(uid));
      if (crudo == null || crudo.isEmpty) {
        return null;
      }
      final entrada = HomeLookCacheEntry.fromJson(jsonDecode(crudo));
      if (entrada == null || !entrada.correspondeA(uid: uid, fecha: fecha)) {
        return null;
      }
      return entrada;
    } catch (_) {
      // Sin almacenamiento local (o dato corrupto) se genera de nuevo.
      return null;
    }
  }

  Future<bool> guardar(HomeLookCacheEntry entrada) async {
    if (entrada.uid.isEmpty) {
      return false;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(
        clavePara(entrada.uid),
        jsonEncode(entrada.toJson()),
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> limpiar(String uid) async {
    if (uid.isEmpty) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(clavePara(uid));
    } catch (_) {
      // Nada que limpiar si no hay almacenamiento local.
    }
  }
}
