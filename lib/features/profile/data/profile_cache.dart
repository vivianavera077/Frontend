import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:stylemate/features/history/models/repeticion_umbral.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';

/// Caché local del último perfil propio.
///
/// Permite mostrar nombre, correo y preferencias al instante al reabrir la app
/// (o sin red) y refrescarlos después. Se guarda un único perfil por dispositivo
/// con su `userId`: nunca se muestra el de otra cuenta iniciada antes.
class ProfileCache {
  const ProfileCache();

  static const String _clave = 'stylemate.profile.cache.v1';

  Future<ProfileData?> leer(String userId) async {
    if (userId.isEmpty) {
      return null;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final crudo = prefs.getString(_clave);
      if (crudo == null) {
        return null;
      }
      final decodificado = jsonDecode(crudo);
      if (decodificado is! Map) {
        return null;
      }
      final json = Map<String, dynamic>.from(decodificado);
      if (json['userId'] != userId) {
        return null;
      }
      List<String> lista(Object? valor) => valor is List
          ? valor.whereType<String>().toList(growable: false)
          : const <String>[];
      return ProfileData(
        userId: userId,
        email: json['email'] as String?,
        nombre: json['nombre'] as String?,
        estilos: lista(json['estilos']),
        colores: lista(json['colores']),
        tono: json['tono'] as String?,
        repeticionUmbralDias: UmbralRepeticion.normalizar(json['umbral']),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> guardar(ProfileData perfil) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _clave,
        jsonEncode(<String, Object?>{
          'userId': perfil.userId,
          'email': perfil.email,
          'nombre': perfil.nombre,
          'estilos': perfil.estilos,
          'colores': perfil.colores,
          'tono': perfil.tono,
          'umbral': perfil.repeticionUmbralDias,
        }),
      );
    } catch (_) {
      // Sin almacenamiento local la app sigue funcionando con la red.
    }
  }
}
