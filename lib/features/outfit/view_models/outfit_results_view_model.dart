import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/maquillaje.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/models/subcategoria_catalog.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

/// Estados visibles de P19. Nunca se muestra un conjunto de relleno.
enum EstadoResultados {
  cargando,
  listo,
  insuficiente,
  sinCoincidencias,
  anclaNoDisponible,
}

/// TASK-020: estados de las acciones opcionales del asistente. Ninguna de
/// ellas registra uso, guarda el outfit ni altera el motor determinista.
enum EstadoAccionAsistente { inactivo, enviando, enviado, error }

/// TASK-025/Fase C: estados de «Usar este outfit» (P19). Aplicar una
/// sugerencia no guarda, no planifica y no registra uso; el aviso se asocia a
/// la tarjeta concreta que lo produjo.
enum EstadoUsarOutfit {
  inactivo,
  aplicando,
  aplicado,
  yaAplicado,
  anclaIncompatible,
  prendaNoDisponible,
  incompleta,
  falloTecnico,
}

/// Textos exactos acordados en `docs/diseno/TASK-025-FASE-C.md` (sección 3).
const String mensajeUsarAplicando = 'Aplicando este outfit…';
const String mensajeUsarAplicado = 'Ya estás usando este outfit';
const String mensajeUsarYaAplicado =
    'Este outfit ya está en uso. No hicimos ningún cambio.';
const String mensajeUsarAnclaIncompatible =
    'La prenda principal que elegiste no coincide con esta sugerencia. '
    'No aplicamos nada y tu outfit sigue igual.';
const String mensajeUsarNoDisponible =
    'Una de las prendas ya no está disponible. No aplicamos este outfit; '
    'tu conjunto sigue igual.';
const String mensajeUsarIncompleta =
    'Esta sugerencia está incompleta. No aplicamos nada; tu conjunto sigue '
    'igual.';
const String mensajeUsarFallo =
    'No pudimos aplicar este outfit. Tu conjunto sigue igual.';

/// TASK-022/FE: cinco estados claros de la valoración del asistente.
///
/// `preparando` reúne los dos pasos de confirmación («Me gusta» y «No me
/// gusta»); se distinguen por [valoracionPreparada]. Ningún estado envía
/// feedback por sí solo: solo [confirmarValoracion] lo hace, y solo una vez
/// por ID real de recomendación.
enum EstadoValoracionAsistente {
  sinValorar,
  preparando,
  enviando,
  registrada,
  error,
}

/// Tope del comentario opcional. El backend acepta hasta 280 caracteres en
/// `contexto.comentario`; el cliente no envía más.
const int longitudMaximaComentarioValoracion = 280;

/// TASK-021: motivos opcionales aceptados por `feedbackSchema` del backend.
/// Valor no incluido aquí nunca viaja: evita un 400 innecesario y impide que
/// la interfaz invente categorías de feedback.
const Set<String> motivosFeedbackPermitidos = <String>{
  'color',
  'estilo',
  'prenda',
  'repeticion',
};

/// Contrato v6 §2: aviso único, breve y veraz cuando el asistente no responde.
/// El resultado local NUNCA se atribuye al agente; solo se dice que el
/// asistente no está disponible ahora.
const String mensajeDegradacionAsistente =
    'Recomendación local: el asistente no está disponible ahora.';

/// TASK-032/TASK-036: causa distinta de la degradación genérica. No incluye
/// IP literal, URL, código de estado ni nombre de modelo.
const String mensajeErrorConexionAsistente =
    'No pudimos conectar con el asistente. Revisa tu conexión e inténtalo '
    'de nuevo.';

/// TASK-036: el servicio respondió con un error HTTP (no es pérdida de red ni
/// una limitación 429). Texto acordado sin códigos, cuerpos ni URLs; el
/// fallback local sigue saliendo del armario de la usuaria.
const String mensajeErrorServidorAsistente =
    'El asistente no está disponible ahora. Inténtalo de nuevo en unos '
    'minutos.';

/// Prenda ya resuelta en el instante en que llegó la recomendación.
///
/// Congela nombre, foto y categoría para que la tarjeta del asistente no
/// cambie cuando la usuaria sustituye una pieza en el outfit principal.
@immutable
class AgentItemView {
  const AgentItemView({
    required this.id,
    required this.nombre,
    required this.fotoUrl,
    required this.categoria,
    this.rol,
  });

  final String id;
  final String nombre;
  final String? fotoUrl;
  final String categoria;
  final RolPrenda? rol;

  /// Un ID fuera del inventario de la sesión no tiene foto ni etiqueta real.
  bool get esDesconocido => nombre == 'Prenda' && categoria.isEmpty;
}

/// Alternativa del asistente con datos propios, sin depender del inventario
/// mutable ni de la propuesta visible en cada repintado.
@immutable
class AgentProposalView {
  const AgentProposalView({
    required this.id,
    required this.propuestaIds,
    required this.items,
    required this.explicacion,
    required this.firmaLocalOriginal,
    this.razones = const <String>[],
  });

  /// ID acotado para `/agent/feedback`; no se muestra en la interfaz.
  final String id;
  final List<String> propuestaIds;
  final List<AgentItemView> items;
  final String explicacion;

  /// IDs de la propuesta local en el momento de la consulta, ordenados.
  /// Congela el texto «Coincide con una propuesta de tu armario».
  final List<String> firmaLocalOriginal;
  final List<String> razones;
}

/// Copia autosuficiente de la recomendación, construida al recibirla y
/// reemplazada solo por una consulta explícita al asistente.
@immutable
class AgentSnapshot {
  const AgentSnapshot({required this.propuestas, required this.explicacion});

  final List<AgentProposalView> propuestas;
  final String explicacion;

  List<String> get todosLosIds => <String>[
    for (final propuesta in propuestas) ...propuesta.propuestaIds,
  ];
}

/// Estado de la pantalla de resultados (RF-307/308/309/310).
///
/// Mantiene el inventario original para que la vista resuelva las fotos
/// firmadas por ID; el resultado del motor solo guarda IDs reales.
class OutfitResultsViewModel extends ChangeNotifier {
  OutfitResultsViewModel({
    required OutfitContext contexto,
    OutfitEngine? engine,
    int? semilla,
    this.wardrobe,
    CambiadorPieza? cambiarPiezaFn,
    CambiadorPiezaForzado? cambiarPiezaForzadaFn,
    ConsultorAlternativas? consultarAlternativasFn,
    CambiadorItemForzado? cambiarItemForzadoFn,
    ConsultorAlternativasItem? consultarAlternativasItemFn,
    ValidadorRecomendacion? validarRecomendacionFn,
    AgentRecommendationPort? agentService,
    DateTime Function()? reloj,
    this.resolverFotoMaquillaje,
  }) : _contexto = contexto,
       _engine = engine ?? const OutfitEngine(),
       _cambiarPiezaFn = cambiarPiezaFn ?? cambiarPieza,
       _cambiarPiezaForzadoFn = cambiarPiezaForzadaFn ?? cambiarPieza,
       _consultarAlternativasFn =
           consultarAlternativasFn ?? alternativasCompatibles,
       _cambiarItemForzadoFn = cambiarItemForzadoFn ?? cambiarItem,
       _consultarAlternativasItemFn =
           consultarAlternativasItemFn ?? alternativasParaItem,
       _validarRecomendacionFn =
           validarRecomendacionFn ?? validarRecomendacionParaUsar,
       _agentService = agentService ?? AgentRecommendationService(),
       _semilla = semilla ?? OutfitEngine.semillaPara(contexto),
       _ahora = reloj ?? DateTime.now {
    _reconstruirInventario();
    wardrobe?.addListener(_onWardrobeChanged);
  }

  final OutfitEngine _engine;
  final CambiadorPieza _cambiarPiezaFn;

  /// TASK-024/Fase B: sustitución con ID elegido y consulta de compatibles.
  /// Ambas son puras e inyectables; por defecto usan el mismo motor RF-319/320.
  final CambiadorPiezaForzado _cambiarPiezaForzadoFn;
  final ConsultorAlternativas _consultarAlternativasFn;

  /// TASK-042/F4: sustitución y alternativas por posición, para cambiar un solo
  /// accesorio sin afectar a los demás ni al ancla.
  final CambiadorItemForzado _cambiarItemForzadoFn;
  final ConsultorAlternativasItem _consultarAlternativasItemFn;

  /// TASK-025/Fase C: validación pura de la propuesta completa del agente.
  final ValidadorRecomendacion _validarRecomendacionFn;

  /// Caché de la cuadrícula: un rebuild, el desplazamiento o girar el equipo
  /// reutilizan la lista calculada mientras la firma no cambie.
  String? _firmaAlternativas;
  RolPrenda? _rolAlternativas;
  int? _posicionAlternativas;
  List<Garment> _alternativasCache = const <Garment>[];

  final AgentRecommendationPort _agentService;
  final int _semilla;

  /// Contrato v7: resuelve la foto de un producto propio como URL firmada.
  /// Inyectable; sin él se muestra el color del producto en lugar de la foto.
  final Future<String> Function(String fotoPath)? resolverFotoMaquillaje;
  Map<String, String> _maquillajeFotoUrls = const <String, String>{};

  /// URLs firmadas ya resueltas, indexadas por `fotoPath`. Nunca contienen la
  /// ruta como dato visible ni se guardan en la instantánea.
  Map<String, String> get maquillajeFotoUrls =>
      Map<String, String>.unmodifiable(_maquillajeFotoUrls);

  /// TASK-016: inventario compartido con P11/P18, usado solo para detectar
  /// cambios y regenerar. Nunca se exponen prendas de otra cuenta.
  final WardrobeViewModel? wardrobe;

  OutfitContext _contexto;
  late Map<String, Garment> _inventario;

  EstadoResultados _estado = EstadoResultados.cargando;
  GenerationResult? _resultado;

  /// Contrato v6 §3: instantánea de la combinación generada. Permite que
  /// «Restablecer» devuelva el look original sin regenerar, sin tocar el ancla
  /// ni las preferencias del agente.
  GenerationResult? _resultadoOriginal;
  bool _hayCambios = false;

  String? _avisoCambio;
  bool _inventarioCambio = false;
  bool _disposed = false;

  /// TASK-146/153: prenda cambiada manualmente que debe conservarse al generar
  /// nuevas combinaciones. `null` cuando no hay cambio manual vigente.
  String? _prendaFijadaId;

  /// TASK-153: firmas ya mostradas para no repetir combinaciones al pedir
  /// «Otra propuesta» o «Combinar conservando».
  final Set<String> _vistas = <String>{};

  // TASK-020: mejora opcional. `null` significa «no hay sugerencias del
  // asistente»; el conjunto determinista visible nunca se sustituye por ella.
  AgentRecommendation? _recomendacionIA;
  AgentSnapshot? _instantaneaIA;

  // TASK-025/Fase C (P19): estado de «Usar este outfit». Se asocia a la
  // propuesta concreta para que el aviso nunca aparezca en todas las tarjetas.
  EstadoUsarOutfit _estadoUsarOutfit = EstadoUsarOutfit.inactivo;
  AgentProposalView? _ultimaPropuestaUsada;

  bool _avisoPrendaNoDisponible = false;
  bool _cargandoIA = false;
  String? _notaIA;

  /// TASK-032: solo `true` cuando la consulta falló por red/timeout. Es un
  /// estado de presentación: no cambia motor, reglas, semilla ni guardados.
  bool _falloConexionIA = false;

  /// TASK-036: solo `true` cuando el servicio respondió con error HTTP.
  /// También es un estado de presentación: no toca motor, reglas, semilla,
  /// ancla, pesos, instantánea ni guardados.
  bool _falloServidorIA = false;

  // TASK-020 (corrección 429): una sola petición por interacción real.
  /// Firma del contexto de la última recomendación válida. Si no cambia, se
  /// reutiliza la caché; un rebuild de la vista jamás provoca una petición.
  String? _contextoSolicitado;

  /// Guarda adicional de petición en vuelo; sobrevive a `generar`,
  /// `regenerar` y `reproducir` para impedir una segunda consulta.
  bool _enCurso = false;

  /// Época de generación. Un resultado que llegue tras regenerar se descarta.
  int _generacion = 0;

  DateTime? _bloqueoHasta;
  Timer? _timerBloqueo;
  final DateTime Function() _ahora;
  EstadoAccionAsistente _feedbackEstado = EstadoAccionAsistente.inactivo;
  String? _feedbackMensaje;
  EstadoAccionAsistente _resetEstado = EstadoAccionAsistente.inactivo;
  String? _resetMensaje;
  EstadoAccionAsistente _undoEstado = EstadoAccionAsistente.inactivo;
  String? _undoMensaje;

  // TASK-022/FE: valoración en cinco estados. El ID es el de la propuesta real
  // sobre la que se envía feedback; nunca un índice ni un valor reconstruido.
  EstadoValoracionAsistente _estadoValoracion =
      EstadoValoracionAsistente.sinValorar;
  String? _idPropuestaActual;
  String? _propuestaValoradaId;
  int? _valoracionPreparada;
  String? _motivoPreparado;
  String? _comentarioPreparado;
  bool _enviandoValoracion = false;

  /// RF-313: puntero en memoria sobre la lista YA calculada. Nunca vuelve a
  /// llamar al motor, a `listMine` ni a resolver URLs firmadas.
  int _indiceAlternativa = 0;

  int get semilla => _semilla;
  EstadoResultados get estado => _estado;
  GenerationResult? get resultado => _resultado;
  OutfitContext get contexto => _contexto;

  /// RF-319: aviso del último intento de sustitución, listo para un liveRegion.
  String? get avisoCambio => _avisoCambio;

  /// TASK-146: prenda cambiada manualmente que se conserva en las siguientes
  /// combinaciones; `null` si no hay un cambio manual vigente.
  String? get prendaFijadaId => _prendaFijadaId;

  /// Etiqueta legible de la prenda fijada, sin IDs técnicos.
  String? get etiquetaPrendaFijada =>
      _prendaFijadaId == null ? null : etiquetaDe(_prendaFijadaId!);

  /// Contrato v6 §3: «Restablecer» solo se ofrece cuando la propuesta visible
  /// fue modificada con «Cambiar» o «Quitar».
  bool get hayCambios => _hayCambios;

  String? get anclaId => _contexto.anclaId;

  String? get etiquetaAncla {
    final id = anclaId;
    return id == null ? null : etiquetaDe(id);
  }

  String? get fotoAncla {
    final id = anclaId;
    return id == null ? null : fotoDe(id);
  }

  /// Rol que ocupa el ancla en la propuesta visible. Se deriva de los IDs de
  /// la propuesta, sin volver a interpretar categorías en la interfaz.
  RolPrenda? get rolAncla {
    final id = anclaId;
    final actual = propuestaActual;
    if (id == null || actual == null) {
      return null;
    }
    for (final item in actual.items) {
      if (item.garmentId == id) {
        return item.rol;
      }
    }
    return null;
  }

  /// TASK-016: las propuestas visibles ya no son válidas porque el inventario
  /// cambió (baja, disponibilidad o edición de criterios). No borra la
  /// selección de la usuaria: solo pide generar nuevas opciones.
  bool get inventarioCambio => _inventarioCambio;

  List<OutfitProposal> get propuestas =>
      _resultado?.outfits ?? const <OutfitProposal>[];

  List<String> get faltantes => _resultado?.faltantes ?? const <String>[];

  String get mensaje => _resultado?.explicacion ?? '';

  /// Índice de la propuesta visible; empieza en 0 con cada generación.
  int get indiceAlternativa => _indiceAlternativa;

  /// Se agotó el recorrido: no hay más alternativas en la lista calculada.
  bool get agotado =>
      propuestas.isEmpty || _indiceAlternativa >= propuestas.length - 1;

  // --- Asistente opcional (TASK-020) -------------------------------------

  AgentRecommendation? get recomendacionIA => _recomendacionIA;

  /// Instantánea congelada de la última recomendación. La tarjeta del
  /// asistente depende SOLO de ella: nunca de `etiquetaDe`/`fotoDe` del
  /// inventario mutable ni de `propuestaActual` (corrección de estado).
  AgentSnapshot? get instantaneaIA => _instantaneaIA;

  // --- TASK-025/Fase C: «Usar este outfit» (P19) ---------------------------

  EstadoUsarOutfit get estadoUsarOutfit => _estadoUsarOutfit;

  /// ID de la propuesta del agente a la que pertenece el aviso visible. La
  /// vista solo muestra el mensaje en la tarjeta con este ID.
  String? get idPropuestaUsada => _ultimaPropuestaUsada?.id;

  String? get mensajeUsarOutfit => switch (_estadoUsarOutfit) {
    EstadoUsarOutfit.inactivo => null,
    EstadoUsarOutfit.aplicando => mensajeUsarAplicando,
    EstadoUsarOutfit.aplicado => mensajeUsarAplicado,
    EstadoUsarOutfit.yaAplicado => mensajeUsarYaAplicado,
    EstadoUsarOutfit.anclaIncompatible => mensajeUsarAnclaIncompatible,
    EstadoUsarOutfit.prendaNoDisponible => mensajeUsarNoDisponible,
    EstadoUsarOutfit.incompleta => mensajeUsarIncompleta,
    EstadoUsarOutfit.falloTecnico => mensajeUsarFallo,
  };

  bool get usarOutfitEnCurso => _estadoUsarOutfit == EstadoUsarOutfit.aplicando;

  /// Solo un fallo técnico real ofrece reintento; los avisos de ancla,
  /// indisponibilidad o propuesta incompleta no cambiarían con él (D5).
  bool get puedeReintentarUsarOutfit =>
      _estadoUsarOutfit == EstadoUsarOutfit.falloTecnico;

  /// Aviso cuando una prenda recomendada dejó de estar disponible. No
  /// sustituye la instantánea: invita a «Actualizar sugerencias».
  String? get avisoSugerencias => _avisoPrendaNoDisponible
      ? 'Una prenda de tus sugerencias ya no está disponible. '
            'Actualiza para ver nuevas opciones.'
      : null;

  /// `true` mientras hay una petición en vuelo, aunque `generar` haya
  /// reiniciado el estado visible. La vista deshabilita el botón con este
  /// valor para impedir doble envío.
  bool get cargandoIA => _cargandoIA || _enCurso;

  String? get notaIA => _notaIA;

  /// Texto del error de conexión o del servidor, distinto del aviso de
  /// propuestas locales y del texto del límite 429. Solo se ofrece mientras no
  /// haya una petición en vuelo ni una respuesta del agente.
  String? get avisoErrorAsistente {
    if (cargandoIA) {
      return null;
    }
    if (_falloConexionIA) {
      return mensajeErrorConexionAsistente;
    }
    if (_falloServidorIA) {
      return mensajeErrorServidorAsistente;
    }
    return null;
  }

  /// Aviso de atribución: se muestra con cualquier degradación del asistente
  /// (red, respuesta vacía o esquema inválido), nunca mientras se consulta ni
  /// cuando el asistente respondió con propuestas reales.
  String? get avisoFallbackAsistente =>
      !cargandoIA &&
          (_falloConexionIA ||
              _falloServidorIA ||
              _notaIA == mensajeDegradacionAsistente)
      ? mensajeDegradacionAsistente
      : null;

  /// Reintento explícito tras un fallo de conexión. No regenera la propuesta
  /// local, no cambia la semilla y no toca el armario.
  Future<void> reintentarAsistente() => mejorarConAsistente(forzar: true);

  /// Segundos que faltan para poder consultar de nuevo tras un 429. Se
  /// calcula con el reloj inyectable; `0` cuando ya venció el bloqueo.
  int get segundosRestantes {
    final hasta = _bloqueoHasta;
    if (hasta == null) {
      return 0;
    }
    final restante = hasta.difference(_ahora());
    if (restante <= Duration.zero) {
      return 0;
    }
    return (restante.inMilliseconds / 1000).ceil();
  }

  bool get bloqueadoIA => segundosRestantes > 0;

  /// La acción «Actualizar sugerencias» solo se ofrece si ya hay una
  /// recomendación y el temporizador de espera no está activo.
  bool get puedeActualizar =>
      !bloqueadoIA &&
      !cargandoIA &&
      _instantaneaIA != null &&
      _instantaneaIA!.propuestas.isNotEmpty;
  EstadoAccionAsistente get feedbackEstado => _feedbackEstado;
  String? get feedbackMensaje => _feedbackMensaje;
  EstadoAccionAsistente get resetEstado => _resetEstado;
  String? get resetMensaje => _resetMensaje;
  EstadoAccionAsistente get undoEstado => _undoEstado;
  String? get undoMensaje => _undoMensaje;

  /// TASK-022/FE: estado visible de la valoración. La vista solo lee estos
  /// getters; el envío y las reglas anti-duplicado viven en el ViewModel.
  EstadoValoracionAsistente get estadoValoracion => _estadoValoracion;
  String? get propuestaValoradaId => _propuestaValoradaId;
  int? get valoracionPreparada => _valoracionPreparada;
  String? get motivoPreparado => _motivoPreparado;
  String? get comentarioPreparado => _comentarioPreparado;
  bool get valoracionEnCurso => _enviandoValoracion;

  /// `true` solo cuando la recomendación visible ya fue valorada con éxito.
  /// Un rebuild, una regeneración o una respuesta idéntica no lo modifican.
  bool get recomendacionYaValorada =>
      _idPropuestaActual != null && _propuestaValoradaId == _idPropuestaActual;

  /// TASK-020: origen de las sugerencias para el indicador temporal de QA.
  /// Se deriva del estado real, no de un campo duplicado: antes de consultar,
  /// en degradación (red, 401/503, esquema inválido) o con propuestas vacías
  /// el servicio devuelve `null` y el origen es el motor local. Solo es
  /// `true` cuando el agente devolvió propuestas reales. Etiquetar no cambia
  /// qué propuestas se muestran.
  bool get origenEsAgente =>
      _instantaneaIA != null && _instantaneaIA!.propuestas.isNotEmpty;

  /// Consulta opcional al agente del backend. Si falla red, sesión o esquema,
  /// conserva las propuestas locales y lo explica sin lanzar error al usuario.
  ///
  /// Por defecto reutiliza la caché mientras el contexto no cambie: un rebuild
  /// no consume el límite del servicio. [forzar] solo lo usa la acción
  /// explícita «Actualizar sugerencias».
  Future<void> mejorarConAsistente({bool forzar = false}) async {
    if (_disposed || _cargandoIA || _enCurso || bloqueadoIA) {
      return;
    }
    final propuesta = propuestaActual;
    if (propuesta == null) {
      return;
    }

    final contexto = _contextoParaAgente(propuesta);
    final firma = _firmaContexto(contexto);
    if (!forzar &&
        _contextoSolicitado == firma &&
        (_instantaneaIA != null && _instantaneaIA!.propuestas.isNotEmpty)) {
      return;
    }

    final generacion = _generacion;
    _enCurso = true;
    _cargandoIA = true;
    _falloConexionIA = false;
    _falloServidorIA = false;
    _notaIA = 'Consultando sugerencias…';
    _emit();

    AgentRecommendation? respuesta;
    Object? fallo;
    try {
      respuesta = await _agentService.recommend(contexto: contexto);
    } catch (error) {
      fallo = error;
    }
    if (_disposed) {
      _enCurso = false;
      return;
    }
    _enCurso = false;
    _cargandoIA = false;
    _feedbackEstado = EstadoAccionAsistente.inactivo;
    _feedbackMensaje = null;

    if (generacion != _generacion) {
      // La pantalla se regeneró mientras la petición estaba en vuelo: se
      // descarta esa respuesta, pero la recomendación ya mostrada (y su
      // instantánea) se conserva hasta una consulta explícita.
      _emit();
      return;
    }

    // TASK-032: red/timeout es una causa distinta. El fallback local se
    // conserva íntegro y se atribuye al armario, nunca al asistente.
    if (fallo is AgentConnectionException) {
      _recomendacionIA = null;
      _instantaneaIA = null;
      _avisoPrendaNoDisponible = false;
      _contextoSolicitado = null;
      _limpiarUsarOutfit();
      _sincronizarSinRecomendacion();
      _falloConexionIA = true;
      _notaIA = mensajeDegradacionAsistente;
      _emit();
      return;
    }
    // TASK-036: el servidor sí respondió, pero con error HTTP. No es red caída
    // ni un 429: se explica con su propio texto, sin status/cuerpo/URL. El
    // fallback sigue siendo el motor local y nunca se atribuye al asistente.
    if (fallo is AgentServerException) {
      // Error transitorio: conserva recomendación/snapshot/contexto/propuesta;
      // limpia solo aviso de uso y `_notaIA`, no origen ni acciones.
      _falloServidorIA = true;
      _limpiarUsarOutfit();
      _notaIA = mensajeDegradacionAsistente;
      _emit();
      return;
    }
    if (fallo is AgentRateLimited) {
      _aplicarBloqueo(fallo.retryAfterSeconds);
      _recomendacionIA = null;
      _instantaneaIA = null;
      _avisoPrendaNoDisponible = false;
      _contextoSolicitado = null;
      _limpiarUsarOutfit();
      _sincronizarSinRecomendacion();
      // Contrato v6 §2: una sola nota veraz también ante una limitación.
      _notaIA = mensajeDegradacionAsistente;
      _emit();
      return;
    }
    if (fallo != null || respuesta == null || respuesta.propuestas.isEmpty) {
      _recomendacionIA = null;
      _instantaneaIA = null;
      _avisoPrendaNoDisponible = false;
      _contextoSolicitado = null;
      _limpiarUsarOutfit();
      _sincronizarSinRecomendacion();
      _notaIA = mensajeDegradacionAsistente;
      _emit();
      return;
    }
    final instantanea = _construirInstantanea(respuesta, propuesta);
    if (instantanea.propuestas.isEmpty) {
      _recomendacionIA = null;
      _instantaneaIA = null;
      _contextoSolicitado = null;
      _limpiarUsarOutfit();
      _sincronizarSinRecomendacion();
      _notaIA = mensajeDegradacionAsistente;
      _emit();
      return;
    }
    final idAnterior = _idPropuestaActual;
    _recomendacionIA = respuesta;
    _instantaneaIA = instantanea;
    _limpiarUsarOutfit();
    final propuestaValida = instantanea.propuestas.firstWhere(
      (propuesta) =>
          _propuestaUsableConValidador(propuesta, validarRecomendacionParaUsar),
      orElse: () => instantanea.propuestas.first,
    );
    final idNuevo = propuestaValida.id;
    _idPropuestaActual = idNuevo;
    _sincronizarValoracion(
      idAnterior: idAnterior,
      idNuevo: idNuevo,
      forzar: forzar,
    );
    await _adjuntarMaquillaje(respuesta.maquillaje, propuesta);
    _avisoPrendaNoDisponible = false;
    _contextoSolicitado = firma;
    _notaIA = respuesta.explicacion.isNotEmpty
        ? respuesta.explicacion
        : 'Sugerencias calculadas con tus prendas y tus valoraciones.';
    _emit();
  }

  /// Acción explícita de reintento: fuerza una petición nueva aunque la firma
  /// no haya cambiado. Nunca la dispara un rebuild ni un temporizador.
  Future<void> actualizarSugerencias() async {
    if (!puedeActualizar) {
      return;
    }
    // TASK-022/FE: «Actualizar sugerencias» es una acción explícita: descarta
    // motivos y comentario pendientes del anterior. Una valoración ya
    // registrada NO se rehabilita aunque el servicio devuelva el mismo ID.
    if (_estadoValoracion == EstadoValoracionAsistente.preparando ||
        _estadoValoracion == EstadoValoracionAsistente.error) {
      _limpiarPreparacion();
      _estadoValoracion = EstadoValoracionAsistente.sinValorar;
      _emit();
    }
    await mejorarConAsistente(forzar: true);
  }

  /// La recomendación desapareció (degradación o límite). Se descarta lo que
  /// se estaba preparando, pero se conserva `_propuestaValoradaId`: si vuelve
  /// el mismo ID, no debe poderse valorar dos veces.
  void _sincronizarSinRecomendacion() {
    _idPropuestaActual = null;
    _limpiarPreparacion();
    if (_estadoValoracion != EstadoValoracionAsistente.registrada) {
      _estadoValoracion = EstadoValoracionAsistente.sinValorar;
    }
  }

  /// Distingue un cambio real de recomendación (ID distinto) de una respuesta
  /// idéntica. Solo el primero habilita una valoración nueva.
  void _sincronizarValoracion({
    required String? idAnterior,
    required String? idNuevo,
    required bool forzar,
  }) {
    final cambioReal = idAnterior != idNuevo;
    if (cambioReal || forzar) {
      _limpiarPreparacion();
    }
    if (!cambioReal) {
      // Mismo ID: conserva el estado. Nunca rehabilita una valoración hecha.
      return;
    }
    if (idNuevo != null && idNuevo == _propuestaValoradaId) {
      _estadoValoracion = EstadoValoracionAsistente.registrada;
    } else {
      _propuestaValoradaId = null;
      _estadoValoracion = EstadoValoracionAsistente.sinValorar;
    }
  }

  void _limpiarPreparacion() {
    _valoracionPreparada = null;
    _motivoPreparado = null;
    _comentarioPreparado = null;
  }

  Map<String, dynamic> _contextoParaAgente(OutfitProposal propuesta) {
    final criterios = propuesta.criterios;
    // Contrato v1 (TASK-034): los complementos viajan dentro de `contexto`.
    // No se tocan `modo`, la ruta ni el JWT; los defaults del contrato son
    // conservadores: sin interruptor, el agente no añade nada automáticamente.
    return <String, dynamic>{
      'modo': 'completo',
      'maxPropuestas': 3,
      // TODOS los IDs, incluidos los accesorios adicionales (RF-404).
      'prendasActuales': propuesta.items
          .map((item) => item.garmentId)
          .toList(growable: false),
      'incluirAccesorios': _contexto.incluirAccesorios,
      'incluirCartera': _contexto.incluirCartera,
      'tipoCartera': _contexto.tipoCartera,
      // TASK-051/RF-505: única señal nueva; nunca se envía `tonoPiel` ni
      // ningún dato biométrico: el backend lo lee del JWT verificado.
      'incluirMaquillaje': _contexto.incluirMaquillaje,
      // Contrato v7: sin esta señal el agente entrega guía cromática general.
      'usarMaquillajePropio': _contexto.usarMaquillajePropio,
      // Campos v2 del contrato TASK-039-FASE1. Aditivos: los clientes v1
      // que no los envían conservan los defaults del backend.
      'maxAccesorios': _contexto.maxAccesorios,
      'incluirChaqueta': _contexto.incluirChaqueta,
      if (_contexto.ocasiones.isNotEmpty) 'ocasiones': _contexto.ocasiones,
      if (_contexto.estilos.isNotEmpty) 'estilos': _contexto.estilos,
      if (_contexto.patron != null) 'patron': _contexto.patron,
      if (criterios.ocasion != null && criterios.ocasion!.isNotEmpty)
        'ocasion': criterios.ocasion!,
      if (criterios.clima != null && criterios.clima!.isNotEmpty)
        'clima': criterios.clima!,
      if (criterios.estilo != null && criterios.estilo!.isNotEmpty)
        'estilo': criterios.estilo!,
      if (anclaId != null && anclaId!.isNotEmpty) 'ancla': anclaId!,
    };
  }

  /// Firma determinista de ocasión/clima/estilo/calzado/ancla y de los IDs de
  /// las prendas actuales. Las claves y las listas se ordenan para que un
  /// cambio de orden no invalide la caché por error.
  String _firmaContexto(Map<String, dynamic> contexto) {
    final claves = contexto.keys.toList()..sort();
    final firmable = <String, Object?>{};
    for (final clave in claves) {
      final valor = contexto[clave];
      firmable[clave] = valor is List
          ? (valor.map((item) => item.toString()).toList()..sort())
          : valor;
    }
    firmable['calzado'] = _contexto.tipoCalzado ?? '';
    return jsonEncode(firmable);
  }

  /// TASK-051/RF-501–507: congela el maquillaje del agente en las propuestas
  /// vigentes. Solo si la usuaria lo pidió y la propuesta consultada sigue
  /// siendo la visible; no toca IDs, ancla, reglas duras ni puntuación.
  Future<void> _adjuntarMaquillaje(
    Maquillaje? maquillaje,
    OutfitProposal consultada,
  ) async {
    if (maquillaje == null || !_contexto.incluirMaquillaje) {
      return;
    }
    final anterior = _resultado;
    if (anterior == null ||
        !anterior.outfits.any((propuesta) => propuesta.id == consultada.id)) {
      return;
    }
    final urls = await _resolverFotosProductos(maquillaje);
    _maquillajeFotoUrls = urls;
    final visible = urls.isEmpty ? maquillaje : maquillaje.conFotos(urls);
    _resultado = GenerationResult(
      outfits: [
        for (final propuesta in anterior.outfits)
          propuesta.copyWith(maquillaje: visible),
      ],
      estado: anterior.estado,
      faltantes: anterior.faltantes,
      explicacion: anterior.explicacion,
    );
  }

  /// Firma URLS solo en memoria; un fallo de una foto no descarta el producto
  /// ni bloquea el outfit. Nunca se escribe `foto_path` en la instantánea.
  Future<Map<String, String>> _resolverFotosProductos(
    Maquillaje maquillaje,
  ) async {
    final resolver = resolverFotoMaquillaje;
    if (resolver == null || maquillaje.productos.isEmpty) {
      return const <String, String>{};
    }
    final urls = <String, String>{};
    for (final producto in maquillaje.productos) {
      if (producto.fotoPath.isEmpty) {
        continue;
      }
      try {
        final url = await resolver(producto.fotoPath);
        if (url.isNotEmpty) {
          urls[producto.fotoPath] = url;
        }
      } catch (_) {
        // Sin miniatura se muestra el color: el producto sigue siendo real.
      }
    }
    return Map<String, String>.unmodifiable(urls);
  }

  /// Resuelve una sola vez, en el momento de la respuesta, los datos que la
  /// tarjeta necesita. La instantánea no vuelve a leer `_inventario`.
  AgentSnapshot _construirInstantanea(
    AgentRecommendation respuesta,
    OutfitProposal propuestaLocal,
  ) {
    final firmaLocal = <String>[
      for (final id in propuestaLocal.roles.values)
        if (id.trim().isNotEmpty) id.trim(),
    ]..sort();
    final vistas = <AgentProposalView>[];
    for (final propuesta in respuesta.propuestas) {
      final items = <AgentItemView>[];
      for (final id in propuesta.propuestaIds) {
        final prenda = _inventario[id];
        items.add(
          AgentItemView(
            id: id,
            nombre: prenda == null ? 'Prenda' : _etiquetaDeGarment(prenda),
            fotoUrl: prenda?.photoUrl,
            categoria: prenda == null ? '' : _categoriaDeGarment(prenda),
            rol: prenda == null ? null : OutfitEngine.rolDe(prenda),
          ),
        );
      }
      final vista = AgentProposalView(
        id: propuesta.id,
        propuestaIds: List<String>.unmodifiable(propuesta.propuestaIds),
        items: List<AgentItemView>.unmodifiable(items),
        explicacion: propuesta.explicacion,
        firmaLocalOriginal: List<String>.unmodifiable(firmaLocal),
        razones: List<String>.unmodifiable(propuesta.razones),
      );
      // Conserva el estado honesto; la vista no pinta propuestas parciales.
      vistas.add(vista);
    }
    return AgentSnapshot(
      propuestas: List<AgentProposalView>.unmodifiable(vistas),
      explicacion: respuesta.explicacion,
    );
  }

  /// Bloquea las consultas durante el tiempo pedido por el servidor. El
  /// temporizador solo repinta la cuenta atrás: NO vuelve a consultar.
  void _aplicarBloqueo(int segundos) {
    const int maximo = 3600;
    final valor = segundos < 1 ? 1 : (segundos > maximo ? maximo : segundos);
    _bloqueoHasta = _ahora().add(Duration(seconds: valor));
    _timerBloqueo?.cancel();
    _timerBloqueo = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) {
        _timerBloqueo?.cancel();
        return;
      }
      if (!bloqueadoIA) {
        _timerBloqueo?.cancel();
        _timerBloqueo = null;
      }
      _emit();
    });
  }

  /// TASK-022/FE: «Me gusta» solo abre la confirmación; no envía nada.
  void iniciarMeGusta() => _iniciarValoracion(1);

  /// TASK-022/FE: «No me gusta» abre motivos y comentario, ambos opcionales.
  void iniciarNoMeGusta() => _iniciarValoracion(-1);

  void _iniciarValoracion(int valoracion) {
    if (_disposed ||
        (valoracion != -1 && valoracion != 1) ||
        _idPropuestaActual == null ||
        _enviandoValoracion ||
        recomendacionYaValorada) {
      return;
    }
    _estadoValoracion = EstadoValoracionAsistente.preparando;
    _valoracionPreparada = valoracion;
    _motivoPreparado = null;
    _comentarioPreparado = null;
    _feedbackEstado = EstadoAccionAsistente.inactivo;
    _feedbackMensaje = null;
    _emit();
  }

  /// Motivo opcional y único; solo se ofrece en «No me gusta».
  void seleccionarMotivo(String? motivo) {
    if (_disposed ||
        _estadoValoracion != EstadoValoracionAsistente.preparando ||
        _valoracionPreparada != -1) {
      return;
    }
    final valido = motivo != null && motivosFeedbackPermitidos.contains(motivo)
        ? motivo
        : null;
    if (_motivoPreparado == valido) {
      return;
    }
    _motivoPreparado = valido;
    _emit();
  }

  /// Comentario opcional. Se conserva en el ViewModel; no se notifica en cada
  /// pulsación porque el propio campo ya muestra el texto escrito.
  void cambiarComentario(String texto) {
    if (_disposed ||
        _estadoValoracion != EstadoValoracionAsistente.preparando) {
      return;
    }
    _comentarioPreparado = texto.length > longitudMaximaComentarioValoracion
        ? texto.substring(0, longitudMaximaComentarioValoracion)
        : texto;
  }

  /// «Cancelar» no guarda ni toca el modelo: vuelve al estado 1.
  void cancelarValoracion() {
    if (_disposed ||
        _estadoValoracion != EstadoValoracionAsistente.preparando) {
      return;
    }
    _limpiarPreparacion();
    _estadoValoracion = EstadoValoracionAsistente.sinValorar;
    _emit();
  }

  /// Único punto que envía feedback en el flujo de la interfaz.
  Future<void> confirmarValoracion() async {
    if (_disposed ||
        _estadoValoracion != EstadoValoracionAsistente.preparando ||
        _enviandoValoracion) {
      return;
    }
    final valoracion = _valoracionPreparada;
    final id = _idPropuestaActual;
    if (valoracion == null || id == null || id.isEmpty) {
      return;
    }
    await _enviarValoracion(
      propuestaId: id,
      valoracion: valoracion,
      motivo: _motivoPreparado,
      comentario: _comentarioPreparado,
      respetarAntiDoble: true,
    );
  }

  /// Reintento tras un fallo: conserva motivo y comentario y vuelve a enviar.
  Future<void> reintentarValoracion() async {
    if (_disposed || _estadoValoracion != EstadoValoracionAsistente.error) {
      return;
    }
    _estadoValoracion = EstadoValoracionAsistente.preparando;
    _emit();
    await confirmarValoracion();
  }

  /// Atajo de envío directo conservado para código y pruebas heredadas. El
  /// flujo de la interfaz usa [iniciarMeGusta]/[iniciarNoMeGusta] y
  /// [confirmarValoracion]. No aplica el anti-doble por ID para no cambiar el
  /// contrato de esas pruebas; el flujo nuevo sí lo aplica.
  Future<void> valorarAsistente(
    int valoracion, {
    String? motivo,
    String? comentario,
  }) async {
    final id = _idPropuestaActual ?? _recomendacionIA?.propuestas.first.id;
    if (id == null || id.isEmpty) {
      return;
    }
    await _enviarValoracion(
      propuestaId: id,
      valoracion: valoracion,
      motivo: motivo,
      comentario: comentario,
    );
  }

  Future<void> _enviarValoracion({
    required String propuestaId,
    required int valoracion,
    String? motivo,
    String? comentario,
    bool respetarAntiDoble = false,
  }) async {
    if (_disposed ||
        (valoracion != -1 && valoracion != 1) ||
        _enviandoValoracion) {
      return;
    }
    if (respetarAntiDoble && _propuestaValoradaId == propuestaId) {
      _estadoValoracion = EstadoValoracionAsistente.registrada;
      _emit();
      return;
    }
    final criterios = propuestaActual?.criterios ?? const CriteriosOutfit();
    final motivoValido =
        motivo != null && motivosFeedbackPermitidos.contains(motivo)
        ? motivo
        : null;
    final texto = comentario?.trim() ?? '';
    final comentarioValido = texto.isEmpty
        ? null
        : (texto.length > longitudMaximaComentarioValoracion
              ? texto.substring(0, longitudMaximaComentarioValoracion)
              : texto);
    final contexto = <String, dynamic>{
      if (criterios.ocasion != null && criterios.ocasion!.isNotEmpty)
        'ocasion': criterios.ocasion!,
      if (criterios.clima != null && criterios.clima!.isNotEmpty)
        'clima': criterios.clima!,
      if (criterios.estilo != null && criterios.estilo!.isNotEmpty)
        'estilo': criterios.estilo!,
      'motivo': ?motivoValido,
      'comentario': ?comentarioValido,
    };

    _enviandoValoracion = true;
    _feedbackEstado = EstadoAccionAsistente.enviando;
    _feedbackMensaje = 'Enviando tu valoración…';
    _estadoValoracion = EstadoValoracionAsistente.enviando;
    _emit();
    final enviado = await _agentService.sendFeedback(
      propuestaId: propuestaId,
      valoracion: valoracion,
      contexto: contexto,
    );
    if (_disposed) {
      return;
    }
    _enviandoValoracion = false;
    _feedbackEstado = enviado
        ? EstadoAccionAsistente.enviado
        : EstadoAccionAsistente.error;
    _feedbackMensaje = enviado
        ? 'Gracias. Tu valoración tendrá en cuenta futuras sugerencias.'
        : 'No pudimos guardar tu valoración. Inténtalo de nuevo.';
    if (enviado) {
      _propuestaValoradaId = propuestaId;
      _estadoValoracion = EstadoValoracionAsistente.registrada;
      _limpiarPreparacion();
      // Preferencias cambiadas: la caché del agente ya no representa a la usuaria.
      _contextoSolicitado = null;
    } else {
      // Sin éxito NO se marca registrada: se conservan motivo y comentario
      // para un reintento seguro. Nunca se muestra éxito falso.
      _estadoValoracion = EstadoValoracionAsistente.error;
    }
    _emit();
  }

  /// Restablece solo los pesos personales del asistente; no toca prendas,
  /// guardados ni el historial de uso.
  Future<void> restablecerPreferencias() async {
    if (_resetEstado == EstadoAccionAsistente.enviando) {
      return;
    }
    _resetEstado = EstadoAccionAsistente.enviando;
    _resetMensaje = 'Restableciendo preferencias…';
    _emit();
    final ok = await _agentService.resetPreferences();
    if (_disposed) {
      return;
    }
    _resetEstado = ok
        ? EstadoAccionAsistente.enviado
        : EstadoAccionAsistente.error;
    _resetMensaje = ok
        ? 'Preferencias restablecidas. Tus prendas, outfits y perfil se '
              'conservan. Vuelve a consultar para ver el cambio.'
        : 'No pudimos restablecer las preferencias. Inténtalo de nuevo.';
    if (ok) {
      _contextoSolicitado = null;
    }
    _emit();
  }

  /// RF-326: deshace la última valoración de la usuaria autenticada.
  ///
  /// El backend recalcula los pesos sin borrar el historial. Esta acción NO
  /// toca la recomendación ni su instantánea: la tarjeta sigue visible con sus
  /// fotos y razones congeladas. Solo se limpia el estado de feedback (la
  /// valoración deshecha ya no está vigente) y se invalida la caché para que
  /// la próxima consulta refleje los pesos recalculados. Sin reintentos.
  Future<void> deshacerUltimaValoracion() async {
    if (_undoEstado == EstadoAccionAsistente.enviando) {
      return;
    }
    _undoEstado = EstadoAccionAsistente.enviando;
    _undoMensaje = 'Deshaciendo tu última valoración…';
    _emit();

    final deshecho = await _agentService.undoFeedback();
    if (_disposed) {
      return;
    }
    _undoEstado = deshecho
        ? EstadoAccionAsistente.enviado
        : EstadoAccionAsistente.error;
    _undoMensaje = deshecho
        ? 'Última valoración deshecha'
        : 'No pudimos deshacer tu valoración. Inténtalo de nuevo.';
    if (deshecho) {
      _feedbackEstado = EstadoAccionAsistente.inactivo;
      _feedbackMensaje = null;
      _contextoSolicitado = null;
      // TASK-022/FE: si la valoración deshecha es la de la recomendación
      // visible, se restaura el estado 1. Si falló el deshacer, se conserva
      // «registrada» para no permitir una segunda valoración del mismo ID.
      if (recomendacionYaValorada) {
        _propuestaValoradaId = null;
        _limpiarPreparacion();
        _estadoValoracion = EstadoValoracionAsistente.sinValorar;
      }
    }
    // `_recomendacionIA` y `_instantaneaIA` permanecen intactos.
    _emit();
  }

  /// Única propuesta visible. Nunca se recalcula al avanzar.
  OutfitProposal? get propuestaActual =>
      propuestas.isEmpty ? null : propuestas[_indiceAlternativa];

  /// RF-313/TASK-153: «Otra propuesta» regenera un outfit COMPLETO distinto
  /// del visible, sin repetir firmas ya vistas y respetando la prenda
  /// conservada si existe. No marca usos, no guarda y no planifica.
  void siguiente() {
    final generado = _engine.generarOpcionesNuevas(
      _contexto,
      semilla: _semilla,
      prendaFijadaId: _prendaFijadaId,
      excluir: _vistas,
      referencia: propuestaActual,
    );
    if (generado.outfits.isEmpty) {
      _avisoCambio = generado.explicacion;
      _emit();
      return;
    }
    final nueva = generado.outfits.first;
    _vistas.add(OutfitEngine.firmaCompleta(nueva));
    _resultado = GenerationResult(
      outfits: <OutfitProposal>[nueva],
      estado: generado.estado,
      explicacion: generado.explicacion,
    );
    _indiceAlternativa = 0;
    _avisoCambio = 'Regenerar outfit';
    _invalidarAlternativas();
    _emit();
  }

  /// RF-319: sustituye UNA pieza de la propuesta visible. No regenera, no
  /// guarda y no registra uso; el ancla nunca se ofrece como alternativa.
  void cambiarPiezaDelRol(RolPrenda rol, {int? posicion}) {
    final actual = propuestaActual;
    if (actual == null) {
      return;
    }
    final cambio = (posicion ?? 0) == 0
        ? _cambiarPiezaFn(
            actual,
            rol,
            List<Garment>.unmodifiable(_inventario.values),
            actual.criterios,
            _contexto.anclaId,
          )
        : _cambiarItemForzadoFn(
            actual,
            rol,
            posicion ?? 0,
            List<Garment>.unmodifiable(_inventario.values),
            actual.criterios,
            _contexto.anclaId,
          );
    final propuestasActuales = List<OutfitProposal>.from(propuestas);
    propuestasActuales[_indiceAlternativa] = cambio.propuesta;
    final anterior = _resultado!;
    _resultado = GenerationResult(
      outfits: propuestasActuales,
      estado: anterior.estado,
      faltantes: anterior.faltantes,
      explicacion: anterior.explicacion,
    );
    _avisoCambio = cambio.aviso;
    _hayCambios = true;
    if (cambio.sustituido) {
      // TASK-146: la prenda cambiada manualmente se conserva al recombinar.
      _prendaFijadaId = cambio.propuesta.itemEn(rol, posicion ?? 0)?.garmentId;
      _vistas.add(OutfitEngine.firmaCompleta(cambio.propuesta));
    }
    _invalidarAlternativas();
    _emit();
  }

  /// TASK-046/P19: quita SOLO la tarjeta indicada de la propuesta visible.
  /// No borra la prenda de M2, no cambia su disponibilidad, no toca el ancla,
  /// no registra uso y no recalcula la recomendación. La prenda sigue en el
  /// inventario y puede volver a proponerse en otra combinación.
  bool quitarItem(RolPrenda rol, int posicion) {
    final actual = propuestaActual;
    if (actual == null ||
        (rol == RolPrenda.accesorio &&
            posicion == 0 &&
            actual.roles[RolPrenda.accesorio] == _contexto.anclaId)) {
      return false;
    }
    final item = actual.itemEn(rol, posicion);
    if (item == null || item.garmentId == _contexto.anclaId) {
      return false;
    }
    final items = actual.items
        .where((pieza) => !(pieza.rol == rol && pieza.posicion == posicion))
        .toList(growable: false);
    final roles = Map<RolPrenda, String>.from(actual.roles);
    final restantes = items.where((pieza) => pieza.rol == rol).toList();
    if (restantes.isEmpty) {
      roles.remove(rol);
    } else {
      // La vista v1 (un ID por rol) debe seguir apuntando a una pieza real.
      roles[rol] = restantes.first.garmentId;
    }
    final propuestasActuales = List<OutfitProposal>.from(propuestas);
    propuestasActuales[_indiceAlternativa] = OutfitProposal(
      id: actual.id,
      roles: roles,
      fechaCivil: actual.fechaCivil,
      criterios: actual.criterios,
      versionReglas: actual.versionReglas,
      semilla: actual.semilla,
      puntaje: actual.puntaje,
      explicacion: actual.explicacion,
      compatibilidadClima: actual.compatibilidadClima,
      items: items,
      maquillaje: actual.maquillaje,
    );
    final anterior = _resultado!;
    _resultado = GenerationResult(
      outfits: propuestasActuales,
      estado: anterior.estado,
      faltantes: anterior.faltantes,
      explicacion: anterior.explicacion,
    );
    _avisoCambio = rol == RolPrenda.accesorio
        ? 'Accesorio quitado de esta propuesta. Tu prenda sigue en tu armario.'
        : 'Cartera quitada de esta propuesta. Tu prenda sigue en tu armario.';
    _hayCambios = true;
    if (_prendaFijadaId == item.garmentId) {
      _prendaFijadaId = null;
    }
    _invalidarAlternativas();
    _emit();
    return true;
  }

  /// TASK-024/Fase B: alternativas compatibles del rol indicado, en el mismo
  /// orden determinista del motor. Se calculan una sola vez por firma: un
  /// rebuild, el desplazamiento o girar el equipo no repiten la consulta.
  List<Garment> alternativasDelRol(RolPrenda rol, {int? posicion}) {
    final actual = propuestaActual;
    if (actual == null) {
      return const <Garment>[];
    }
    final firma = _firmaAlternativasPara(rol, actual, posicion);
    if (_rolAlternativas == rol &&
        _posicionAlternativas == posicion &&
        _firmaAlternativas == firma) {
      return _alternativasCache;
    }
    final calculadas = (posicion ?? 0) == 0
        ? _consultarAlternativasFn(
            actual,
            rol,
            List<Garment>.unmodifiable(_inventario.values),
            actual.criterios,
            _contexto.anclaId,
          )
        : _consultarAlternativasItemFn(
            actual,
            rol,
            posicion ?? 0,
            List<Garment>.unmodifiable(_inventario.values),
            actual.criterios,
            _contexto.anclaId,
          );
    _rolAlternativas = rol;
    _posicionAlternativas = posicion;
    _firmaAlternativas = firma;
    _alternativasCache = List<Garment>.unmodifiable(calculadas);
    return _alternativasCache;
  }

  /// Aplica una alternativa elegida visualmente. Devuelve `true` solo si la
  /// revalidación RF-320 aceptó el ID; si no, la propuesta queda intacta y no
  /// se publica un aviso de éxito. No guarda, planifica ni registra uso.
  bool aplicarAlternativa(RolPrenda rol, String prendaId, {int? posicion}) {
    final actual = propuestaActual;
    if (actual == null || prendaId.isEmpty) {
      return false;
    }
    final cambio = (posicion ?? 0) == 0
        ? _cambiarPiezaForzadoFn(
            actual,
            rol,
            List<Garment>.unmodifiable(_inventario.values),
            actual.criterios,
            _contexto.anclaId,
            prendaIdForzada: prendaId,
          )
        : _cambiarItemForzadoFn(
            actual,
            rol,
            posicion ?? 0,
            List<Garment>.unmodifiable(_inventario.values),
            actual.criterios,
            _contexto.anclaId,
            prendaIdForzada: prendaId,
          );
    if (!cambio.sustituido) {
      if (_avisoCambio != null) {
        _avisoCambio = null;
        _emit();
      }
      return false;
    }
    final propuestasActuales = List<OutfitProposal>.from(propuestas);
    propuestasActuales[_indiceAlternativa] = cambio.propuesta;
    final anterior = _resultado!;
    _resultado = GenerationResult(
      outfits: propuestasActuales,
      estado: anterior.estado,
      faltantes: anterior.faltantes,
      explicacion: anterior.explicacion,
    );
    _avisoCambio = cambio.aviso;
    _hayCambios = true;
    // TASK-146: la prenda elegida manualmente se conserva al recombinar.
    _prendaFijadaId = prendaId;
    _vistas.add(OutfitEngine.firmaCompleta(cambio.propuesta));
    _invalidarAlternativas();
    _emit();
    return true;
  }

  /// Comprueba obligatorios, roles, IDs reales, disponibilidad, clima, ocasión,
  /// estilo, ancla y duplicados antes de mostrar o aplicar una sugerencia.
  bool esPropuestaUsable(AgentProposalView propuesta) =>
      _propuestaUsableConValidador(propuesta, _validarRecomendacionFn);

  bool _propuestaUsableConValidador(
    AgentProposalView propuesta,
    ValidadorRecomendacion validador,
  ) {
    final actual = propuestaActual;
    if (actual == null || propuesta.propuestaIds.isEmpty) return false;
    try {
      final resultado = validador(
        idsRecomendados: propuesta.propuestaIds,
        inventario: List<Garment>.unmodifiable(_inventario.values),
        criterios: actual.criterios,
        anclaId: _contexto.anclaId,
        rolesActuales: actual.roles,
        maxAccesorios: _contexto.maxAccesorios,
      ).resultado;
      return resultado == ResultadoUsarRecomendacion.aplicable ||
          resultado == ResultadoUsarRecomendacion.yaAplicada;
    } catch (_) {
      return false;
    }
  }

  /// TASK-025/Fase C (P19): aplica la sugerencia COMPLETA del agente al outfit
  /// principal, solo si la validación pura la acepta. No guarda, no planifica,
  /// no registra uso, no toca `_recomendacionIA`, `_instantaneaIA`, las
  /// valoraciones ni el selector de Fase B. Un rechazo nunca aplica una parte.
  void usarRecomendacion(AgentProposalView propuesta) {
    final actual = propuestaActual;
    if (_disposed || actual == null || propuesta.propuestaIds.isEmpty) {
      return;
    }
    _ultimaPropuestaUsada = propuesta;
    _estadoUsarOutfit = EstadoUsarOutfit.aplicando;
    _emit();
    try {
      final validacion = _validarRecomendacionFn(
        idsRecomendados: propuesta.propuestaIds,
        inventario: List<Garment>.unmodifiable(_inventario.values),
        criterios: actual.criterios,
        anclaId: _contexto.anclaId,
        rolesActuales: actual.roles,
        maxAccesorios: _contexto.maxAccesorios,
      );
      switch (validacion.resultado) {
        case ResultadoUsarRecomendacion.aplicable:
          final aplicada = OutfitProposal(
            id: actual.id,
            roles: validacion.roles,
            items: validacion.items.isEmpty ? null : validacion.items,
            fechaCivil: actual.fechaCivil,
            criterios: actual.criterios,
            versionReglas: actual.versionReglas,
            semilla: actual.semilla,
            puntaje: actual.puntaje,
            explicacion: actual.explicacion,
            compatibilidadClima: actual.compatibilidadClima,
            maquillaje: actual.maquillaje,
          );
          final propuestasActuales = List<OutfitProposal>.from(propuestas)
            ..[_indiceAlternativa] = aplicada;
          final anterior = _resultado!;
          _resultado = GenerationResult(
            outfits: propuestasActuales,
            estado: anterior.estado,
            faltantes: anterior.faltantes,
            explicacion: anterior.explicacion,
          );
          _invalidarAlternativas();
          _hayCambios = true;
          _estadoUsarOutfit = EstadoUsarOutfit.aplicado;
        case ResultadoUsarRecomendacion.yaAplicada:
          _estadoUsarOutfit = EstadoUsarOutfit.yaAplicado;
        case ResultadoUsarRecomendacion.anclaIncompatible:
          _estadoUsarOutfit = EstadoUsarOutfit.anclaIncompatible;
        case ResultadoUsarRecomendacion.prendaNoDisponible:
          _estadoUsarOutfit = EstadoUsarOutfit.prendaNoDisponible;
        case ResultadoUsarRecomendacion.incompleta:
          _estadoUsarOutfit = EstadoUsarOutfit.incompleta;
      }
    } catch (_) {
      // Fallo técnico real: nunca se finge éxito ni se aplica una parte.
      _estadoUsarOutfit = EstadoUsarOutfit.falloTecnico;
    }
    _emit();
  }

  /// Acción explícita «Usar este outfit»: revalida inventario actual en backend
  /// con `POST /agent/apply`, repetir validación local y sólo entonces aplica.
  /// Backend no disponible o respuesta incompleta no produce una aplicación.
  Future<void> usarRecomendacionAsync(
    AgentProposalView propuesta,
    SavedOutfitService savedOutfitService,
  ) async {
    final actual = propuestaActual;
    if (_disposed ||
        actual == null ||
        _estadoUsarOutfit == EstadoUsarOutfit.aplicando ||
        savedOutfitService is! SavedOutfitApplyService ||
        !esPropuestaUsable(propuesta)) {
      return;
    }
    _ultimaPropuestaUsada = propuesta;
    _estadoUsarOutfit = EstadoUsarOutfit.aplicando;
    _emit();
    SavedOutfitApplication? aplicacion;
    try {
      aplicacion = await (savedOutfitService as SavedOutfitApplyService)
          .revalidarPropuesta(
            propuestaIds: List<String>.unmodifiable(propuesta.propuestaIds),
            contexto: _contextoParaAplicar(actual),
          );
    } catch (_) {
      aplicacion = null;
    }
    if (_disposed) return;
    final aplicadaBackend = aplicacion;
    if (aplicadaBackend == null) {
      _estadoUsarOutfit = EstadoUsarOutfit.falloTecnico;
      _emit();
      return;
    }
    // El conjunto actual pudo cambiar mientras esperábamos al backend.
    final idsRespuesta = aplicadaBackend.propuestaIds;
    final propuestaRespuesta = AgentProposalView(
      id: propuesta.id,
      propuestaIds: idsRespuesta,
      items: propuesta.items,
      explicacion: propuesta.explicacion,
      firmaLocalOriginal: propuesta.firmaLocalOriginal,
      razones: propuesta.razones,
    );
    if (!esPropuestaUsable(propuestaRespuesta)) {
      _estadoUsarOutfit = EstadoUsarOutfit.incompleta;
      _emit();
      return;
    }
    usarRecomendacion(propuestaRespuesta);
  }

  Future<void> reintentarUsarOutfitAsync(
    SavedOutfitService savedOutfitService,
  ) async {
    final propuesta = _ultimaPropuestaUsada;
    if (propuesta != null) {
      await usarRecomendacionAsync(propuesta, savedOutfitService);
    }
  }

  Map<String, Object?> _contextoParaAplicar(OutfitProposal actual) {
    final criterios = actual.criterios;
    return <String, Object?>{
      'modo': 'completo',
      'ocasion': criterios.ocasion,
      'clima': criterios.clima,
      'estilo': criterios.estilo,
      'color': null,
      'tipoCalzado': criterios.calzadoSolicitado ?? _contexto.tipoCalzado,
      'ancla': _contexto.anclaId,
      'prendaId': null,
      'prendasActuales': actual.items
          .map((item) => item.garmentId)
          .toList(growable: false),
      'incluirAccesorios': _contexto.incluirAccesorios,
      'incluirCartera': _contexto.incluirCartera,
      'incluirChaqueta': _contexto.incluirChaqueta,
      'tipoCartera': _contexto.tipoCartera,
      'maxAccesorios': _contexto.maxAccesorios,
      'estilos': _contexto.estilos,
      'ocasiones': _contexto.ocasiones,
      'patron': _contexto.patron,
    };
  }

  /// Reintento explícito de la MISMA propuesta; no recarga la tarjeta ni
  /// consulta de nuevo al agente.
  void reintentarUsarOutfit() {
    final propuesta = _ultimaPropuestaUsada;
    if (propuesta != null) {
      usarRecomendacion(propuesta);
    }
  }

  /// Una recomendación nueva (o una regeneración) descarta el aviso anterior.
  void _limpiarUsarOutfit() {
    _estadoUsarOutfit = EstadoUsarOutfit.inactivo;
    _ultimaPropuestaUsada = null;
  }

  /// Firma estable y barata con los datos que el motor usa. Sin red, BD, reloj
  /// ni azar: el mismo estado produce siempre la misma firma.
  String _firmaAlternativasPara(
    RolPrenda rol,
    OutfitProposal propuesta,
    int? posicion,
  ) {
    final roles =
        propuesta.items
            .map(
              (item) =>
                  '${item.rol.name}:${item.subtipo ?? ''}:${item.garmentId}@${item.posicion}',
            )
            .toList()
          ..sort();
    final prendas =
        _inventario.values
            .map((prenda) => '${prenda.id}:${_firma(prenda)}')
            .toList()
          ..sort();
    final criterios = propuesta.criterios;
    return <String>[
      propuesta.id,
      rol.name,
      '${posicion ?? 0}',
      '${propuesta.semilla}',
      '${propuesta.versionReglas}',
      criterios.ocasion ?? '',
      criterios.clima ?? '',
      criterios.estilo ?? '',
      criterios.calzadoSolicitado ?? '',
      anclaId ?? '',
      ...roles,
      ...prendas,
    ].join('|');
  }

  void _invalidarAlternativas() {
    _firmaAlternativas = null;
    _rolAlternativas = null;
    _posicionAlternativas = null;
    _alternativasCache = const <Garment>[];
  }

  bool _anclaInutilizable() {
    final id = _contexto.anclaId;
    if (id == null || id.isEmpty) {
      return false;
    }
    final prenda = _inventario[id];
    return prenda == null || !prenda.activa || !prenda.estaDisponible;
  }

  /// Foto firmada real del `Garment` original. Nunca se guarda en la propuesta.
  String? fotoDe(String prendaId) => _inventario[prendaId]?.photoUrl;

  /// Etiqueta legible de la prenda, sin ID técnico ni ruta de Storage.
  String etiquetaDe(String prendaId) {
    final prenda = _inventario[prendaId];
    if (prenda == null) {
      return 'Prenda';
    }
    return _etiquetaDeGarment(prenda);
  }

  static String _etiquetaDeGarment(Garment prenda) {
    final nombre = prenda.nombreEtiqueta?.trim() ?? '';
    return nombre.isNotEmpty
        ? nombre
        : GarmentFormState.etiqueta(prenda.categoria.trim().toLowerCase());
  }

  /// Etiqueta legible de la categoría guardada (RF-312), sin ID técnico.
  String categoriaDe(String prendaId) {
    final prenda = _inventario[prendaId];
    if (prenda == null) {
      return '';
    }
    return _categoriaDeGarment(prenda);
  }

  static String _categoriaDeGarment(Garment prenda) =>
      GarmentFormState.etiqueta(prenda.categoria.trim().toLowerCase());

  /// TASK-044: subtipo legible del accesorio (reloj, vincha, …), sin IDs.
  /// Las filas principales no lo muestran: solo accesorios y cartera.
  String subtipoDe(String prendaId) {
    final prenda = _inventario[prendaId];
    if (prenda == null) {
      return '';
    }
    return SubcategoriaCatalog.etiqueta(prenda.subcategoria);
  }

  /// Genera con la semilla fija de esta selección. El `await` cede un frame
  /// para que la interfaz pueda mostrar el estado de carga antes del cálculo.
  Future<void> generar() async {
    // TASK-020 (429): cualquier regeneración cambia la época. Si hay una
    // petición en vuelo su respuesta se descarta, pero `_enCurso` permanece
    // activo: ni `regenerar` ni `reproducir` pueden abrir una segunda.
    _generacion++;
    _estado = EstadoResultados.cargando;
    _resultado = null;
    _avisoCambio = null;
    _inventarioCambio = false;
    _indiceAlternativa = 0;
    // TASK-020 (corrección de estado): generar/reproducir/regenerar NO tocan
    // la recomendación ni su instantánea; solo una consulta explícita las
    // reemplaza. La caché sí se invalida para no reutilizar una firma ajena.
    _contextoSolicitado = null;
    _limpiarUsarOutfit();
    if (!_enCurso) {
      _cargandoIA = false;
      _notaIA = null;
      _falloConexionIA = false;
      _falloServidorIA = false;
    }
    _feedbackEstado = EstadoAccionAsistente.inactivo;
    _feedbackMensaje = null;
    _resetEstado = EstadoAccionAsistente.inactivo;
    _resetMensaje = null;
    _undoEstado = EstadoAccionAsistente.inactivo;
    _undoMensaje = null;
    _emit();
    await Future<void>.delayed(Duration.zero);
    if (_disposed) {
      return;
    }
    if (_anclaInutilizable()) {
      _resultado = GenerationResult(
        outfits: const <OutfitProposal>[],
        estado: EstadoGeneracion.sinCoincidencias,
        explicacion: mensajeAnclaNoDisponible,
      );
      _estado = EstadoResultados.anclaNoDisponible;
      _emit();
      return;
    }
    final fijada = _prendaFijadaId;
    final generado = fijada == null
        ? _engine.generate(_contexto, semilla: _semilla)
        : _engine.generarConservando(
            _contexto,
            prendaFijadaId: fijada,
            semilla: _semilla,
          );
    _resultado = generado;
    _resultadoOriginal = generado;
    _hayCambios = false;
    // Solo se excluye la propuesta mostrada; el resto queda para «Otra».
    if (generado.outfits.isNotEmpty) {
      _vistas.add(OutfitEngine.firmaCompleta(generado.outfits.first));
    }
    _estado = switch (generado.estado) {
      EstadoGeneracion.listo => EstadoResultados.listo,
      EstadoGeneracion.insuficiente => EstadoResultados.insuficiente,
      EstadoGeneracion.sinCoincidencias => EstadoResultados.sinCoincidencias,
    };
    _emit();
  }

  /// «Reproducir»: misma selección, misma semilla, mismas reglas. No guarda,
  /// no planifica y no cambia el armario.
  Future<void> reproducir() => generar();

  /// Contrato v6 §2: la generación consulta al agente automáticamente y usa su
  /// propuesta cuando responde. Si falla, conserva el motor local y expone un
  /// único aviso veraz. No crea botón independiente ni atribuye lo local al
  /// asistente. `generar()` permanece intacto como núcleo inyectable.
  Future<void> generarConAsistente() async {
    await generar();
    if (_disposed || _estado != EstadoResultados.listo) {
      return;
    }
    await mejorarConAsistente();
    if (_disposed) {
      return;
    }
    final propuesta = _instantaneaIA?.propuestas.isNotEmpty == true
        ? _instantaneaIA!.propuestas.first
        : null;
    if (propuesta != null) {
      usarRecomendacion(propuesta);
    }
  }

  /// Contrato v6 §3: vuelve a la combinación generada. No regenera, no cambia
  /// preferencias del agente, no guarda ni registra uso.
  void restablecerLook() {
    final original = _resultadoOriginal;
    if (_disposed || original == null || !_hayCambios) {
      return;
    }
    _resultado = original;
    _indiceAlternativa = 0;
    _hayCambios = false;
    _avisoCambio = null;
    // TASK-146: al volver al look original se suelta la prenda fijada.
    _prendaFijadaId = null;
    _invalidarAlternativas();
    _emit();
  }

  /// TASK-016: vuelve a generar con el inventario vigente. Fecha, ocasión,
  /// clima, calzado y decisiones de inclusión se conservan intactas.
  Future<void> regenerar() async {
    final inventario = wardrobe;
    if (inventario == null) {
      return;
    }
    final frescos = _elegiblesActuales();
    _contexto = OutfitContext(
      uid: _contexto.uid,
      fecha: _contexto.fecha,
      ocasion: _contexto.ocasion,
      clima: _contexto.clima,
      prendasElegibles: frescos,
      incluirAccesorios: _contexto.incluirAccesorios,
      incluirCartera: _contexto.incluirCartera,
      tipoCartera: _contexto.tipoCartera,
      tipoCalzado: _contexto.tipoCalzado,
      anclaId: _contexto.anclaId,
      accesoriosElegibles: _porCategoria(frescos, 'accesorios'),
      carterasElegibles: _porCategoria(frescos, 'carteras'),
      maxAccesorios: _contexto.maxAccesorios,
      incluirChaqueta: _contexto.incluirChaqueta,
      ocasiones: _contexto.ocasiones,
      estilos: _contexto.estilos,
      patron: _contexto.patron,
      incluirMaquillaje: _contexto.incluirMaquillaje,
    );
    _reconstruirInventario();
    await generar();
  }

  /// TASK-153: genera una combinación nueva conservando la prenda marcada y
  /// variando todo lo demás. Cada llamada excluye las ya vistas, así que se
  /// puede usar varias veces hasta agotar las combinaciones disponibles.
  Future<void> generarConservandoPrendaFijada() async {
    final fijada = _prendaFijadaId;
    if (fijada == null || _resultado == null) {
      return;
    }
    _estado = EstadoResultados.cargando;
    _avisoCambio = null;
    _emit();
    await Future<void>.delayed(Duration.zero);
    if (_disposed) {
      return;
    }
    final generado = _engine.generarOpcionesNuevas(
      _contexto,
      prendaFijadaId: fijada,
      semilla: _semilla,
      excluir: _vistas,
      referencia: propuestaActual,
    );
    _estado = EstadoResultados.listo;
    if (generado.outfits.isEmpty) {
      _avisoCambio = generado.explicacion;
      _emit();
      return;
    }
    final nueva = generado.outfits.first;
    _vistas.add(OutfitEngine.firmaCompleta(nueva));
    _resultado = GenerationResult(
      outfits: <OutfitProposal>[nueva],
      estado: generado.estado,
      explicacion: generado.explicacion,
    );
    _indiceAlternativa = 0;
    _hayCambios = true;
    _invalidarAlternativas();
    _emit();
  }

  List<Garment> _elegiblesActuales() {
    final inventario = wardrobe;
    if (inventario == null || inventario.uid != _contexto.uid) {
      return const <Garment>[];
    }
    return inventario.garments
        .where((prenda) => prenda.activa && prenda.estaDisponible)
        .toList(growable: false);
  }

  static List<Garment> _porCategoria(List<Garment> prendas, String categoria) =>
      prendas
          .where((prenda) => prenda.categoria.trim().toLowerCase() == categoria)
          .toList(growable: false);

  /// Firma de los campos que el motor usa. Detecta una edición que cambió
  /// criterios aunque el ID siga siendo el mismo.
  static String _firma(Garment prenda) => <String>[
    prenda.categoria,
    prenda.subcategoria ?? '',
    prenda.clima ?? '',
    prenda.color ?? '',
    prenda.colorDominante ?? '',
    prenda.estilo ?? '',
    prenda.disponibilidad,
    prenda.ocasiones.join(','),
  ].join('|');

  void _onWardrobeChanged() {
    if (_disposed) {
      return;
    }
    final actuales = {
      for (final prenda in _elegiblesActuales()) prenda.id: prenda,
    };
    final usados = propuestas.expand(
      (propuesta) => propuesta.items.map((item) => item.garmentId),
    );
    final cambio =
        usados.any((id) => !actuales.containsKey(id)) ||
        _contexto.prendasElegibles.any((prenda) {
          final vigente = actuales[prenda.id];
          return vigente == null || _firma(vigente) != _firma(prenda);
        });
    // TASK-020: si una prenda ya sugerida deja de estar disponible se avisa,
    // pero la instantánea se conserva hasta que la usuaria actualice.
    final sugerenciaAfectada =
        _instantaneaIA?.todosLosIds.any((id) => !actuales.containsKey(id)) ??
        false;
    var notificar = false;
    if (sugerenciaAfectada && !_avisoPrendaNoDisponible) {
      _avisoPrendaNoDisponible = true;
      notificar = true;
    }
    if (cambio) {
      // TASK-016 + TASK-020: el inventario también invalida la caché del
      // agente; una firma antigua no debe reutilizarse tras una baja/edición.
      _contextoSolicitado = null;
      if (!_inventarioCambio) {
        _inventarioCambio = true;
        notificar = true;
      }
    }
    if (notificar) {
      _emit();
    }
  }

  void _reconstruirInventario() {
    final inventario = <String, Garment>{};
    for (final prenda in <Garment>[
      ..._contexto.prendasElegibles,
      ..._contexto.accesoriosElegibles,
      ..._contexto.carterasElegibles,
    ]) {
      inventario.putIfAbsent(prenda.id, () => prenda);
    }
    _inventario = Map<String, Garment>.unmodifiable(inventario);
  }

  void _emit() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timerBloqueo?.cancel();
    _timerBloqueo = null;
    wardrobe?.removeListener(_onWardrobeChanged);
    super.dispose();
  }
}
