import 'package:flutter/foundation.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/maquillaje.dart';

/// Referencia a una prenda real dentro de un outfit guardado (RF-314).
///
/// Solo viaja el ID real y el rol. Nunca se copia `photo_path`, URL firmada ni
/// ningún dato de la foto: al mostrar el historial se resuelve contra el
/// inventario vigente de la usuaria.
@immutable
class ItemGuardado {
  const ItemGuardado({
    required this.garmentId,
    required this.rol,
    this.id = '',
    this.posicion = 0,
    this.subtipo,
  });

  factory ItemGuardado.fromMap(Map<String, dynamic> map) => ItemGuardado(
    id: (map['id'] as String?) ?? '',
    garmentId: (map['garment_id'] as String?) ?? '',
    rol: (map['rol'] as String?) ?? '',
    // Filas históricas creadas antes de la migración: posición 0 (default BD).
    posicion: map['posicion'] is int ? map['posicion'] as int : 0,
    subtipo: map['subtipo'] is String ? map['subtipo'] as String : null,
  );

  /// `id` solo existe en la fila ya persistida; en un INSERT se genera en la BD.
  final String id;
  final String garmentId;
  final String rol;

  /// RF-404: distingue accesorios del mismo rol. `0` en filas históricas; la
  /// columna `posicion smallint not null default 0` y el constraint
  /// `unique(outfit_id, rol, posicion)` ya están aplicados y verificados.
  final int posicion;
  final String? subtipo;

  /// Payload de `saved_outfit_items`: FK al outfit, FK a la prenda, rol y
  /// posición. Sin `subtipo`: esa columna no forma parte de la migración.
  /// La posición evita que dos accesorios del mismo rol choquen en `0`.
  Map<String, Object?> toInsertMap(String outfitId) => <String, Object?>{
    'outfit_id': outfitId,
    'garment_id': garmentId,
    'rol': rol,
    'posicion': posicion,
  };

  /// Etiqueta legible del rol, sin IDs ni nombres técnicos.
  String get etiquetaRol {
    for (final valor in RolPrenda.values) {
      if (valor.name == rol) {
        return valor.etiqueta;
      }
    }
    return rol;
  }

  int get ordenRol {
    for (final valor in RolPrenda.values) {
      if (valor.name == rol) {
        return valor.orden;
      }
    }
    return 99;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ItemGuardado &&
          other.garmentId == garmentId &&
          other.rol == rol &&
          other.posicion == posicion &&
          other.subtipo == subtipo;

  @override
  int get hashCode => Object.hash(garmentId, rol, posicion, subtipo);
}

/// Fila de `public.saved_outfits` con sus `saved_outfit_items` embebidos.
///
/// Se parsea tal cual llega de PostgREST; los criterios y sugerencias son JSON
/// ya acordado en el contrato TASK-018, sin fotos ni identificadores de cuenta.
@immutable
class SavedOutfit {
  factory SavedOutfit.fromMap(Map<String, dynamic> map) => SavedOutfit(
    id: (map['id'] as String?) ?? '',
    fechaSeleccionada: _texto(map['fecha_seleccionada']),
    criterios: _mapa(map['criterios']),
    sugerencias: _mapa(map['sugerencias']),
    createdAt: _fecha(map['created_at']),
    items: (map['saved_outfit_items'] is List)
        ? (map['saved_outfit_items'] as List)
              .whereType<Map>()
              .map(
                (fila) => ItemGuardado.fromMap(Map<String, dynamic>.from(fila)),
              )
              .toList(growable: false)
        : const <ItemGuardado>[],
  );

  const SavedOutfit({
    required this.id,
    required this.fechaSeleccionada,
    required this.criterios,
    required this.sugerencias,
    required this.createdAt,
    required this.items,
  });

  final String id;
  final String? fechaSeleccionada;
  final Map<String, Object?> criterios;
  final Map<String, Object?> sugerencias;
  final DateTime createdAt;
  final List<ItemGuardado> items;

  /// Orden fijo de lectura (roles principales primero, opcionales al final).
  List<ItemGuardado> get itemsOrdenados {
    final copia = items.toList()
      ..sort((a, b) {
        final porRol = a.ordenRol.compareTo(b.ordenRol);
        return porRol != 0 ? porRol : a.posicion.compareTo(b.posicion);
      });
    return List<ItemGuardado>.unmodifiable(copia);
  }

  String? get ocasion => _texto(criterios['ocasion']);
  String? get clima => _texto(criterios['clima']);
  String? get calzadoSolicitado => _texto(criterios['calzadoSolicitado']);
  String? get estilo => _texto(criterios['estilo']);

  /// TASK-051/RF-507: instantánea histórica de `sugerencias.maquillaje`.
  /// Se parsea tal cual y no se recalcula: cambiar o borrar `tono_piel`
  /// después no altera lo que la usuaria guardó.
  Maquillaje? get maquillaje => Maquillaje.fromJson(sugerencias['maquillaje']);

  /// Preferencia de petición guardada; `false` en filas anteriores a v3.
  bool get incluirMaquillaje => criterios['incluirMaquillaje'] is bool
      ? criterios['incluirMaquillaje'] as bool
      : false;

  static String? _texto(Object? valor) {
    if (valor is! String) {
      return null;
    }
    final texto = valor.trim();
    return texto.isEmpty ? null : texto;
  }

  static Map<String, Object?> _mapa(Object? valor) {
    if (valor is! Map) {
      return const <String, Object>{};
    }
    return Map<String, Object?>.from(valor);
  }

  static DateTime _fecha(Object? valor) => valor is String
      ? DateTime.tryParse(valor)?.toLocal() ??
            DateTime.fromMillisecondsSinceEpoch(0)
      : DateTime.fromMillisecondsSinceEpoch(0);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SavedOutfit &&
          other.id == id &&
          other.fechaSeleccionada == fechaSeleccionada &&
          other.items.length == items.length;

  @override
  int get hashCode => Object.hash(id, fechaSeleccionada, items.length);
}
