import 'dart:io';
import 'dart:typed_data';

/// Construye el `dart:io.File` que exige `StorageFileApi.upload` en nativo.
File nativeFile(String path) => File(path);

/// Sobrescribe la copia temporal del picker con los bytes comprimidos para
/// que la subida por ruta de archivo use la imagen ya normalizada (RF-204).
Future<void> writeFileBytes(String path, Uint8List bytes) =>
    File(path).writeAsBytes(bytes);

/// Lee una copia de los bytes de la foto ya comprimida para analizar el color.
/// Solo lectura: la detección nunca reescribe ni reemplaza la foto original.
Future<Uint8List> readFileBytes(String path) => File(path).readAsBytes();
