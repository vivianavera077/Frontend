import 'package:flutter/foundation.dart';
import 'package:stylemate/features/outfit/engine/consejo_maquillaje.dart'
    as consejo;
import 'package:stylemate/features/outfit/models/maquillaje.dart';

/// Roles que puede cubrir una prenda dentro de una propuesta (RF-308).
///
/// El orden de declaración es el orden fijo de lectura en P19: primero las
/// piezas obligatorias y después las opcionales. Ningún valor es texto libre.
enum RolPrenda {
  superior,
  inferior,
  vestido,
  calzado,
  chaqueta,
  accesorio,
  cartera,
}

extension RolPrendaExtension on RolPrenda {
  /// Única forma visible del rol: sin IDs ni terminología técnica.
  String get etiqueta => switch (this) {
    RolPrenda.superior => 'Superior',
    RolPrenda.inferior => 'Inferior',
    RolPrenda.vestido => 'Vestido',
    RolPrenda.calzado => 'Calzado',
    RolPrenda.chaqueta => 'Chaqueta',
    RolPrenda.accesorio => 'Accesorio',
    RolPrenda.cartera => 'Cartera',
  };

  int get orden => switch (this) {
    RolPrenda.superior => 0,
    RolPrenda.inferior => 1,
    RolPrenda.vestido => 2,
    RolPrenda.calzado => 3,
    RolPrenda.chaqueta => 4,
    RolPrenda.accesorio => 5,
    RolPrenda.cartera => 6,
  };
}

/// Pieza real de una propuesta, con su posición dentro del rol (RF-404).
///
/// Los roles principales siguen monovaluados; solo `accesorio` puede repetirse
/// con subtipos distintos. [posicion] distingue esas piezas sin duplicar IDs y
/// [subtipo] conserva la subcategoría real de la prenda del armario.
@immutable
class ItemPropuesta {
  const ItemPropuesta({
    required this.rol,
    required this.garmentId,
    this.subtipo,
    this.posicion = 0,
  });

  final RolPrenda rol;
  final String garmentId;
  final String? subtipo;
  final int posicion;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ItemPropuesta &&
          other.rol == rol &&
          other.garmentId == garmentId &&
          other.subtipo == subtipo &&
          other.posicion == posicion;

  @override
  int get hashCode => Object.hash(rol, garmentId, subtipo, posicion);

  @override
  String toString() =>
      'ItemPropuesta(${rol.name}, $garmentId, $subtipo, $posicion)';
}

/// Orden fijo de lectura: rol y, dentro del rol, posición.
List<ItemPropuesta> _ordenItems(Iterable<ItemPropuesta> items) {
  final copia = items.toList()
    ..sort((a, b) {
      final porRol = a.rol.orden.compareTo(b.rol.orden);
      if (porRol != 0) {
        return porRol;
      }
      final porPosicion = a.posicion.compareTo(b.posicion);
      if (porPosicion != 0) {
        return porPosicion;
      }
      return a.garmentId.compareTo(b.garmentId);
    });
  return List<ItemPropuesta>.unmodifiable(copia);
}

/// Vista de compatibilidad: un ID por rol, el de la posición 0.
List<ItemPropuesta> _itemsDesdeRoles(Map<RolPrenda, String> roles) =>
    _ordenItems([
      for (final entrada in roles.entries)
        ItemPropuesta(rol: entrada.key, garmentId: entrada.value),
    ]);

/// Criterios que realmente se usaron para generar la propuesta.
///
/// Solo viajan los IDs ya elegidos en el asistente. La UI decide si los
/// muestra como etiquetas legibles; nunca se exponen como dato técnico.
@immutable
class CriteriosOutfit {
  const CriteriosOutfit({
    this.ocasion,
    this.clima,
    this.calzadoSolicitado,
    this.estilo,
  });

  final String? ocasion;
  final String? clima;
  final String? calzadoSolicitado;
  final String? estilo;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CriteriosOutfit &&
          other.ocasion == ocasion &&
          other.clima == clima &&
          other.calzadoSolicitado == calzadoSolicitado &&
          other.estilo == estilo;

  @override
  int get hashCode => Object.hash(ocasion, clima, calzadoSolicitado, estilo);
}

/// Resultado legible de comparar las etiquetas de clima de las prendas con el
/// clima elegido. No sustituye a la puntuación: solo la explica.
enum CompatibilidadClima { compatible, neutra, incompatible, mixta }

extension CompatibilidadClimaExtension on CompatibilidadClima {
  String get etiqueta => switch (this) {
    CompatibilidadClima.compatible => 'Compatible',
    CompatibilidadClima.neutra => 'Neutra',
    CompatibilidadClima.incompatible => 'Incompatible',
    CompatibilidadClima.mixta => 'Mixta',
  };
}

/// Una propuesta completa, construida solo con IDs reales del armario.
///
/// No guarda fotos ni URLs: P19 resuelve la foto desde el `Garment` original
/// usando el ID de cada rol. `id` identifica la repetición (semilla + versión
/// de reglas + índice) y no debe mostrarse en la interfaz.
@immutable
class OutfitProposal {
  factory OutfitProposal({
    required String id,
    required Map<RolPrenda, String> roles,
    required String? fechaCivil,
    required CriteriosOutfit criterios,
    required int versionReglas,
    required int semilla,
    required int puntaje,
    required String explicacion,
    required CompatibilidadClima compatibilidadClima,

    /// Todos los IDs reales, con subtipo y posición. Opcional: quien no lo
    /// envía conserva el contrato v1 de un ID por rol (RF-404).
    List<ItemPropuesta>? items,

    /// TASK-051/M5: instantánea del maquillaje devuelto por el agente. Ausente
    /// en las propuestas del motor determinista (contratos v1/v2 intactos).
    Maquillaje? maquillaje,
  }) => OutfitProposal._(
    id: id,
    roles: Map<RolPrenda, String>.unmodifiable(roles),
    fechaCivil: fechaCivil,
    criterios: criterios,
    versionReglas: versionReglas,
    semilla: semilla,
    puntaje: puntaje,
    explicacion: explicacion,
    compatibilidadClima: compatibilidadClima,
    items: items == null || items.isEmpty
        ? _itemsDesdeRoles(roles)
        : _ordenItems(items),
    maquillaje: maquillaje,
  );

  const OutfitProposal._({
    required this.id,
    required this.roles,
    required this.fechaCivil,
    required this.criterios,
    required this.versionReglas,
    required this.semilla,
    required this.puntaje,
    required this.explicacion,
    required this.compatibilidadClima,
    required this.items,
    required this.maquillaje,
  });

  final String id;

  /// Vista de compatibilidad con el contrato v1: el primer ID de cada rol.
  /// Las piezas adicionales viven solo en [items].
  final Map<RolPrenda, String> roles;
  final String? fechaCivil;
  final CriteriosOutfit criterios;
  final int versionReglas;
  final int semilla;
  final int puntaje;
  final String explicacion;
  final CompatibilidadClima compatibilidadClima;

  /// TASK-051/M5: recomendación del agente, congelada al recibirla. No se
  /// recalcula con preferencias posteriores (RF-507).
  final Maquillaje? maquillaje;

  /// Getter de regresión (RF-312): usa el consejo de la instantánea cuando
  /// existe y, si no, la función pura histórica. Ninguna de las dos bloquea
  /// el outfit. Conserva la firma y el contrato v1/v2 de guardado.
  String get consejoMaquillaje {
    final consejoDelAgente = maquillaje?.consejo;
    if (consejoDelAgente != null && consejoDelAgente.trim().isNotEmpty) {
      return consejoDelAgente;
    }
    return consejo.consejoMaquillaje(criterios.ocasion, criterios.clima);
  }

  /// Copia que solo sustituye la instantánea de maquillaje. El centinela
  /// permite limpiarla explícitamente sin confundir `null` con «no tocar».
  static const Object _sinMaquillaje = Object();

  OutfitProposal copyWith({Object? maquillaje = _sinMaquillaje}) =>
      OutfitProposal(
        id: id,
        roles: roles,
        fechaCivil: fechaCivil,
        criterios: criterios,
        versionReglas: versionReglas,
        semilla: semilla,
        puntaje: puntaje,
        explicacion: explicacion,
        compatibilidadClima: compatibilidadClima,
        items: items,
        maquillaje: identical(maquillaje, _sinMaquillaje)
            ? this.maquillaje
            : maquillaje as Maquillaje?,
      );

  /// Todas las piezas reales, en el orden fijo acordado para P19.
  ///
  /// [roles] se conserva para el código heredado; esta lista es la fuente de
  /// verdad cuando un rol (accesorio) tiene más de una pieza.
  final List<ItemPropuesta> items;

  /// Roles presentes, en el orden fijo acordado para P19.
  List<RolPrenda> get rolesOrdenados {
    final presentes = roles.keys.toList()
      ..sort((a, b) => a.orden.compareTo(b.orden));
    return List<RolPrenda>.unmodifiable(presentes);
  }

  /// Piezas de un rol, en posición ascendente (vacío si el rol no aparece).
  List<ItemPropuesta> itemsDeRol(RolPrenda rol) =>
      List<ItemPropuesta>.unmodifiable(
        items.where((item) => item.rol == rol).toList(growable: false),
      );

  /// Ítems del rol en una posición concreta; `null` si no existe.
  ItemPropuesta? itemEn(RolPrenda rol, int posicion) {
    for (final item in items) {
      if (item.rol == rol && item.posicion == posicion) {
        return item;
      }
    }
    return null;
  }

  /// RF-404: solo `accesorio` puede tener varias piezas.
  bool get tieneComplementosMultiples =>
      items.where((item) => item.rol == RolPrenda.accesorio).length > 1;

  /// Todos los IDs de la propuesta, sin repetir y en orden de lectura.
  List<String> get todosLosIds => List<String>.unmodifiable(
    items.map((item) => item.garmentId).toList(growable: false),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OutfitProposal &&
          other.id == id &&
          other.puntaje == puntaje &&
          other.explicacion == explicacion &&
          other.consejoMaquillaje == consejoMaquillaje &&
          _mismosItems(other.items);

  bool _mismosItems(List<ItemPropuesta> otros) {
    if (otros.length != items.length) {
      return false;
    }
    for (var i = 0; i < items.length; i++) {
      if (otros[i] != items[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    puntaje,
    explicacion,
    consejoMaquillaje,
    Object.hashAll(items),
  );
}
