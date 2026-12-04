import 'package:flutter/foundation.dart';

/// Límites del contrato v3 (`docs/contratos/TASK-048-M5-MAQUILLAJE.md`).
///
/// El modelo es solo de presentación/persistencia: no conoce el perfil, no lee
/// `tono_piel` y nunca viaja a un servicio biométrico ni a una cámara.
const int _limiteNombre = 60;
const int _limiteTexto = 280;
const int _maxLabiales = 4;
const int _maxSombras = 5;
final RegExp _hexRRGGBB = RegExp(r'^#[0-9A-Fa-f]{6}$');
const Set<String> _looksPermitidos = <String>{'natural', 'elegante', 'noche'};

Map<String, dynamic>? _mapa(Object? valor) {
  if (valor is Map<String, dynamic>) {
    return valor;
  }
  if (valor is Map) {
    return valor.map<String, dynamic>(
      (clave, item) => MapEntry<String, dynamic>(clave.toString(), item),
    );
  }
  return null;
}

/// Texto recortado y no vacío; `null` si falta, está vacío o excede el límite.
String? _texto(Object? valor, int limite) {
  if (valor is! String) {
    return null;
  }
  final texto = valor.trim();
  if (texto.isEmpty || texto.length > limite) {
    return null;
  }
  return texto;
}

List? _lista(Object? valor, {required int minimo, required int maximo}) {
  if (valor is! List || valor.length < minimo || valor.length > maximo) {
    return null;
  }
  return valor;
}

@immutable
class LookMaquillaje {
  const LookMaquillaje({
    required this.id,
    required this.nombre,
    required this.explicacion,
  });

  final String id;
  final String nombre;
  final String explicacion;

  static LookMaquillaje? _de(Object? valor) {
    final mapa = _mapa(valor);
    if (mapa == null) {
      return null;
    }
    final id = _texto(mapa['id'], _limiteNombre)?.toLowerCase();
    final nombre = _texto(mapa['nombre'], _limiteNombre);
    final explicacion = _texto(mapa['explicacion'], _limiteTexto);
    if (id == null ||
        !_looksPermitidos.contains(id) ||
        nombre == null ||
        explicacion == null) {
      return null;
    }
    return LookMaquillaje(id: id, nombre: nombre, explicacion: explicacion);
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'nombre': nombre,
    'explicacion': explicacion,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LookMaquillaje &&
          other.id == id &&
          other.nombre == nombre &&
          other.explicacion == explicacion;

  @override
  int get hashCode => Object.hash(id, nombre, explicacion);
}

/// Familia de labial: color representativo, no producto ni marca.
@immutable
class MuestraLabial {
  const MuestraLabial({
    required this.nombre,
    required this.color,
    this.explicacion,
  });

  final String nombre;
  final String color;
  final String? explicacion;

  static MuestraLabial? _de(Object? valor) {
    final mapa = _mapa(valor);
    if (mapa == null) {
      return null;
    }
    final nombre = _texto(mapa['nombre'], _limiteNombre);
    final color = _texto(mapa['color'], 7);
    if (nombre == null || color == null || !_hexRRGGBB.hasMatch(color)) {
      return null;
    }
    return MuestraLabial(
      nombre: nombre,
      color: color,
      explicacion: _texto(mapa['explicacion'], _limiteTexto),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'nombre': nombre,
    'color': color,
    if (explicacion != null) 'explicacion': explicacion,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MuestraLabial &&
          other.nombre == nombre &&
          other.color == color &&
          other.explicacion == explicacion;

  @override
  int get hashCode => Object.hash(nombre, color, explicacion);
}

/// Familia de sombra: nombre legible y muestra cromática accesible.
@immutable
class MuestraSombra {
  const MuestraSombra({required this.nombre, required this.color});

  final String nombre;
  final String color;

  static MuestraSombra? _de(Object? valor) {
    final mapa = _mapa(valor);
    if (mapa == null) {
      return null;
    }
    final nombre = _texto(mapa['nombre'], _limiteNombre);
    final color = _texto(mapa['color'], 7);
    if (nombre == null || color == null || !_hexRRGGBB.hasMatch(color)) {
      return null;
    }
    return MuestraSombra(nombre: nombre, color: color);
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'nombre': nombre,
    'color': color,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MuestraSombra && other.nombre == nombre && other.color == color;

  @override
  int get hashCode => Object.hash(nombre, color);
}

/// Producto propio citado por el agente dentro de `maquillaje.productos`
/// (contrato v7, TASK-088). No es una copia de la fila: solo los campos
/// acordados para la instantánea. `fotoPath` nunca se muestra; la UI resuelve
/// una URL firmada con el SDK y [fotoUrl] solo vive en memoria.
@immutable
class ProductoMaquillajeRecomendado {
  const ProductoMaquillajeRecomendado({
    required this.id,
    required this.nombre,
    required this.categoria,
    this.color,
    this.colorHex,
    this.tonos = const <String>[],
    this.fotoPath = '',
    this.fotoUrl,
  });

  final String id;
  final String nombre;
  final String categoria;
  final String? color;
  final String? colorHex;
  final List<String> tonos;
  final String fotoPath;
  final String? fotoUrl;

  String? get tonoPrincipal => tonos.isEmpty ? null : tonos.first;

  static ProductoMaquillajeRecomendado? _de(Object? valor) {
    final mapa = _mapa(valor);
    if (mapa == null) {
      return null;
    }
    final id = _texto(mapa['id'], _limiteNombre);
    final nombre = _texto(mapa['nombre'], _limiteNombre);
    final categoria = _texto(mapa['categoria'], _limiteNombre);
    if (id == null || nombre == null || categoria == null) {
      return null;
    }
    final crudos = mapa['tonos'];
    final tonos = <String>[];
    if (crudos is List) {
      for (final entrada in crudos.take(24)) {
        final tono = _texto(entrada, _limiteNombre);
        if (tono == null) {
          return null;
        }
        tonos.add(tono);
      }
    }
    final hexCrudo =
        _texto(mapa['color_hex'], 7) ?? _texto(mapa['colorHex'], 7);
    final hex = hexCrudo == null
        ? null
        : (_hexRRGGBB.hasMatch(hexCrudo) ? hexCrudo.toUpperCase() : null);
    if (hexCrudo != null && hex == null) {
      return null;
    }
    final ruta =
        _texto(mapa['fotoPath'], _limiteTexto) ??
        _texto(mapa['foto_path'], _limiteTexto);
    return ProductoMaquillajeRecomendado(
      id: id,
      nombre: nombre,
      categoria: categoria,
      color: _texto(mapa['color'], _limiteNombre),
      colorHex: hex,
      tonos: List<String>.unmodifiable(tonos),
      fotoPath: ruta ?? '',
      fotoUrl: _texto(mapa['fotoUrl'], _limiteTexto),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'nombre': nombre,
    'categoria': categoria,
    if (color != null) 'color': color,
    if (colorHex != null) 'color_hex': colorHex,
    'tonos': tonos,
    'fotoPath': fotoPath,
  };

  ProductoMaquillajeRecomendado copiarConFoto(String? url) =>
      ProductoMaquillajeRecomendado(
        id: id,
        nombre: nombre,
        categoria: categoria,
        color: color,
        colorHex: colorHex,
        tonos: tonos,
        fotoPath: fotoPath,
        fotoUrl: url,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProductoMaquillajeRecomendado &&
          other.id == id &&
          other.nombre == nombre &&
          other.categoria == categoria &&
          other.color == color &&
          other.colorHex == colorHex &&
          other.fotoPath == fotoPath &&
          other.fotoUrl == fotoUrl &&
          _mismos(other.tonos);

  bool _mismos(List<String> otros) {
    if (otros.length != tonos.length) {
      return false;
    }
    for (var i = 0; i < tonos.length; i++) {
      if (otros[i] != tonos[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    nombre,
    categoria,
    color,
    colorHex,
    fotoPath,
    fotoUrl,
    Object.hashAll(tonos),
  );
}

/// Recomendación opcional de maquillaje devuelta por `data.maquillaje`.
///
/// [fromJson] es TOTAL: ante ausencia, tipo inesperado, hexadecimal inválido,
/// nombre vacío, lista vacía/demasiado larga o texto excesivo devuelve `null`
/// sin lanzar. La recomendación nunca bloquea el outfit ni registra uso.
/// A partir del contrato v7 admite aditivamente `origen` y `productos`.
@immutable
class Maquillaje {
  factory Maquillaje({
    required LookMaquillaje look,
    required List<MuestraLabial> labiales,
    required List<MuestraSombra> sombras,
    String? consejo,
    bool general = false,
    int? reglasVersion,
    String? origen,
    List<ProductoMaquillajeRecomendado> productos =
        const <ProductoMaquillajeRecomendado>[],
  }) => Maquillaje._(
    look: look,
    labiales: List<MuestraLabial>.unmodifiable(labiales),
    sombras: List<MuestraSombra>.unmodifiable(sombras),
    consejo: consejo,
    general: general,
    reglasVersion: reglasVersion,
    origen: origen,
    productos: List<ProductoMaquillajeRecomendado>.unmodifiable(productos),
  );

  const Maquillaje._({
    required this.look,
    required this.labiales,
    required this.sombras,
    required this.consejo,
    required this.general,
    required this.reglasVersion,
    required this.origen,
    required this.productos,
  });

  final LookMaquillaje look;
  final List<MuestraLabial> labiales;
  final List<MuestraSombra> sombras;
  final String? consejo;
  final bool general;
  final int? reglasVersion;

  /// Contrato v7: `'propios'` cuando el agente recomendó entre productos
  /// reales de la usuaria; `'general'` para la guía cromática. `null` en
  /// instantáneas v3 anteriores al campo.
  final String? origen;

  /// Productos propios citados en la recomendación. Nunca se inventan.
  final List<ProductoMaquillajeRecomendado> productos;

  bool get esPropios => origen == 'propios' && productos.isNotEmpty;

  /// Las instantáneas v3 sin `origen` se tratan como guía general cuando
  /// además venían marcadas con `general: true`.
  bool get esGeneral => origen == 'general' || (origen == null && general);

  /// Copia que sustituye SOLO los productos por sus URL firmadas en memoria.
  /// No altera la instantánea persistida ni vuelve a consultar al agente.
  Maquillaje conFotos(Map<String, String> urls) => Maquillaje(
    look: look,
    labiales: labiales,
    sombras: sombras,
    consejo: consejo,
    general: general,
    reglasVersion: reglasVersion,
    origen: origen,
    productos: [
      for (final producto in productos)
        producto.copiarConFoto(urls[producto.fotoPath]),
    ],
  );

  static Maquillaje? fromJson(Object? decoded) {
    final mapa = _mapa(decoded);
    if (mapa == null) {
      return null;
    }
    final look = LookMaquillaje._de(mapa['look']);
    final labialesCrudos = _lista(
      mapa['labiales'],
      minimo: 1,
      maximo: _maxLabiales,
    );
    final sombrasCrudas = _lista(
      mapa['sombras'],
      minimo: 1,
      maximo: _maxSombras,
    );
    if (look == null || labialesCrudos == null || sombrasCrudas == null) {
      return null;
    }

    final labiales = <MuestraLabial>[];
    for (final entrada in labialesCrudos) {
      final muestra = MuestraLabial._de(entrada);
      if (muestra == null) {
        return null;
      }
      labiales.add(muestra);
    }
    final sombras = <MuestraSombra>[];
    for (final entrada in sombrasCrudas) {
      final muestra = MuestraSombra._de(entrada);
      if (muestra == null) {
        return null;
      }
      sombras.add(muestra);
    }

    final consejoCrudo = mapa['consejo'];
    String? consejo;
    if (consejoCrudo != null) {
      consejo = _texto(consejoCrudo, _limiteTexto);
      if (consejo == null) {
        return null;
      }
    }
    final generalCrudo = mapa['general'];
    if (generalCrudo != null && generalCrudo is! bool) {
      return null;
    }
    final reglasCrudas = mapa['reglas_version'];
    if (reglasCrudas != null && reglasCrudas is! int) {
      return null;
    }
    // v7: campos aditivos. Un valor inesperado se degrada a ausente/vacío en
    // lugar de descartar una recomendación v3 válida.
    final origenCrudo = mapa['origen'];
    String? origen;
    if (origenCrudo is String &&
        <String>{
          'propios',
          'general',
        }.contains(origenCrudo.trim().toLowerCase())) {
      origen = origenCrudo.trim().toLowerCase();
    }
    final productos = <ProductoMaquillajeRecomendado>[];
    final productosCrudos = mapa['productos'];
    if (productosCrudos is List) {
      for (final entrada in productosCrudos.take(12)) {
        final producto = ProductoMaquillajeRecomendado._de(entrada);
        if (producto != null) {
          productos.add(producto);
        }
      }
    }
    return Maquillaje(
      look: look,
      labiales: labiales,
      sombras: sombras,
      consejo: consejo,
      general: generalCrudo ?? false,
      reglasVersion: reglasCrudas as int?,
      origen: origen,
      productos: productos,
    );
  }

  /// Instantánea en `sugerencias.maquillaje`. Las claves v3 se escriben
  /// siempre; las v7 solo cuando existen, para no alterar históricos previos.
  Map<String, Object?> toJson() => <String, Object?>{
    'look': look.toJson(),
    'labiales': <Map<String, Object?>>[
      for (final muestra in labiales) muestra.toJson(),
    ],
    'sombras': <Map<String, Object?>>[
      for (final muestra in sombras) muestra.toJson(),
    ],
    if (consejo != null) 'consejo': consejo,
    'general': general,
    if (reglasVersion != null) 'reglas_version': reglasVersion,
    if (origen != null) 'origen': origen,
    if (productos.isNotEmpty)
      'productos': <Map<String, Object?>>[
        for (final producto in productos) producto.toJson(),
      ],
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Maquillaje &&
          other.look == look &&
          other.consejo == consejo &&
          other.general == general &&
          other.reglasVersion == reglasVersion &&
          other.origen == origen &&
          _mismosProductos(other.productos) &&
          _mismasLabiales(other.labiales) &&
          _mismasSombras(other.sombras);

  bool _mismosProductos(List<ProductoMaquillajeRecomendado> otros) {
    if (otros.length != productos.length) {
      return false;
    }
    for (var i = 0; i < productos.length; i++) {
      if (otros[i] != productos[i]) {
        return false;
      }
    }
    return true;
  }

  bool _mismasLabiales(List<MuestraLabial> otras) {
    if (otras.length != labiales.length) {
      return false;
    }
    for (var i = 0; i < labiales.length; i++) {
      if (otras[i] != labiales[i]) {
        return false;
      }
    }
    return true;
  }

  bool _mismasSombras(List<MuestraSombra> otras) {
    if (otras.length != sombras.length) {
      return false;
    }
    for (var i = 0; i < sombras.length; i++) {
      if (otras[i] != sombras[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    look,
    Object.hashAll(labiales),
    Object.hashAll(sombras),
    consejo,
    general,
    reglasVersion,
    origen,
    Object.hashAll(productos),
  );
}
