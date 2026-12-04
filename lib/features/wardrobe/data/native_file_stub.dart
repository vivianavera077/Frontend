// Stub Web: `dart:io` no existe en el navegador. Esta rama nunca se ejecuta
// porque el servicio usa `uploadBinary` cuando `kIsWeb` es verdadero.
import 'dart:typed_data';

Object nativeFile(String path) =>
    throw UnsupportedError('La subida por ruta de archivo requiere nativo.');

Future<void> writeFileBytes(String path, Uint8List bytes) async =>
    throw UnsupportedError('La escritura por ruta requiere nativo.');

Future<Uint8List> readFileBytes(String path) async =>
    throw UnsupportedError('La lectura por ruta requiere nativo.');
