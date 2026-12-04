import 'dart:typed_data';

import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';

/// Fila mínima y propia de `public.garments` (RF-201, TASK-007).
///
/// Es inmutable y no expone `user_id` como dato de presentación: el servidor
/// ya Filtra por `auth.uid()` mediante RLS. [photoUrl] es una URL firmada de
/// caducidad corta, nunca una URL pública permanente.
class Garment {
  const Garment({
    required this.id,
    required this.photoPath,
    required this.categoria,
    this.color,
    this.estilo,
    this.marca,
    this.esFavorita = false,
    required this.createdAt,
    this.photoUrl,
    this.nombreEtiqueta,
    this.subcategoria,
    this.clima,
    this.ocasiones = const <String>[],
    this.colorDominante,
    this.activa = true,
    this.disponibilidad = Disponibilidad.disponible,
  });

  final String id;
  final String photoPath;
  final String categoria;
  final String? color;
  final String? estilo;
  final String? marca;
  final bool esFavorita;
  final DateTime createdAt;
  final String? photoUrl;

  // RF-207/208/209 — metadatos incorporados por la migración de TASK-009.
  final String? nombreEtiqueta;
  final String? subcategoria;
  final String? clima;
  final List<String> ocasiones;
  final String? colorDominante;

  /// RF-211: baja lógica. `false` oculta la prenda del armario activo y de
  /// recomendaciones futuras sin borrar la fila ni sus referencias históricas.
  /// El valor por defecto conserva compatibilidad con filas/fakes que aún no
  /// incluyen la columna migrada.
  final bool activa;

  /// RF-217: estado de uso de la prenda. No cambia su visibilidad en el
  /// inventario; solo la excluye del cálculo de esenciales (RF-216) y de
  /// recomendaciones futuras. El valor por defecto conserva compatibilidad con
  /// filas/fakes que aún no incluyen la columna migrada.
  final String disponibilidad;

  static const String tableName = 'garments';
  static const String storageBucket = 'garment-photos';
  static const List<String> columns = <String>[
    'id',
    'photo_path',
    'categoria',
    'color',
    'estilo',
    'marca',
    'es_favorita',
    'created_at',
    'nombre_etiqueta',
    'subcategoria',
    'clima',
    'ocasiones',
    'color_dominante',
    'activa',
    'disponibilidad',
  ];

  static String? _text(Object? value) {
    if (value is! String) {
      return null;
    }
    final text = value.trim();
    return text.isEmpty ? null : text;
  }

  static List<String> _stringList(Object? value) {
    if (value is! List) {
      return const <String>[];
    }
    return value
        .whereType<String>()
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }

  /// Decodifica una fila de PostgREST. Los valores opcionales nulos no se
  /// inventan; la fecha se interpreta como UTC y se convierte a local para
  /// mostrarla en la interfaz.
  factory Garment.fromMap(Map<String, dynamic> map, {String? photoUrl}) {
    final rawDate = map['created_at'];
    final createdAt = rawDate is String
        ? DateTime.tryParse(rawDate)?.toLocal() ??
              DateTime.fromMillisecondsSinceEpoch(0)
        : DateTime.fromMillisecondsSinceEpoch(0);
    return Garment(
      id: _text(map['id']) ?? '',
      photoPath: _text(map['photo_path']) ?? '',
      categoria: _text(map['categoria']) ?? 'Sin categoría',
      color: _text(map['color']),
      estilo: _text(map['estilo']),
      marca: _text(map['marca']),
      esFavorita: map['es_favorita'] == true,
      createdAt: createdAt,
      photoUrl: photoUrl,
      nombreEtiqueta: _text(map['nombre_etiqueta']),
      subcategoria: _text(map['subcategoria']),
      clima: _text(map['clima']),
      ocasiones: _stringList(map['ocasiones']),
      colorDominante: _text(map['color_dominante']),
      activa: map['activa'] != false,
      disponibilidad: Disponibilidad.desdeMapa(map['disponibilidad']),
    );
  }

  /// Copia inmutable con sustitución explícita de campos. Los nulos se usan
  /// como centinela para poder limpiar un campo opcional (`colorId`, foto…).
  Garment copyWith({
    String? id,
    String? photoPath,
    String? categoria,
    Object? color = _sentinel,
    Object? estilo = _sentinel,
    Object? marca = _sentinel,
    bool? esFavorita,
    DateTime? createdAt,
    Object? photoUrl = _sentinel,
    Object? nombreEtiqueta = _sentinel,
    Object? subcategoria = _sentinel,
    Object? clima = _sentinel,
    List<String>? ocasiones,
    Object? colorDominante = _sentinel,
    bool? activa,
    String? disponibilidad,
  }) {
    String? nullable(Object? value, String? previous) =>
        identical(value, _sentinel) ? previous : value as String?;
    return Garment(
      id: id ?? this.id,
      photoPath: photoPath ?? this.photoPath,
      categoria: categoria ?? this.categoria,
      color: nullable(color, this.color),
      estilo: nullable(estilo, this.estilo),
      marca: nullable(marca, this.marca),
      esFavorita: esFavorita ?? this.esFavorita,
      createdAt: createdAt ?? this.createdAt,
      photoUrl: nullable(photoUrl, this.photoUrl),
      nombreEtiqueta: nullable(nombreEtiqueta, this.nombreEtiqueta),
      subcategoria: nullable(subcategoria, this.subcategoria),
      clima: nullable(clima, this.clima),
      ocasiones: ocasiones ?? this.ocasiones,
      colorDominante: nullable(colorDominante, this.colorDominante),
      activa: activa ?? this.activa,
      disponibilidad:
          Disponibilidad.normalizar(disponibilidad) ?? this.disponibilidad,
    );
  }

  static const Object _sentinel = Object();

  /// Etiqueta corta para la tarjeta: categoría · color · estilo.
  String get subtitle {
    final parts = <String>[categoria];
    final colorLabel = color;
    if (colorLabel != null) {
      parts.add(colorLabel);
    }
    final estiloLabel = estilo;
    if (estiloLabel != null) {
      parts.add(estiloLabel);
    }
    return parts.join(' · ');
  }

  /// RF-217/216: atajo legible para la interfaz y para el filtro de esenciales.
  bool get estaDisponible => Disponibilidad.esDisponible(disponibilidad);

  /// Etiqueta legible del estado, con reserva segura para valores desconocidos.
  String get disponibilidadEtiqueta => Disponibilidad.etiqueta(disponibilidad);

  /// TASK-044: `estilo` puede guardar varios IDs separados por coma sin
  /// migración. La lectura nunca descarta valores históricos desconocidos en
  /// la fila; aquí solo se exponen los IDs válidos del catálogo único.
  List<String> get estilosIds =>
      estilo
          ?.split(',')
          .map((valor) => valor.trim())
          .where((valor) => valor.isNotEmpty)
          .toList(growable: false) ??
      const <String>[];

  /// El estampado vive en `subcategoria` únicamente para categorías base.
  String? get patron {
    if (categoria == 'calzado' ||
        categoria == 'accesorios' ||
        categoria == 'carteras') {
      return null;
    }
    return subcategoria;
  }
}

/// Resultado de preparar una foto: queda lista para el formulario de prenda;
/// guardar el registro completo es un paso posterior fuera de este lote.
class PreparedPhoto {
  const PreparedPhoto({
    required this.localPath,
    required this.storagePath,
    required this.signedUrl,
    this.bytes,
  });

  final String localPath;
  final String storagePath;
  final String signedUrl;

  /// Bytes ya validados y comprimidos, cuando están disponibles (Web). En
  /// Android la subida se hace por ruta de archivo y este valor puede ser nulo.
  final Uint8List? bytes;

  String get extension {
    final dot = storagePath.lastIndexOf('.');
    return dot >= 0 ? storagePath.substring(dot + 1).toLowerCase() : '';
  }
}

/// Error normalizado del servicio de prendas, con mensaje para la interfaz.
class GarmentServiceException implements Exception {
  const GarmentServiceException(this.message);

  final String message;

  @override
  String toString() => 'GarmentServiceException: $message';
}

/// Mensajes centralizados en español (textos acordados en P11/P12/P13).
abstract final class WardrobeMessages {
  static const String loadError =
      'No pudimos cargar tus prendas. Revisa tu conexión e inténtalo de nuevo.';
  static const String noSession =
      'No hay una sesión activa. Vuelve a iniciar sesión.';
  static const String unavailable =
      'La conexión con Supabase todavía no está lista.';
  static const String uploadError =
      'No pudimos subir la foto. Revisa tu conexión e inténtalo de nuevo.';
  // Causas concretas de Storage: explican el motivo y la acción de la usuaria.
  static const String uploadForbidden =
      'No tienes permiso para guardar la foto en tu cuenta. Vuelve a iniciar '
      'sesión e inténtalo de nuevo.';
  static const String uploadStorageMissing =
      'No pudimos encontrar el espacio donde se guardan las fotos. '
      'Inténtalo de nuevo en unos minutos.';
  static const String uploadConflict =
      'Ya se guardó una foto con ese nombre. Inténtalo de nuevo.';
  static const String uploadTooLarge =
      'La imagen supera el tamaño permitido (10 MB). Elige una foto JPG o PNG '
      'más pequeña.';
  static const String uploadServer =
      'El servicio de fotos no está disponible ahora. Inténtalo de nuevo en '
      'unos minutos.';
  static const String uploadNetwork =
      'Sin conexión: no pudimos subir la foto. Revisa tu conexión e inténtalo '
      'de nuevo.';
  static const String uploadWebBytesMissing =
      'En el navegador no pudimos leer la imagen. Vuelve a elegir la foto '
      'desde cámara o galería e inténtalo de nuevo.';
  static const String cameraDenied =
      'No pudimos acceder a la cámara. Solo pedimos acceso cuando decides '
      'abrirla. Puedes cancelar o elegir una foto de la galería sin cerrar la app.';
  static const String galleryDenied =
      'No pudimos acceder a tus fotos. Puedes cancelar o usar la cámara sin '
      'cerrar la app.';
  static const String unsupportedImage =
      'No pudimos usar esa imagen. El archivo elegido no es una imagen '
      'compatible o está dañado. Selecciona una foto JPG o PNG.';
  static const String imageTooBig =
      'La imagen es demasiado grande. El límite es 10 MB; elige una foto '
      'JPG o PNG más pequeña.';
  static const String favoriteLabel = 'Marcar como favorita';

  // RF-210/211/212 — mensajes de edición, baja lógica y favorita (P16/P17).
  static const String missingId =
      'No pudimos identificar la prenda. Vuelve a cargar tu armario.';
  static const String editError =
      'No pudimos guardar los cambios. Tu prenda sigue igual. Inténtalo de '
      'nuevo.';
  static const String favoriteError =
      'No pudimos actualizar la favorita. Inténtalo de nuevo.';
  static const String deactivateError =
      'No pudimos dar de baja la prenda. Tus datos siguen intactos.';
  // RF-217 — disponibilidad (P11/P15).
  static const String disponibilidadError =
      'No pudimos actualizar la disponibilidad. Tu prenda sigue igual. '
      'Inténtalo de nuevo.';
  static const String disponibilidadInvalida =
      'Elige un estado de disponibilidad válido.';
  static const String forbidden =
      'No tienes permiso para realizar esta acción en tu cuenta. Vuelve a '
      'iniciar sesión e inténtalo de nuevo.';
  static const String operationNetwork =
      'Sin conexión: no pudimos completar la acción. Revisa tu conexión e '
      'inténtalo de nuevo.';
  static const String operationServer =
      'El servicio no está disponible ahora. Inténtalo de nuevo en unos '
      'minutos.';
  static const String deactivateSuccess =
      'Prenda dada de baja. Ya no aparece en tu armario ni en recomendaciones.';
  static const String editSuccess =
      'Cambios guardados. La misma prenda se actualizó; no se creó una copia.';

  // RF-204/205/206 — validación, compresión y registro (P14).
  static const String compressionError =
      'No pudimos preparar la foto para registrar la prenda. Inténtalo de '
      'nuevo.';
  static const String categoryRequired =
      'Elige una categoría para poder guardar la prenda.';
  static const String registerMissingPhoto =
      'Falta la foto de la prenda. Vuelve a elegir una foto pendiente.';
  static const String registerError =
      'No pudimos registrar la prenda. La foto y el registro no quedaron '
      'vinculados, por eso aún no aparece en tu armario. Revisa tu conexión e '
      'inténtalo de nuevo.';
  static const String registerForbidden =
      'No tienes permiso para registrar la prenda en tu cuenta. Vuelve a '
      'iniciar sesión e inténtalo de nuevo.';
  static const String registerNetwork =
      'Sin conexión: no pudimos registrar la prenda. Revisa tu conexión e '
      'inténtalo de nuevo.';
  static const String registerServer =
      'El servicio no está disponible ahora. Inténtalo de nuevo en unos '
      'minutos.';
  static const String rollbackError =
      'No pudimos limpiar la foto que se subió en este intento. Tu prenda '
      'tampoco quedó registrada.';
  static const String registerSuccess =
      'Prenda registrada. La foto y el registro quedaron vinculados; ya '
      'aparece en tu armario.';
  static const String manualCategoryNotice =
      'La eliges tú; sin detección automática.';

  // TASK-044: se retiraron todos los textos del flujo de sugerencia,
  // confirmación y corrección automática de color. La selección es manual;
  // el endpoint backend permanece intacto por decisión de ORQ.

  // Colores personalizados (TASK-009 FE): mensajes breves bajo el campo.
  static const String customColorEmpty = 'Escribe un color para usarlo.';
  static const String customColorTooLong = 'Máximo 40 caracteres.';
  static const String customColorInvalid =
      'Usa letras; no solo números o símbolos.';
  static const String customColorTooShort = 'Escribe al menos 2 letras.';
}
