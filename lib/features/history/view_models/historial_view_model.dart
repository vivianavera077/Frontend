import 'package:flutter/foundation.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';

/// Estados de P21/P22 con carga, vacío, error y reintento.
enum EstadoCargaHistorial { cargando, listo, vacio, error }

/// Estado del detalle histórico (P21 → detalle).
enum EstadoDetalleHistorial { cargando, listo, error }

/// ViewModel compartido por P21 (historial) y P22 (calendario).
///
/// Guarda, planificar y usar son tres acciones distintas: este VM nunca cambia
/// el `estado` literal del contrato ni inventa cifras. Las miniaturas se
/// resuelven contra el inventario propio de la sesión, igual que P20.
class HistorialViewModel extends ChangeNotifier {
  HistorialViewModel({
    required this.service,
    Map<String, Garment> inventario = const <String, Garment>{},
  }) : _inventario = Map<String, Garment>.unmodifiable(inventario);

  final HistoryService service;

  Map<String, Garment> _inventario;

  /// URLs firmadas resueltas por el adaptador directo. Se prefieren sobre la
  /// instantánea del armario porque se generan al cargar (TTL de una hora).
  Map<String, String> _fotosResueltas = const <String, String>{};

  EstadoCargaHistorial _estado = EstadoCargaHistorial.cargando;
  List<ResumenOutfitHistorial> _outfits = const <ResumenOutfitHistorial>[];
  List<PlanOutfit> _planes = const <PlanOutfit>[];
  String? _mensajeError;
  String? _aviso;
  String? _avisoRepeticion;
  String? _claveConError;
  String? _mensajeErrorAccion;
  final Set<String> _enCurso = <String>{};
  bool _disposed = false;

  EstadoCargaHistorial get estado => _estado;
  List<ResumenOutfitHistorial> get outfits =>
      List<ResumenOutfitHistorial>.unmodifiable(_outfits);
  List<PlanOutfit> get planes => List<PlanOutfit>.unmodifiable(_planes);
  String? get mensajeError => _mensajeError;
  String? get aviso => _aviso;
  String? get avisoRepeticion => _avisoRepeticion;
  String? get claveConError => _claveConError;
  String? get mensajeErrorAccion => _mensajeErrorAccion;

  Map<String, List<EntradaCalendario>> get entradasPorDia =>
      CalendarioHistorial.agrupar(outfits: _outfits, planes: _planes);

  bool enCurso(String clave) => _enCurso.contains(clave);

  String? fotoDe(String garmentId) {
    final resuelta = _fotosResueltas[garmentId];
    if (resuelta != null && resuelta.isNotEmpty) {
      return resuelta;
    }
    return _inventario[garmentId]?.photoUrl;
  }

  String etiquetaDe(String garmentId) {
    final prenda = _inventario[garmentId];
    if (prenda == null) {
      return 'Prenda';
    }
    final nombre = prenda.nombreEtiqueta?.trim() ?? '';
    return nombre.isNotEmpty
        ? nombre
        : GarmentFormState.etiqueta(prenda.categoria.trim().toLowerCase());
  }

  bool sigueDisponible(String garmentId) => _inventario.containsKey(garmentId);

  /// Hasta cuatro miniaturas reales por tarjeta, sin inventar ninguna.
  List<String> miniaturasDe(ResumenOutfitHistorial outfit) {
    final vistas = <String>{};
    for (final id in outfit.miniaturaIds) {
      if (id.trim().isEmpty || !vistas.add(id)) {
        continue;
      }
      if (vistas.length == 4) {
        break;
      }
    }
    return List<String>.unmodifiable(vistas);
  }

  /// Contexto en una sola línea con las mismas etiquetas oficiales de P20.
  String contextoDe(ResumenOutfitHistorial outfit) {
    final ocasionId = outfit.ocasion ?? '';
    final climaId = outfit.clima ?? '';
    final ocasion = GenerationOptions.etiquetaOcasion(ocasionId);
    final clima = GenerationOptions.etiquetaClima(climaId);
    return <String>[
      if (ocasion.isNotEmpty || ocasionId.isNotEmpty)
        'Ocasión: ${ocasion.isEmpty ? ocasionId : ocasion}',
      if (clima.isNotEmpty || climaId.isNotEmpty)
        'Clima: ${clima.isEmpty ? climaId : clima}',
    ].join(' · ');
  }

  void actualizarInventario(Map<String, Garment> inventario) {
    _inventario = Map<String, Garment>.unmodifiable(inventario);
    _emit();
  }

  /// TASK-085: al reanudar la app se vuelven a resolver las miniaturas con el
  /// puerto de Storage. No cambia el estado de carga ni borra avisos.
  Future<void> refrescarFotos() async {
    if (_disposed || _outfits.isEmpty) {
      return;
    }
    try {
      final lista = await service.cargarHistorial();
      if (_disposed) {
        return;
      }
      final fotos = <String, String>{};
      for (final outfit in lista) {
        fotos.addAll(outfit.miniaturaUrls);
      }
      _outfits = lista;
      _fotosResueltas = Map<String, String>.unmodifiable(fotos);
      _emit();
    } catch (_) {
      // Se conserva la instantánea visible; la renovación es mejor esfuerzo.
    }
  }

  void descartarAviso() {
    _aviso = null;
    _emit();
  }

  void descartarAvisoRepeticion() {
    _avisoRepeticion = null;
    _emit();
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

  Future<void> cargar() async {
    _estado = EstadoCargaHistorial.cargando;
    _mensajeError = null;
    _aviso = null;
    _avisoRepeticion = null;
    _claveConError = null;
    _mensajeErrorAccion = null;
    _emit();
    await _cargarDatos(limpiarAvisos: false);
  }

  /// Recarga silenciosa tras una acción: conserva la franja de éxito y el
  /// mensaje de error de esa misma acción para que la usuaria lo lea.
  Future<bool> _cargarDatos({required bool limpiarAvisos}) async {
    if (limpiarAvisos) {
      _aviso = null;
      _claveConError = null;
      _mensajeErrorAccion = null;
    }
    try {
      final lista = await service.cargarHistorial();
      _outfits = lista;
      final fotos = <String, String>{};
      for (final outfit in lista) {
        fotos.addAll(outfit.miniaturaUrls);
      }
      _fotosResueltas = Map<String, String>.unmodifiable(fotos);
      // Un fallo de planes no se convierte en “sin eventos”; se conserva
      // el estado anterior y se informa para reintentar.
      try {
        _planes = await service.cargarPlanes();
        _estado = lista.isEmpty
            ? EstadoCargaHistorial.vacio
            : EstadoCargaHistorial.listo;
        _mensajeError = null;
      } on HistoryServiceException catch (error) {
        _mensajeError = error.message;
        _estado = EstadoCargaHistorial.error;
        return false;
      } catch (_) {
        _mensajeError = HistoryMessages.loadError;
        _estado = EstadoCargaHistorial.error;
        return false;
      }
      _emit();
      return true;
    } on HistoryServiceException catch (error) {
      // Conservar la última instantánea válida ante error de recarga.
      _mensajeError = error.message;
      _estado = EstadoCargaHistorial.error;
    } catch (_) {
      _mensajeError = HistoryMessages.loadError;
      _estado = EstadoCargaHistorial.error;
    }
    _emit();
    return false;
  }

  Future<void> _ejecutar({
    required String clave,
    required Future<String?> Function() accion,
    required String Function() mensajeExito,
    bool actualizaEstadisticas = false,
  }) async {
    if (_disposed || clave.isEmpty || _enCurso.contains(clave)) {
      return;
    }
    _enCurso.add(clave);
    _aviso = null;
    _claveConError = null;
    _mensajeErrorAccion = null;
    _emit();
    try {
      // Un mensaje devuelto por la acción (p. ej. «duplicado») prevalece sobre
      // el éxito por defecto: nunca se anuncia un uso que no se registró.
      final mensajePersonalizado = await accion();
      final recarga = await _cargarDatos(limpiarAvisos: false);
      if (!recarga) {
        _claveConError = clave;
        _mensajeErrorAccion = _mensajeError ?? HistoryMessages.generic;
      } else {
        _aviso = mensajePersonalizado ?? mensajeExito();
      }
      if (actualizaEstadisticas) {
        notificarActualizacionUso();
      }
    } on HistoryServiceException catch (error) {
      _claveConError = clave;
      _mensajeErrorAccion = error.message;
    } catch (_) {
      _claveConError = clave;
      _mensajeErrorAccion = HistoryMessages.generic;
    } finally {
      _enCurso.remove(clave);
      _emit();
    }
  }

  /// RF-603/604: un solo evento por envío. [solicitudId] nace al abrir el
  /// diálogo y se reutiliza en el reintento; el VM bloquea un segundo toque.
  Future<void> registrarUso({
    required String outfitId,
    required String fechaUso,
    required String solicitudId,
    required String hoy,
    String? firmaPrendas,
    List<String> garmentIds = const <String>[],
  }) {
    final clave = 'uso:$solicitudId';
    return _ejecutar(
      clave: clave,
      accion: () async {
        final resultado = await service.marcarComoUsado(
          outfitId: outfitId,
          fechaUso: fechaUso,
          solicitudId: solicitudId,
          hoy: hoy,
          firmaPrendas: firmaPrendas,
          garmentIds: garmentIds,
        );
        return resultado.duplicado ? HistoryMessages.duplicado : null;
      },
      mensajeExito: () =>
          'Uso registrado el ${FechaCivil.legible(fechaUso)}. '
          'Tus estadísticas se actualizaron.',
      actualizaEstadisticas: true,
    );
  }

  /// RF-611: la fecha se corrige sobre el evento confirmado y se avisa del
  /// efecto estadístico antes de enviar (texto en el diálogo de la vista).
  Future<void> corregirUso({
    required String eventoId,
    required String fechaUso,
    required String hoy,
  }) => _ejecutar(
    clave: 'corregir:$eventoId',
    accion: () async {
      await service.corregirFechaUso(
        eventoId: eventoId,
        fechaUso: fechaUso,
        hoy: hoy,
      );
      return null;
    },
    mensajeExito: () =>
        'Fecha corregida al ${FechaCivil.legible(fechaUso)}. '
        'Tus estadísticas se recalcularon.',
    actualizaEstadisticas: true,
  );

  Future<void> deshacerUso(String eventoId) => _ejecutar(
    clave: 'deshacer:$eventoId',
    accion: () async {
      await service.deshacerUso(eventoId);
      return null;
    },
    mensajeExito: () => HistoryMessages.usoDeshecho,
    actualizaEstadisticas: true,
  );

  Future<void> crearPlan({
    required String outfitId,
    required String fecha,
    required String hoy,
    required String solicitudId,
  }) => _ejecutar(
    clave: 'plan:$solicitudId',
    accion: () async {
      final remote = service;
      if (remote is DefaultHistoryService) {
        await remote.crearPlanConSolicitud(
          outfitId: outfitId,
          fecha: fecha,
          hoy: hoy,
          solicitudId: solicitudId,
        );
      } else {
        await remote.crearPlan(outfitId: outfitId, fecha: fecha, hoy: hoy);
      }
      return null;
    },
    mensajeExito: () =>
        'Planificado para el ${FechaCivil.legible(fecha)}. No cuenta como uso.',
  );

  Future<void> moverPlan({
    required String planId,
    required String fecha,
    required String hoy,
    required String solicitudId,
  }) => _ejecutar(
    clave: 'mover:$solicitudId',
    accion: () async {
      await service.moverPlan(planId: planId, fecha: fecha, hoy: hoy);
      return null;
    },
    mensajeExito: () => 'Planificación movida al ${FechaCivil.legible(fecha)}.',
  );

  Future<void> cancelarPlan({
    required String planId,
    required String solicitudId,
  }) => _ejecutar(
    clave: 'cancelar:$solicitudId',
    accion: () async {
      await service.cancelarPlan(planId);
      return null;
    },
    mensajeExito: () => HistoryMessages.planCancelado,
  );

  /// RF-608: franja en línea, nunca modal y nunca previa a confirmar un uso.
  /// Un fallo simplemente no dibuja nada; no bloquea la acción de origen.
  Future<void> verificarRepeticion({
    required String outfitId,
    String firma = '',
  }) async {
    try {
      final info = await service.consultarRepeticion(
        outfitId: outfitId,
        firma: firma,
      );
      if (!info.avisar || info.ultimoUso == null) {
        _avisoRepeticion = null;
      } else {
        _avisoRepeticion =
            'Usaste este outfit el ${FechaCivil.legible(info.ultimoUso)}. '
            'Puedes usarlo de nuevo si quieres.';
      }
    } catch (_) {
      _avisoRepeticion = null;
    }
    _emit();
  }
}

/// VM del detalle histórico: lee la instantánea sin recalcular ni releer el
/// perfil. Expone el mismo trio carga/error/reintento del resto del módulo.
class DetalleHistorialViewModel extends ChangeNotifier {
  DetalleHistorialViewModel({required this.service});

  final HistoryService service;

  EstadoDetalleHistorial _estado = EstadoDetalleHistorial.cargando;
  DetalleHistorial? _detalle;
  String? _mensajeError;
  bool _disposed = false;

  EstadoDetalleHistorial get estado => _estado;
  DetalleHistorial? get detalle => _detalle;
  String? get mensajeError => _mensajeError;

  Future<void> cargar(String outfitId) async {
    _estado = EstadoDetalleHistorial.cargando;
    _mensajeError = null;
    _detalle = null;
    _emit();
    try {
      _detalle = await service.cargarDetalle(outfitId);
      _estado = EstadoDetalleHistorial.listo;
    } on HistoryServiceException catch (error) {
      _mensajeError = error.message;
      _estado = EstadoDetalleHistorial.error;
    } catch (_) {
      _mensajeError = HistoryMessages.detailError;
      _estado = EstadoDetalleHistorial.error;
    }
    _emit();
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
}
