import 'package:flutter/foundation.dart';

/// Producto de maquillaje propio (AMM-01…04, contrato v7 TASK-088).
///
/// Fila de `public.makeup_products` tal como la expone la API `/api/v1/makeup/
/// products`. Es inmutable: `fotoPath` es la ruta privada de Storage y nunca se
/// muestra; [fotoUrl] es la URL firmada resuelta en Flutter con el SDK.
/// `user_id` no forma parte del modelo de presentación: el backend lo deriva
/// del JWT verificado.
@immutable
class MakeupProduct {
  factory MakeupProduct({
    required String id,
    required String nombre,
    required String categoria,
    String? color,
    String? colorHex,
    String? acabado,
    String disponibilidad = disponible,
    String fotoPath = '',
    List<String> tonos = const <String>[],
    bool activa = true,
    String? fotoUrl,
  }) => MakeupProduct._(
    id: id.trim(),
    nombre: nombre.trim(),
    categoria: categoria.trim().toLowerCase(),
    color: _texto(color),
    colorHex: _hex(colorHex),
    acabado: _texto(acabado),
    disponibilidad: canonicalDisponibilidad(disponibilidad),
    fotoPath: fotoPath.trim(),
    tonos: List<String>.unmodifiable(tonos),
    activa: activa,
    fotoUrl: fotoUrl,
  );

  const MakeupProduct._({
    required this.id,
    required this.nombre,
    required this.categoria,
    required this.color,
    required this.colorHex,
    required this.acabado,
    required this.disponibilidad,
    required this.fotoPath,
    required this.tonos,
    required this.activa,
    required this.fotoUrl,
  });

  /// Catálogo cerrado del contrato: la categoría se elige, nunca se inventa.
  static const List<String> categorias = <String>[
    'labial',
    'sombras',
    'rubor',
    'delineador',
    'mascara',
    'iluminador',
    'base',
    'otro',
  ];

  static const String disponible = 'disponible';
  static const String noDisponible = 'no_disponible';
  static const Set<String> disponibilidades = <String>{
    disponible,
    noDisponible,
  };

  /// RF/AMM: tope de tonos de paleta por producto.
  static const int maxTonos = 24;
  static const int limiteNombre = 80;
  static const int limiteTexto = 120;

  final String id;
  final String nombre;
  final String categoria;
  final String? color;
  final String? colorHex;
  final String? acabado;

  /// Estado de uso, independiente de la baja lógica [activa].
  final String disponibilidad;
  final String fotoPath;
  final List<String> tonos;
  final bool activa;

  /// URL firmada de caducidad corta; nunca se persistente en el producto.
  final String? fotoUrl;

  bool get estaDisponible => disponibilidad == disponible;

  String get categoriaEtiqueta {
    switch (categoria) {
      case 'labial':
        return 'Labial';
      case 'sombras':
        return 'Sombras';
      case 'rubor':
        return 'Rubor';
      case 'delineador':
        return 'Delineador';
      case 'mascara':
        return 'Máscara';
      case 'iluminador':
        return 'Iluminador';
      case 'base':
        return 'Base';
      default:
        return 'Otro';
    }
  }

  String get disponibilidadEtiqueta =>
      estaDisponible ? 'Disponible' : 'No disponible';

  /// Etiqueta corta de tono para P19; sin inventar tonos si no los hay.
  String? get tonoPrincipal => tonos.isEmpty ? null : tonos.first;

  static String? _texto(Object? valor) {
    if (valor is! String) {
      return null;
    }
    final texto = valor.trim();
    if (texto.isEmpty || texto.length > limiteTexto) {
      return null;
    }
    return texto;
  }

  static String? _hex(Object? valor) {
    final texto = _texto(valor);
    if (texto == null || !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(texto)) {
      return null;
    }
    return texto.toUpperCase();
  }

  /// Normaliza el estado con reserva segura: un valor desconocido nunca se
  /// interpreta como «disponible» (RF de disponibilidad).
  static String canonicalDisponibilidad(Object? valor) {
    final texto = valor is String ? valor.trim().toLowerCase() : '';
    return disponibilidades.contains(texto) ? texto : noDisponible;
  }

  /// Parseo TOTAL: una fila inesperada se descarta sin lanzar, para que un
  /// producto corrupto no impida listar el resto del inventario.
  static MakeupProduct? fromJson(Object? decoded) {
    final mapa = decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    if (mapa == null) {
      return null;
    }
    final id = _texto(mapa['id']);
    final nombre = _texto(mapa['nombre']);
    final categoria = _texto(mapa['categoria'])?.toLowerCase();
    if (id == null || nombre == null || nombre.length > limiteNombre) {
      return null;
    }
    if (categoria == null || !categorias.contains(categoria)) {
      return null;
    }
    final hexCrudo = mapa['color_hex'] ?? mapa['colorHex'];
    // Un valor histórico inválido no oculta el producto ni se reescribe:
    // se expone sin muestra resuelta. La edición exige una muestra válida.
    final hex = _hex(hexCrudo);
    final fotoPath = _texto(mapa['foto_path']) ?? _texto(mapa['fotoPath']);
    final fotoUrl = _texto(mapa['fotoUrl']);
    final tonosCrudos = mapa['tonos'];
    if (tonosCrudos is List && tonosCrudos.length > maxTonos) {
      return null;
    }
    final tonos = <String>[];
    if (tonosCrudos is List) {
      for (final entrada in tonosCrudos) {
        final tono = _texto(entrada);
        if (tono == null || tono.length > limiteNombre) {
          return null;
        }
        tonos.add(tono);
      }
    }
    final activaCruda = mapa['activa'];
    if (activaCruda != null && activaCruda is! bool) {
      return null;
    }
    return MakeupProduct(
      id: id,
      nombre: nombre,
      categoria: categoria,
      color: _texto(mapa['color']),
      colorHex: hex,
      acabado: _texto(mapa['acabado']),
      disponibilidad: canonicalDisponibilidad(mapa['disponibilidad']),
      fotoPath: fotoPath ?? '',
      tonos: tonos,
      activa: activaCruda ?? true,
      fotoUrl: fotoUrl,
    );
  }

  /// Payload de alta: Sin `id`, sin `user_id` y sin URL firmada. La API recibe
  /// la ruta ya subida al bucket privado `makeup-photos`.
  Map<String, Object?> toInsertMap({required String fotoPath}) =>
      <String, Object?>{
        'categoria': categoria,
        'nombre': nombre,
        'color': color,
        'color_hex': colorHex,
        'acabado': acabado,
        'disponibilidad': disponibilidad,
        'foto_path': fotoPath.trim().isEmpty ? this.fotoPath : fotoPath.trim(),
        'tonos': tonos,
        'activa': activa,
      };

  /// Solo los campos editables, para PATCH. Nunca incluye `user_id`, `id`,
  /// `foto_path` (la foto se sustituye aparte) ni URLs.
  Map<String, Object?> toUpdateMap({String? nuevaFotoPath}) =>
      <String, Object?>{
        'categoria': categoria,
        'nombre': nombre,
        'color': color,
        'color_hex': colorHex,
        'acabado': acabado,
        'disponibilidad': disponibilidad,
        if (nuevaFotoPath != null && nuevaFotoPath.isNotEmpty)
          'foto_path': nuevaFotoPath,
        'tonos': tonos,
        'activa': activa,
      };

  MakeupProduct copyWith({
    String? nombre,
    String? categoria,
    Object? color = _sinValor,
    Object? colorHex = _sinValor,
    Object? acabado = _sinValor,
    String? disponibilidad,
    String? fotoPath,
    List<String>? tonos,
    bool? activa,
    Object? fotoUrl = _sinValor,
  }) {
    return MakeupProduct(
      id: id,
      nombre: nombre ?? this.nombre,
      categoria: categoria ?? this.categoria,
      color: identical(color, _sinValor) ? this.color : color as String?,
      colorHex: identical(colorHex, _sinValor)
          ? this.colorHex
          : colorHex as String?,
      acabado: identical(acabado, _sinValor)
          ? this.acabado
          : acabado as String?,
      disponibilidad: disponibilidad ?? this.disponibilidad,
      fotoPath: fotoPath ?? this.fotoPath,
      tonos: tonos ?? this.tonos,
      activa: activa ?? this.activa,
      fotoUrl: identical(fotoUrl, _sinValor)
          ? this.fotoUrl
          : fotoUrl as String?,
    );
  }

  static const Object _sinValor = Object();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MakeupProduct &&
          other.id == id &&
          other.nombre == nombre &&
          other.categoria == categoria &&
          other.color == color &&
          other.colorHex == colorHex &&
          other.acabado == acabado &&
          other.disponibilidad == disponibilidad &&
          other.fotoPath == fotoPath &&
          other.activa == activa &&
          _mismosTonos(other.tonos);

  bool _mismosTonos(List<String> otros) {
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
    acabado,
    disponibilidad,
    fotoPath,
    activa,
    Object.hashAll(tonos),
  );
}
