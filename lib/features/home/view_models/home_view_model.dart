import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/home/data/home_look_cache.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

/// Reloj inyectable para que el saludo y el día de la caché sean comprobables.
typedef Reloj = DateTime Function();

/// Estados honestos del look de Inicio.
enum EstadoLook { cargando, listo, sinPrendas, sinSesion, error }

/// Pieza real del look: la prenda del armario de la sesión y su rol.
@immutable
class HomeLookPieza {
  const HomeLookPieza({
    required this.garment,
    required this.rol,
    this.posicion = 0,
    this.subtipo,
  });

  final Garment garment;
  final RolPrenda rol;
  final int posicion;
  final String? subtipo;
}

/// Look del día armado solo con prendas reales del armario propio.
@immutable
class HomeLook {
  const HomeLook({
    required this.piezas,
    this.explicacion = '',
    this.clima,
    this.temperatura,
    this.outfitIdGuardado,
  });

  final List<HomeLookPieza> piezas;

  /// Razones devueltas por el estilista; nunca se redactan prendas nuevas.
  final String explicacion;
  final String? clima;

  /// Lectura real del clima cuando se consultó; `null` no se sustituye por 0.
  final double? temperatura;

  /// Outfit ya persistido para este look, si se guardó al planificar.
  final String? outfitIdGuardado;

  /// Chip «Todo disponible» solo cuando TODAS las piezas lo están.
  bool get todoDisponible =>
      piezas.isNotEmpty &&
      piezas.every(
        (pieza) => pieza.garment.activa && pieza.garment.estaDisponible,
      );

  /// Firma estable de IDs reales para reconocer el outfit guardado.
  String get firma {
    final partes = <String>[
      for (final pieza in piezas)
        '${pieza.rol.name}:${pieza.posicion}:${pieza.garment.id}',
    ]..sort();
    return partes.join(',');
  }

  HomeLook copyWith({String? outfitIdGuardado}) => HomeLook(
    piezas: piezas,
    explicacion: explicacion,
    clima: clima,
    temperatura: temperatura,
    outfitIdGuardado: outfitIdGuardado ?? this.outfitIdGuardado,
  );
}

/// Un plan real de la agenda, con miniaturas ya resueltas por el historial.
@immutable
class HomePlanAgenda {
  const HomePlanAgenda({
    required this.outfitId,
    required this.resumen,
    this.miniaturaUrls = const <String>[],
  });

  final String outfitId;
  final String resumen;
  final List<String> miniaturaUrls;
}

/// Un día de la agenda de Inicio (hoy + 3 días como máximo).
@immutable
class HomeDiaAgenda {
  const HomeDiaAgenda({required this.fecha, required this.planes});

  final DateTime fecha;
  final List<HomePlanAgenda> planes;
}

/// Etiqueta relativa del día dentro de la agenda de la semana.
String etiquetaDiaAgenda(DateTime fecha, DateTime hoy) {
  final dia = DateTime(fecha.year, fecha.month, fecha.day);
  final referencia = DateTime(hoy.year, hoy.month, hoy.day);
  final diferencia = dia.difference(referencia).inDays;
  return switch (diferencia) {
    <= 0 => 'Hoy',
    1 => 'Mañana',
    2 => 'Pasado mañana',
    _ => 'En $diferencia días',
  };
}

/// Lógica de presentación de Inicio.
///
/// Reutiliza los ViewModels y servicios existentes: el look sale de
/// [OutfitGenerationViewModel] (motor/IA real sobre prendas del armario), la
/// agenda y los planes de [HistorialViewModel], el nombre de
/// [ProfileViewModel] y la disponibilidad de [WardrobeViewModel]. No duplica
/// reglas, no consulta endpoints nuevos y no inventa prendas ni cifras.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    this.wardrobe,
    this.profile,
    this.historial,
    this.savedOutfits,
    OutfitGenerationViewModel? outfitGeneration,
    HomeLookCache? cache,
    Reloj? reloj,
  }) : _cache = cache ?? const HomeLookCache(),
       _reloj = reloj ?? DateTime.now {
    _outfitGeneration = outfitGeneration;
    wardrobe?.addListener(_onCambio);
    profile?.addListener(_onCambio);
    historial?.addListener(_onCambio);
    final motor = _outfitGeneration;
    if (motor != null) {
      motor.addListener(_onCambio);
    } else {
      final armario = wardrobe;
      if (armario != null && armario.uid.isNotEmpty) {
        _outfitGeneration = OutfitGenerationViewModel(
          uid: armario.uid,
          wardrobe: armario,
        );
        _ownGeneration = true;
        _outfitGeneration!.addListener(_onCambio);
      }
    }
  }

  final WardrobeViewModel? wardrobe;
  final ProfileViewModel? profile;
  final HistorialViewModel? historial;
  final SavedOutfitService? savedOutfits;
  final HomeLookCache _cache;
  final Reloj _reloj;

  OutfitGenerationViewModel? _outfitGeneration;
  bool _ownGeneration = false;

  bool _disposed = false;
  bool _iniciado = false;
  bool _preparando = false;
  bool _generando = false;
  bool _planificando = false;
  bool _esperandoArmario = false;
  bool _notificacionPendiente = false;

  EstadoLook _estado = EstadoLook.cargando;
  HomeLook? _look;
  String? _mensajeLook;
  String? _diaLook;
  String? _aviso;
  bool _avisoEsError = false;

  // ---------------------------------------------------------------------
  // Datos derivados
  // ---------------------------------------------------------------------

  String get uid => wardrobe?.uid ?? profile?.data?.userId ?? '';

  DateTime get hoy {
    final ahora = _reloj();
    return DateTime(ahora.year, ahora.month, ahora.day);
  }

  String get _hoyTexto => FechaCivil.aTexto(hoy);

  /// Saludo por hora local: día < 12, tarde < 20, noche ≥ 20.
  String get saludo {
    final hora = _reloj().hour;
    if (hora < 12) {
      return 'Buenos días';
    }
    if (hora < 20) {
      return 'Buenas tardes';
    }
    return 'Buenas noches';
  }

  /// Nombre real del perfil; «Sin nombre» cuando todavía no hay dato.
  String get nombre => profile?.data?.name ?? ProfileData.fallbackName;

  String get saludoCompleto => '$saludo, $nombre';

  bool get hayArmario => wardrobe != null;

  int get prendasTotales =>
      wardrobe?.garments.where((prenda) => prenda.activa).length ?? 0;

  int get prendasDisponibles =>
      wardrobe?.garments
          .where((prenda) => prenda.activa && prenda.estaDisponible)
          .length ??
      0;

  bool get cargandoLook => _estado == EstadoLook.cargando;

  bool get regenerando => _generando;

  bool get planificando => _planificando;

  EstadoLook get estadoLook => _estado;

  HomeLook? get look => _look;

  String? get mensajeLook => _mensajeLook;

  String? get aviso => _aviso;

  bool get avisoEsError => _avisoEsError;

  void descartarAviso() {
    if (_aviso == null) {
      return;
    }
    _aviso = null;
    _emitir();
  }

  // ---------------------------------------------------------------------
  // Agenda de la semana
  // ---------------------------------------------------------------------

  bool get agendaDisponible => historial != null;

  bool get agendaCargando => historial?.estado == EstadoCargaHistorial.cargando;

  /// Mensaje honesto de la agenda: carga, error o falta de conexión con M6.
  String? get agendaMensaje {
    final local = historial;
    if (local == null) {
      return 'La planificación no está disponible en esta sesión.';
    }
    return switch (local.estado) {
      EstadoCargaHistorial.cargando => 'Cargando tu agenda…',
      EstadoCargaHistorial.error =>
        local.mensajeError ?? HistoryMessages.loadError,
      _ => null,
    };
  }

  /// Hoy + 3 días con sus planes reales. Si no hay ningún plan, solo hoy.
  List<HomeDiaAgenda> get agenda {
    final base = hoy;
    final local = historial;
    if (local == null) {
      return <HomeDiaAgenda>[
        HomeDiaAgenda(fecha: base, planes: const <HomePlanAgenda>[]),
      ];
    }
    final porDia = local.entradasPorDia;
    final dias = <HomeDiaAgenda>[];
    var hayPlanes = false;
    for (var i = 0; i < 4; i++) {
      final fecha = DateTime(base.year, base.month, base.day + i);
      final clave = FechaCivil.aTexto(fecha);
      final planes = <HomePlanAgenda>[];
      for (final entrada in porDia[clave] ?? const <EntradaCalendario>[]) {
        if (entrada.tipo != TipoEntradaCalendario.plan) {
          continue;
        }
        final miniaturas = <String>[];
        for (final id in entrada.miniaturaIds) {
          final foto = local.fotoDe(id);
          if (foto == null || foto.isEmpty) {
            continue;
          }
          miniaturas.add(foto);
          if (miniaturas.length == 3) {
            break;
          }
        }
        planes.add(
          HomePlanAgenda(
            outfitId: entrada.outfitId,
            resumen: entrada.resumen,
            miniaturaUrls: List<String>.unmodifiable(miniaturas),
          ),
        );
      }
      if (planes.isNotEmpty) {
        hayPlanes = true;
      }
      dias.add(
        HomeDiaAgenda(
          fecha: fecha,
          planes: List<HomePlanAgenda>.unmodifiable(planes),
        ),
      );
    }
    return hayPlanes ? dias : <HomeDiaAgenda>[dias.first];
  }

  bool get puedePlanificar {
    final actual = _look;
    if (actual == null || historial == null || _planificando) {
      return false;
    }
    return (actual.outfitIdGuardado?.isNotEmpty ?? false) ||
        savedOutfits != null;
  }

  // ---------------------------------------------------------------------
  // Ciclo de vida
  // ---------------------------------------------------------------------

  void _emitir() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _onCambio() {
    if (_disposed) {
      return;
    }
    // Las pantallas que comparten sus ViewModels (Historial, Perfil) notifican
    // desde su initState, dentro de la fase de build. Notificar entonces al
    // ListenableBuilder lanzaría «setState() called during build»: se difiere
    // al final del frame, que es cuando la interfaz ya puede reconstruirse.
    final fase = SchedulerBinding.instance.schedulerPhase;
    final enFrame =
        fase != SchedulerPhase.idle &&
        fase != SchedulerPhase.postFrameCallbacks;
    if (enFrame) {
      if (_notificacionPendiente) {
        return;
      }
      _notificacionPendiente = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _notificacionPendiente = false;
        _onCambio();
      });
      return;
    }
    if (_esperandoArmario &&
        wardrobe != null &&
        wardrobe!.status != WardrobeStatus.loading) {
      _esperandoArmario = false;
      unawaited(_prepararLook());
    }
    _emitir();
  }

  @override
  void dispose() {
    _disposed = true;
    wardrobe?.removeListener(_onCambio);
    profile?.removeListener(_onCambio);
    historial?.removeListener(_onCambio);
    _outfitGeneration?.removeListener(_onCambio);
    if (_ownGeneration) {
      _outfitGeneration?.dispose();
    }
    super.dispose();
  }

  /// Arranque único de la pantalla: restaura el look del día o lo genera.
  Future<void> iniciar() async {
    if (_iniciado) {
      return;
    }
    _iniciado = true;
    await _prepararLook();
  }

  /// Si la app quedó abierta y cambió el día civil, el look se regenera.
  void verificarDia() {
    final dia = _diaLook;
    if (dia == null || dia == _hoyTexto) {
      return;
    }
    _look = null;
    _aviso = null;
    _estado = EstadoLook.cargando;
    unawaited(_prepararLook());
  }

  // ---------------------------------------------------------------------
  // Look del día
  // ---------------------------------------------------------------------

  Future<void> _prepararLook() async {
    if (_disposed || _preparando || _generando) {
      return;
    }
    final armario = wardrobe;
    final identificador = uid;
    if (armario == null || identificador.isEmpty) {
      _estado = EstadoLook.sinSesion;
      _mensajeLook = 'Inicia sesión para ver tu look de hoy.';
      _emitir();
      return;
    }
    if (armario.status == WardrobeStatus.loading) {
      _esperandoArmario = true;
      _estado = EstadoLook.cargando;
      _mensajeLook = 'Cargando tu armario…';
      _emitir();
      return;
    }
    if (armario.status == WardrobeStatus.error) {
      _estado = EstadoLook.error;
      _mensajeLook = armario.errorMessage ?? WardrobeMessages.loadError;
      _emitir();
      return;
    }
    final hayDisponibles = armario.garments.any(
      (prenda) => prenda.activa && prenda.estaDisponible,
    );
    if (!hayDisponibles) {
      _estado = EstadoLook.sinPrendas;
      _mensajeLook =
          'Añade prendas disponibles a tu armario para ver un look real. '
          'No mostramos prendas que no tengas.';
      _emitir();
      return;
    }

    _preparando = true;
    try {
      final fecha = _hoyTexto;
      final cacheado = await _cache.leer(uid: identificador, fecha: fecha);
      if (cacheado != null && !_disposed) {
        final restaurado = _desdeCache(cacheado);
        if (restaurado != null) {
          _look = restaurado;
          _diaLook = fecha;
          _estado = EstadoLook.listo;
          _mensajeLook = null;
          _emitir();
          return;
        }
      }
      if (_disposed) {
        return;
      }
      _estado = EstadoLook.cargando;
      _mensajeLook = 'Preparando tu look con el estilista IA…';
      _emitir();
    } finally {
      _preparando = false;
    }
    await _generar();
  }

  HomeLook? _desdeCache(HomeLookCacheEntry entrada) {
    final armario = wardrobe;
    if (armario == null) {
      return null;
    }
    final porId = <String, Garment>{
      for (final prenda in armario.garments) prenda.id: prenda,
    };
    final piezas = <HomeLookPieza>[];
    for (final guardada in entrada.piezas) {
      final prenda = porId[guardada.garmentId];
      final rol = _rolDesdeNombre(guardada.rol);
      if (prenda == null || rol == null) {
        // La prenda ya no existe: se regenera en vez de mostrar una inventada.
        return null;
      }
      piezas.add(
        HomeLookPieza(
          garment: prenda,
          rol: rol,
          posicion: guardada.posicion,
          subtipo: guardada.subtipo,
        ),
      );
    }
    if (piezas.isEmpty) {
      return null;
    }
    return HomeLook(
      piezas: List<HomeLookPieza>.unmodifiable(piezas),
      explicacion: entrada.explicacion,
      clima: entrada.clima,
      temperatura: entrada.temperatura,
      outfitIdGuardado: entrada.outfitIdGuardado,
    );
  }

  static RolPrenda? _rolDesdeNombre(String nombre) {
    for (final rol in RolPrenda.values) {
      if (rol.name == nombre) {
        return rol;
      }
    }
    return null;
  }

  /// Genera con el motor/IA existente; si falla, informa sin inventar prendas.
  Future<void> _generar() async {
    final motor = _outfitGeneration;
    if (motor == null) {
      _estado = EstadoLook.error;
      _mensajeLook = 'El estilista IA no está disponible en esta sesión.';
      _emitir();
      return;
    }
    if (_generando) {
      return;
    }
    _generando = true;
    _estado = EstadoLook.cargando;
    _mensajeLook = 'Preparando tu look con el estilista IA…';
    _aviso = null;
    _emitir();
    try {
      final ok = await motor.generarPropuestasRemotas();
      if (!ok) {
        _estado = EstadoLook.error;
        _mensajeLook =
            motor.avisoGeneracion ??
            'No pudimos generar tu look. Revisa tu conexión e inténtalo de '
                'nuevo.';
        return;
      }
      _aplicar(motor.propuestaRemotaActual);
    } finally {
      _generando = false;
      _emitir();
    }
  }

  void _aplicar(OutfitProposal? propuesta) {
    final motor = _outfitGeneration;
    if (propuesta == null || motor == null) {
      _estado = EstadoLook.error;
      _mensajeLook =
          'No pudimos armar tu look con prendas reales. Inténtalo de nuevo.';
      return;
    }
    final piezas = <HomeLookPieza>[];
    for (final item in propuesta.items) {
      final prenda = motor.prendaPorId(item.garmentId);
      if (prenda == null) {
        // Un ID desconocido jamás se sustituye por una prenda inventada.
        _estado = EstadoLook.error;
        _mensajeLook =
            'No pudimos armar tu look con prendas reales. Inténtalo de nuevo.';
        return;
      }
      piezas.add(
        HomeLookPieza(
          garment: prenda,
          rol: item.rol,
          posicion: item.posicion,
          subtipo: item.subtipo,
        ),
      );
    }
    if (piezas.isEmpty) {
      _estado = EstadoLook.error;
      _mensajeLook =
          'No pudimos armar tu look con prendas reales. Inténtalo de nuevo.';
      return;
    }
    _look = HomeLook(
      piezas: List<HomeLookPieza>.unmodifiable(piezas),
      explicacion: propuesta.explicacion,
      clima: propuesta.criterios.clima,
      temperatura: motor.temperaturaConsultada,
    );
    _diaLook = _hoyTexto;
    _estado = EstadoLook.listo;
    _mensajeLook = null;
    unawaited(_persistirLook());
  }

  Future<void> _persistirLook() async {
    final actual = _look;
    final identificador = uid;
    if (actual == null || identificador.isEmpty) {
      return;
    }
    await _cache.guardar(
      HomeLookCacheEntry(
        uid: identificador,
        fecha: _diaLook ?? _hoyTexto,
        piezas: <HomeLookCachePiece>[
          for (final pieza in actual.piezas)
            HomeLookCachePiece(
              garmentId: pieza.garment.id,
              rol: pieza.rol.name,
              posicion: pieza.posicion,
              subtipo: pieza.subtipo,
            ),
        ],
        explicacion: actual.explicacion,
        clima: actual.clima,
        temperatura: actual.temperatura,
        outfitIdGuardado: actual.outfitIdGuardado,
      ),
    );
  }

  /// Regenera el look: avanza a la siguiente propuesta o pide otras.
  Future<void> otroLook() async {
    if (_generando) {
      return;
    }
    final motor = _outfitGeneration;
    if (motor == null) {
      return;
    }
    if (motor.usandoPropuestasRemotas) {
      final anterior = motor.propuestaRemotaActual?.id;
      await motor.siguientePropuestaRemota();
      final nueva = motor.propuestaRemotaActual;
      if (nueva != null && nueva.id != anterior) {
        _aplicar(nueva);
        _emitir();
        return;
      }
      final aviso = motor.avisoGeneracion;
      if (aviso != null) {
        _aviso = aviso;
        _avisoEsError = true;
        _emitir();
        return;
      }
    }
    await _generar();
  }

  /// Reintento del look: recarga el armario si falló y vuelve a generar.
  Future<void> reintentarLook() async {
    final armario = wardrobe;
    if (armario != null && armario.status == WardrobeStatus.error) {
      await armario.load();
      if (armario.status == WardrobeStatus.loading) {
        _esperandoArmario = true;
        return;
      }
    }
    if (armario != null && armario.status == WardrobeStatus.loading) {
      _esperandoArmario = true;
      return;
    }
    await _prepararLook();
  }

  // ---------------------------------------------------------------------
  // Guardado y planificación reales
  // ---------------------------------------------------------------------

  /// Guarda el look mostrado si aún no tiene outfit persistido y crea el plan
  /// para [fecha] con el flujo real de M6. Informa el resultado verdadero.
  Future<bool> planificarLook(DateTime fecha) async {
    if (_planificando) {
      return false;
    }
    final actual = _look;
    if (actual == null) {
      _aviso = 'Primero genera tu look de hoy.';
      _avisoEsError = true;
      _emitir();
      return false;
    }
    final local = historial;
    if (local == null) {
      _aviso = 'La planificación no está disponible en esta sesión.';
      _avisoEsError = true;
      _emitir();
      return false;
    }
    final fechaCivil = FechaCivil.aTexto(
      DateTime(fecha.year, fecha.month, fecha.day),
    );
    final hoyTexto = _hoyTexto;
    final hoyFecha = FechaCivil.desdeTexto(hoyTexto);
    final fechaFecha = FechaCivil.desdeTexto(fechaCivil);
    if (hoyFecha == null || fechaFecha == null) {
      _aviso = HistoryMessages.fechaInvalida;
      _avisoEsError = true;
      _emitir();
      return false;
    }
    if (!fechaFecha.isAfter(hoyFecha)) {
      _aviso = HistoryMessages.planNoFuturo;
      _avisoEsError = true;
      _emitir();
      return false;
    }

    _planificando = true;
    _aviso = null;
    _emitir();
    try {
      final outfitId = await _asegurarOutfit(actual);
      if (outfitId == null) {
        return false;
      }
      final solicitud = '${_reloj().microsecondsSinceEpoch}';
      await local.crearPlan(
        outfitId: outfitId,
        fecha: fechaCivil,
        hoy: hoyTexto,
        solicitudId: solicitud,
      );
      if (local.claveConError == 'plan:$solicitud' &&
          local.mensajeErrorAccion != null) {
        _aviso = local.mensajeErrorAccion;
        _avisoEsError = true;
        return false;
      }
      _aviso = local.aviso ?? 'Planificación enviada.';
      _avisoEsError = false;
      return true;
    } finally {
      _planificando = false;
      _emitir();
    }
  }

  Future<String?> _asegurarOutfit(HomeLook actual) async {
    final existente = actual.outfitIdGuardado;
    if (existente != null && existente.isNotEmpty) {
      return existente;
    }
    final servicio = savedOutfits;
    if (servicio == null) {
      _aviso = 'El guardado de outfits no está disponible en esta sesión.';
      _avisoEsError = true;
      return null;
    }
    final identificador = uid;
    if (identificador.isEmpty) {
      _aviso = SavedOutfitMessages.noSession;
      _avisoEsError = true;
      return null;
    }
    try {
      await servicio.save(
        identificador,
        fechaCivil: _hoyTexto,
        criterios: <String, Object?>{
          if (actual.clima != null) 'clima': actual.clima,
        },
        sugerencias: <String, Object?>{'explicacion': actual.explicacion},
        items: _itemsDe(actual),
      );
      final lista = await servicio.listMine(identificador);
      for (final guardado in lista) {
        if (!_coincide(guardado, actual)) {
          continue;
        }
        final id = guardado.id;
        if (id.isEmpty) {
          continue;
        }
        _look = actual.copyWith(outfitIdGuardado: id);
        unawaited(_persistirLook());
        return id;
      }
      _aviso =
          'Guardamos el look, pero no pudimos identificarlo para planificarlo.';
      _avisoEsError = true;
      return null;
    } on SavedOutfitServiceException catch (error) {
      _aviso = error.message;
      _avisoEsError = true;
      return null;
    } catch (_) {
      _aviso = SavedOutfitMessages.saveError;
      _avisoEsError = true;
      return null;
    }
  }

  static List<ItemGuardado> _itemsDe(HomeLook actual) => <ItemGuardado>[
    for (final pieza in actual.piezas)
      ItemGuardado(
        garmentId: pieza.garment.id,
        rol: pieza.rol.name,
        posicion: pieza.posicion,
        subtipo: pieza.subtipo,
      ),
  ];

  static bool _coincide(SavedOutfit guardado, HomeLook actual) {
    final guardada = guardado.items
        .map((item) => '${item.rol}:${item.posicion}:${item.garmentId}')
        .toSet();
    final mostrada = actual.piezas
        .map(
          (pieza) => '${pieza.rol.name}:${pieza.posicion}:${pieza.garment.id}',
        )
        .toSet();
    return setEquals(guardada, mostrada);
  }
}
