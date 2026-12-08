import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

/// Guarda la foto de perfil elegida por la usuaria en el propio dispositivo.
///
/// No hay columna ni bucket de perfil en el backend: la foto es una preferencia
/// local, por usuario, que nunca se mezcla entre cuentas. Se guarda como bytes
/// ya comprimidos (el selector de fotos los comprime antes).
class ProfilePhotoStore {
  const ProfilePhotoStore();

  static const String _clave = 'stylemate.profile.photo.v1';

  Future<Uint8List?> leer(String userId) async {
    if (userId.isEmpty) {
      return null;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final crudo = prefs.getString(_clave);
      if (crudo == null) {
        return null;
      }
      final json = jsonDecode(crudo);
      if (json is! Map || json['userId'] != userId) {
        return null;
      }
      final datos = json['bytes'];
      if (datos is! String) {
        return null;
      }
      return base64Decode(datos);
    } catch (_) {
      return null;
    }
  }

  /// Lee la foto elegida y recuerda sus bytes para esta cuenta.
  Future<Uint8List?> guardarDesde(String userId, String origen) async {
    if (userId.isEmpty || origen.isEmpty) {
      return null;
    }
    try {
      final bytes = await File(origen).readAsBytes();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _clave,
        jsonEncode(<String, Object?>{
          'userId': userId,
          'bytes': base64Encode(bytes),
        }),
      );
      return bytes;
    } catch (_) {
      return null;
    }
  }

  Future<void> limpiar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_clave);
    } catch (_) {
      // Sin almacenamiento local no hay nada que limpiar.
    }
  }
}
