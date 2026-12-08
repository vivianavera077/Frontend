import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/models/wardrobe_filter_state.dart';

/// Borrador persistente de una foto ya subida que todavía no es prenda.
///
/// TASK-141: sobrevive entre sesiones para poder continuar el registro o
/// descartarlo de forma efectiva desde Mi armario.
@immutable
class PendingPhoto {
  const PendingPhoto({
    required this.storagePath,
    required this.signedUrl,
    this.localPath = '',
  });

  final String storagePath;
  final String signedUrl;
  final String localPath;

  Map<String, Object?> toJson() => <String, Object?>{
    'storagePath': storagePath,
    'signedUrl': signedUrl,
    'localPath': localPath,
  };

  static PendingPhoto? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }
    final storagePath = (json['storagePath'] as String? ?? '').trim();
    if (storagePath.isEmpty) {
      return null;
    }
    return PendingPhoto(
      storagePath: storagePath,
      signedUrl: json['signedUrl'] as String? ?? '',
      localPath: json['localPath'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PendingPhoto &&
      other.storagePath == storagePath &&
      other.signedUrl == signedUrl &&
      other.localPath == localPath;

  @override
  int get hashCode => Object.hash(storagePath, signedUrl, localPath);
}

/// Persistencia local de los borradores de foto pendientes.
///
/// Sigue el patrón de `ProfileCache`: si el almacenamiento local no está
/// disponible degrada sin romper la app; [remove] informa si el descarte
/// quedó realmente persistido.
class PendingPhotoStore {
  const PendingPhotoStore();

  static const String clave = 'stylemate.fotos_pendientes.v1';

  Future<List<PendingPhoto>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final crudo = prefs.getString(clave);
      if (crudo == null || crudo.isEmpty) {
        return const <PendingPhoto>[];
      }
      final lista = jsonDecode(crudo);
      if (lista is! List) {
        return const <PendingPhoto>[];
      }
      final fotos = <PendingPhoto>[];
      for (final item in lista) {
        final foto = PendingPhoto.fromJson(item);
        if (foto != null) {
          fotos.add(foto);
        }
      }
      return fotos;
    } catch (_) {
      return const <PendingPhoto>[];
    }
  }

  Future<bool> save(List<PendingPhoto> fotos) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(
        clave,
        jsonEncode(<Object?>[for (final foto in fotos) foto.toJson()]),
      );
    } catch (_) {
      return false;
    }
  }

  Future<bool> add(PendingPhoto foto) async {
    final fotos = await load();
    return save(<PendingPhoto>[
      for (final existente in fotos)
        if (existente.storagePath != foto.storagePath) existente,
      foto,
    ]);
  }

  /// Quita el borrador de la lista persistida. `true` si el descarte quedó
  /// guardado y no reaparecerá al reabrir la app.
  Future<bool> remove(String storagePath) async {
    final fotos = await load();
    return save(<PendingPhoto>[
      for (final foto in fotos)
        if (foto.storagePath != storagePath) foto,
    ]);
  }
}

/// Estados del armario (P11, RF-201): carga, listo, vacío y error con reintento.
enum WardrobeStatus { loading, ready, empty, error }

/// RF-216 — grupos mínimos que debe cubrir un armario para vestirse.
///
/// Se calculan sobre prendas propias, activas y disponibles. Un vestido cubre a
/// la vez «parte superior» y «parte inferior»; por eso el segundo grupo admite
/// también `vestidos`. Los IDs se comprueban contra el catálogo aprobado
/// [GarmentFormState.categorias]; no se inventan categorías nuevas.
const Set<String> _esencialSuperior = <String>{'blusas-tops'};
const Set<String> _esencialInferior = <String>{
  'pantalones',
  'faldas',
  'shorts',
  'vestidos',
};

/// Devuelve las etiquetas de los grupos esenciales ausentes, en orden estable.
/// Función pura: no consulta red, sesión ni tablas; solo recibe la lista ya
/// cargada por `listMine` (que ya filtra por usuaria).
List<String> calcularEsencialesFaltantes(List<Garment> garments) {
  final catalogo = GarmentFormState.categorias.toSet();
  final presentes = garments
      .where((garment) => garment.activa && garment.estaDisponible)
      .map((garment) => garment.categoria.trim().toLowerCase())
      .where(catalogo.contains)
      .toSet();

  final faltantes = <String>[];
  if (_esencialSuperior.every((id) => !presentes.contains(id))) {
    faltantes.add('parte superior');
  }
  if (_esencialInferior.every((id) => !presentes.contains(id))) {
    faltantes.add('parte inferior o vestido');
  }
  if (!presentes.contains(GarmentFormState.categoriaCalzado)) {
    faltantes.add('calzado');
  }
  return List<String>.unmodifiable(faltantes);
}

/// Mensaje compacto para P11: enumera lo que falta sin generar outfits ni
/// mostrar un error técnico. Si nada falta, devuelve un texto neutro.
String mensajeEsenciales(List<String> faltantes) => faltantes.isEmpty
    ? 'Tu armario cubre lo esencial.'
    : 'Te faltan: ${faltantes.join(', ')}.';

/// ViewModel del armario propio.
///
/// El UID se toma de la sesión autenticada y se pasa al servicio inyectado;
/// nunca se acepta un identificador externo como fuente de autorización.
class WardrobeViewModel extends ChangeNotifier {
  WardrobeViewModel({required this.garmentService, required this.uid});

  final GarmentService garmentService;
  final String uid;

  WardrobeStatus _status = WardrobeStatus.loading;
  List<Garment> _garments = const <Garment>[];
  String? _errorMessage;
  bool _disposed = false;

  /// TASK-016 (corrección): una mutación real (alta, edición, baja, favorita o
  /// disponibilidad) deja el inventario marcado como desactualizado. El flag
  /// no notifica: se consume con [load] o [reloadIfInvalid], de modo que
  /// cambiar de pestaña sin cambios no lanza consultas ni regenera URLs.
  bool _invalido = false;

  /// True cuando otra pantalla que comparte esta instancia ya pidió la carga
  /// inicial. Evita dos `listMine` al montar simultáneamente P11 y P18 dentro
  /// del `IndexedStack` del shell.
  bool _cargaSolicitada = false;

  /// RF-213/214: criterios en memoria sobre la lista ya cargada. Nunca
  /// reemplazan [_garments]: al limpiar se restaura la lista sin recargar.
  String _query = '';
  WardrobeFilterState _filters = const WardrobeFilterState();

  WardrobeStatus get status => _status;
  List<Garment> get garments => List<Garment>.unmodifiable(_garments);
  String? get errorMessage => _errorMessage;

  /// El inventario cambió desde la última carga: debe recargarse al volver a
  /// la pestaña que lo consume (P18/P19).
  bool get invalido => _invalido;

  /// Ya se solicitó `listMine` al menos una vez en esta instancia.
  bool get cargaSolicitada => _cargaSolicitada;

  String get query => _query;
  WardrobeFilterState get filters => _filters;

  /// Vista derivada: conserva los `Garment` originales (mismo `photoUrl`
  /// firmado) y aplica búsqueda OR por nombre/categoría y filtros OR intra-
  /// dimensión / AND entre dimensiones.
  List<Garment> get visibleGarments {
    final query = _query.toLowerCase().trim();
    final hasQuery = query.isNotEmpty;
    final hasFilters = _filters.isActive;
    if (!hasQuery && !hasFilters) {
      return List<Garment>.unmodifiable(_garments);
    }
    final results = _garments
        .where((garment) {
          if (hasQuery) {
            final nombre = (garment.nombreEtiqueta ?? '').toLowerCase().trim();
            final categoria = garment.categoria.toLowerCase().trim();
            if (!nombre.contains(query) && !categoria.contains(query)) {
              return false;
            }
          }
          if (hasFilters &&
              !_filters.matches(
                categoria: garment.categoria,
                color: garment.color,
                colorDominante: garment.colorDominante,
                estilo: garment.estilo,
                estilos: garment.estilosIds,
                clima: garment.clima,
                ocasiones: garment.ocasiones,
                esFavorita: garment.esFavorita,
                estadoDisponibilidad: garment.disponibilidad,
                subcategoria: garment.subcategoria,
              )) {
            return false;
          }
          return true;
        })
        .toList(growable: false);
    return List<Garment>.unmodifiable(results);
  }

  /// Estado derivado «sin resultados»: hay armario cargado, pero los criterios
  /// actuales no dejan ninguna prenda visible.
  bool get hasNoResults => visibleGarments.isEmpty && _garments.isNotEmpty;

  bool get hasActiveCriteria => _query.trim().isNotEmpty || _filters.isActive;

  /// RF-216: grupos esenciales ausentes calculados sobre el inventario propio
  /// (no sobre la vista filtrada) y solo con prendas activas y disponibles.
  List<String> get missingEssentials => calcularEsencialesFaltantes(_garments);

  /// Mensaje listo para el banner compacto de P11; nunca es un error técnico.
  String get essentialsMessage => mensajeEsenciales(missingEssentials);

  /// RF-220: contadores independientes sobre la vista visible (inventario
  /// filtrado). No sustituyen al cálculo de esenciales: ese ya acepta faldas y
  /// shorts como alternativa de «parte inferior».
  int conteoCategoria(String categoriaId) {
    final id = categoriaId.trim().toLowerCase();
    return visibleGarments
        .where((garment) => garment.categoria.trim().toLowerCase() == id)
        .length;
  }

  int get conteoFaldas => conteoCategoria('faldas');

  int get conteoShorts => conteoCategoria('shorts');

  void setQuery(String value) {
    if (_query == value) {
      return;
    }
    _query = value;
    _emit();
  }

  void setFilters(WardrobeFilterState filters) {
    _filters = filters;
    _emit();
  }

  void toggleFilter(String dimension, String value) {
    _filters = _filters.toggle(dimension, value);
    _emit();
  }

  /// Solo restaura los filtros; el texto de búsqueda se limpia aparte.
  void clearFilters() {
    _filters = _filters.clear();
    _emit();
  }

  /// Acción única del estado «sin resultados»: texto y filtros a cero.
  void clearSearchAndFilters() {
    final changed = _query.isNotEmpty || _filters.isActive;
    _query = '';
    _filters = _filters.clear();
    if (changed) {
      _emit();
    }
  }

  void _emit() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// RF-212: refleja la respuesta autoritativa del toggle sin recargar toda la
  /// lista (y sin perder el estado local del corazón).
  void replaceGarment(Garment updated) {
    final index = _garments.indexWhere((item) => item.id == updated.id);
    if (index < 0) {
      return;
    }
    final next = List<Garment>.from(_garments);
    next[index] = updated;
    _garments = List<Garment>.unmodifiable(next);
    _emit();
  }

  /// Marca el inventario como sucio tras una mutación confirmada. No emite:
  /// la recarga se decide al volver a la pestaña, no en cada reconstrucción.
  void markInvalido() {
    _invalido = true;
  }

  /// TASK-085: regenera las URLs firmadas de la instantánea actual cuando la
  /// app vuelve del fondo o la usuaria regresa a una pestaña. No consulta
  /// `garments` de nuevo, no altera filtros ni cambia el estado de carga.
  Future<void> refrescarFotos() async {
    if (_disposed || uid.isEmpty || _garments.isEmpty) {
      return;
    }
    try {
      final frescas = await garmentService.refreshPhotoUrls(
        uid: uid,
        garments: _garments,
      );
      if (_disposed) {
        return;
      }
      _garments = List<Garment>.unmodifiable(frescas);
      _emit();
    } catch (_) {
      // Una renovación fallida no destruye la instantánea ni cambia el estado.
    }
  }

  /// Recarga solo cuando hubo una mutación real. Devuelve `true` si se emitió
  /// la consulta; cambiar de pestaña sin cambios no llama a `listMine`.
  Future<bool> reloadIfInvalid() async {
    if (!_invalido) {
      return false;
    }
    await load();
    return true;
  }

  Future<void> load() async {
    _invalido = false;
    _cargaSolicitada = true;
    // Se conserva la instantánea previa: `listMine` puede regenerar URLs
    // firmadas y las prendas que no cambiaron deben mantener la suya.
    final previos = _garments;
    _status = WardrobeStatus.loading;
    _errorMessage = null;
    _garments = const <Garment>[];
    _emit();

    if (uid.isEmpty) {
      _status = WardrobeStatus.error;
      _errorMessage = WardrobeMessages.noSession;
      _emit();
      return;
    }

    try {
      final rows = await garmentService.listMine(uid);
      _garments = _conservarFotosPrevias(previos, rows);
      _status = _garments.isEmpty ? WardrobeStatus.empty : WardrobeStatus.ready;
    } on GarmentServiceException catch (error) {
      _errorMessage = error.message;
      _status = WardrobeStatus.error;
    } catch (_) {
      _errorMessage = WardrobeMessages.loadError;
      _status = WardrobeStatus.error;
    }
    _emit();
  }

  /// TASK-016: reutiliza la URL firmada anterior cuando el ID y la foto son
  /// los mismos. Una foto nueva sí toma la URL del servicio; los metadatos
  /// siempre se leen de la fila fresca para no perder una edición.
  static List<Garment> _conservarFotosPrevias(
    List<Garment> previos,
    List<Garment> rows,
  ) {
    if (previos.isEmpty) {
      return List<Garment>.unmodifiable(rows);
    }
    final porId = <String, Garment>{
      for (final prenda in previos) prenda.id: prenda,
    };
    final resultado = <Garment>[];
    for (final fila in rows) {
      final previo = porId[fila.id];
      final urlPrevia = previo?.photoUrl;
      if (previo != null &&
          previo.photoPath == fila.photoPath &&
          urlPrevia != null &&
          urlPrevia.isNotEmpty &&
          urlPrevia != fila.photoUrl) {
        resultado.add(fila.copyWith(photoUrl: urlPrevia));
      } else {
        resultado.add(fila);
      }
    }
    return List<Garment>.unmodifiable(resultado);
  }
}
