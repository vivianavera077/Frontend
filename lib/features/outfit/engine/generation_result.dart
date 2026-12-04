import 'package:flutter/foundation.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';

/// Por qué el motor devolvió (o no) propuestas (RF-216 / RF-307 / RF-309).
///
/// `insuficiente`: faltan categorías obligatorias en el armario.
/// `sinCoincidencias`: hay prendas suficientes, pero ninguna combinación
/// respeta la selección (por ejemplo, el tipo de calzado pedido no existe).
/// `listo`: hay al menos una propuesta completa.
enum EstadoGeneracion { listo, insuficiente, sinCoincidencias }

/// Salida del motor. Nunca contiene URLs, IDs de cuenta ni datos de otra
/// usuaria: solo propuestas y un texto breve para la interfaz.
@immutable
class GenerationResult {
  factory GenerationResult({
    required List<OutfitProposal> outfits,
    required EstadoGeneracion estado,
    List<String> faltantes = const <String>[],
    String explicacion = '',
  }) => GenerationResult._(
    outfits: List<OutfitProposal>.unmodifiable(outfits),
    estado: estado,
    faltantes: List<String>.unmodifiable(faltantes),
    explicacion: explicacion,
  );

  const GenerationResult._({
    required this.outfits,
    required this.estado,
    required this.faltantes,
    required this.explicacion,
  });

  final List<OutfitProposal> outfits;
  final EstadoGeneracion estado;
  final List<String> faltantes;
  final String explicacion;

  bool get estaListo => estado == EstadoGeneracion.listo;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GenerationResult &&
          other.estado == estado &&
          other.explicacion == explicacion &&
          _mismasListas(other.faltantes, faltantes) &&
          _mismosOutfits(other.outfits, outfits);

  bool _mismasListas(List<String> a, List<String> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }

  bool _mismosOutfits(List<OutfitProposal> a, List<OutfitProposal> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(estado, explicacion, Object.hashAll(outfits));
}
