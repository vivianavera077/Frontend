import 'package:flutter/foundation.dart';
import 'package:stylemate/features/outfit/data/generate_outfit_service.dart';
import 'package:stylemate/features/outfit/data/location_provider.dart';
import 'package:stylemate/features/outfit/data/weather_normalizer.dart';
import 'package:stylemate/features/outfit/data/weather_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/tipo_calzado.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/models/subcategoria_catalog.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

/// Estados de la sugerencia opcional de clima (RF-304). Ninguno bloquea el
/// formulario: el error es informativo y la selección manual sigue vigente.
enum EstadoClima { idle, consultando, sugerido, manual, error }

/// Estado y acciones del asistente «Generar outfit» (RF-301/302/303).
///
/// Prepara la selección y el contexto local; no consulta endpoints, no simula
/// un motor y no genera outfits. Las prendas elegibles salen del
/// `WardrobeViewModel` de la sesión, que ya las lista para el UID autenticado.
class OutfitGenerationViewModel extends ChangeNotifier {
  OutfitGenerationViewModel({
    required this.uid,
    required this.wardrobe,
    LocationProvider? locationProvider,
    WeatherFetcher? weatherFetcher,
    GenerateOutfitPort? generateService,
    Garment? ancla,
  }) : _locationProvider =
           locationProvider ?? const GeolocatorLocationProvider(),
       _weatherFetcher = weatherFetcher ?? WeatherService(),
       _generateService = generateService ?? GenerateOutfitService() {
    wardrobe.addListener(_onWardrobeChanged);
    _syncEligibles();
    if (ancla != null) {
      setAncla(ancla);
    }
  }

  final String uid;
  final WardrobeViewModel wardrobe;
  final LocationProvider _locationProvider;
  final WeatherFetcher _weatherFetcher;
  final GenerateOutfitPort _generateService;

  DateTime? _fecha;
  String? _ocasion;
  String? _clima;
  List<Garment> _prendasElegibles = const <Garment>[];

  /// TASK-157: propuestas del endpoint y posición local (2..5) sin volver a
  /// llamar al backend hasta agotar las cinco.
  final List<OutfitProposal> _outfitsGenerados = <OutfitProposal>[];
  int _indiceRemoto = 0;
  bool _usandoRemotas = false;
  String? _avisoGeneracion;
  final Set<String> _firmasExcluidas = <String>{};

  /// RF-317/318: prenda principal elegida en P15. Viaja por ID en el contexto;
  /// el objeto se conserva solo para resolver nombre y foto sin consultar red.
  Garment? _ancla;
  String? _anclaId;
  bool _mostrarEstadoMotor = false;
  bool _disposed = false;

  EstadoClima _estadoClima = EstadoClima.idle;
  String? _sugerenciaClima;

  /// Última temperatura real recibida del clima; solo lectura para la tarjeta.
  double? _temperaturaConsultada;
  bool _incluirAccesorios = false;
  bool _incluirCartera = false;
  String? _tipoCartera;

  /// TASK-051/RF-505: sugerencia de maquillaje. Default `false`, sin relación
  /// con accesorio, cartera ni chaqueta; desactivada no bloquea nada.
  bool _incluirMaquillaje = false;

  /// Contrato v7: recomendar entre productos propios. Default `false`.
  bool _usarMaquillajePropio = false;

  /// TASK-040/F4: compuerta tri-state de chaqueta. `null` conserva el
  /// comportamiento de RF-308 (según clima); `false` excluye; `true` solo la
  /// incluye si existe una chaqueta real, activa, disponible y compatible.
  bool? _incluirChaqueta;

  /// RF-404: tope de accesorios. Default conservador 1; la UI puede pedir
  /// hasta 3. La cartera mantiene su control independiente (RF-306).
  int _maxAccesorios = 1;

  /// RF-307: `null` equivale a «Cualquiera». Solo se aceptan los seis IDs
  /// estables del catálogo de calzado de M2.
  String? _tipoCalzado;

  /// No existe un motor de recomendaciones en esta fase: es un dato honesto,
  /// no un error de red ni una promesa de resultados.
  bool get motorNoDisponible => true;

  bool get puedeContinuar => _clima != null;

  /// TASK-157: la lista remota está activa y se avanza en memoria.
  bool get usandoPropuestasRemotas => _usandoRemotas;

  /// Propuesta remota visible (1..5) o `null` si no hay lista activa.
  OutfitProposal? get propuestaRemotaActual =>
      _outfitsGenerados.isEmpty ? null : _outfitsGenerados[_indiceRemoto];

  /// Texto breve para la interfaz: «Opción 2 de 5».
  String get posicionRemota => _outfitsGenerados.isEmpty
      ? ''
      : 'Opción ${_indiceRemoto + 1} de ${_outfitsGenerados.length}';

  /// Aviso discreto del respaldo local o del agotamiento remoto.
  String? get avisoGeneracion => _avisoGeneracion;

  /// Texto único cuando el fallo no corresponde a una causa conocida: no se
  /// culpa a la usuaria ni se muestran códigos HTTP.
  static const String mensajeRespaldoLocal =
      'No pudimos conectar con el estilista IA, reintenta en un momento';

  /// TASK-201: mensajes honestos por causa. Nunca incluyen URL, token, código
  /// HTTP ni detalle técnico del servidor.
  static const String mensajeSinConexion =
      'No pudimos conectar con el estilista IA. Revisa tu conexión e inténtalo '
      'de nuevo.';
  static const String mensajeSinSesion =
      'Tu sesión venció. Vuelve a iniciar sesión para pedir recomendaciones.';
  static const String mensajeMotorNoConfigurado =
      'El estilista IA todavía no está configurado. Inténtalo más tarde.';
  static const String mensajeErrorServidor =
      'El estilista IA tuvo un problema. Inténtalo de nuevo en un momento.';

  /// Traduce la excepción controlada a un texto para la persona. El genérico
  /// queda solo para un fallo desconocido.
  static String mensajeParaFallo(GenerateOutfitException error) {
    if (error is GenerateOutfitSinConexion) {
      return mensajeSinConexion;
    }
    if (error is GenerateOutfitSinSesion) {
      return mensajeSinSesion;
    }
    if (error is GenerateOutfitNoConfigurado) {
      return mensajeMotorNoConfigurado;
    }
    if (error is GenerateOutfitErrorServidor) {
      return mensajeErrorServidor;
    }
    return mensajeRespaldoLocal;
  }

  /// Resuelve la prenda real por ID para la foto de la propuesta remota.
  Garment? prendaPorId(String id) {
    for (final prenda in _prendasElegibles) {
      if (prenda.id == id) {
        return prenda;
      }
    }
    return null;
  }

  /// RF-317/318: la franja del ancla no tiene control para quitarla en esta
  /// búsqueda; `limpiarAncla` solo existe para el reinicio de sesión.
  Garment? get ancla => _ancla;

  String? get anclaId => _ancla?.id;

  String? get etiquetaAncla {
    final prenda = _ancla;
    if (prenda == null) {
      return null;
    }
    final nombre = prenda.nombreEtiqueta?.trim() ?? '';
    return nombre.isNotEmpty
        ? nombre
        : GarmentFormState.etiqueta(prenda.categoria.trim().toLowerCase());
  }

  String? get fotoAncla => _ancla?.photoUrl;

  /// RF-318: lavandería, prestada, guardada por temporada o baja. El estado no
  /// se modifica automáticamente y jamás se generan outfits sin la prenda.
  bool get anclaNoDisponible =>
      _ancla != null && (!_ancla!.activa || !_ancla!.estaDisponible);

  bool get puedeGenerarConAncla => puedeContinuar && !anclaNoDisponible;

  void setAncla(Garment prenda) {
    if (prenda.id.trim().isEmpty) {
      return;
    }
    _ancla = prenda;
    _anclaId = prenda.id;
    _resolverAnclaVigente();
    _emit();
  }

  void limpiarAncla() {
    _ancla = null;
    _anclaId = null;
    _emit();
  }

  void _resolverAnclaVigente() {
    final id = _anclaId;
    if (id == null || wardrobe.uid != uid) {
      return;
    }
    for (final prenda in wardrobe.garments) {
      if (prenda.id == id) {
        _ancla = prenda;
        return;
      }
    }
  }

  bool get mostrarEstadoMotor => _mostrarEstadoMotor;

  WardrobeStatus get estadoArmario => wardrobe.status;

  /// TASK-016: evita que P18 y P11 lancen dos cargas sobre la misma instancia.
  bool get armarioCargado => wardrobe.cargaSolicitada;

  String? get errorArmario => wardrobe.errorMessage;

  DateTime? get fecha => _fecha;

  String? get ocasion => _ocasion;

  String? get clima => _clima;

  List<Garment> get prendasElegibles => _prendasElegibles;

  // --- RF-304: sugerencia opcional de clima -------------------------------

  EstadoClima get estadoClima => _estadoClima;

  String? get sugerenciaClima => _sugerenciaClima;

  /// Temperatura en °C de la última consulta real de clima (ubicación +
  /// Open-Meteo). `null` si todavía no se consultó: nunca se inventa.
  double? get temperaturaConsultada => _temperaturaConsultada;

  bool get puedeConfirmarSugerencia =>
      _estadoClima == EstadoClima.sugerido && _sugerenciaClima != null;

  /// Texto breve y no técnico, listo para un `Semantics(liveRegion: true)`.
  String get mensajeClima {
    switch (_estadoClima) {
      case EstadoClima.consultando:
        return 'Estamos pidiendo permiso para usar tu ubicación…';
      case EstadoClima.sugerido:
        final etiqueta = GenerationOptions.etiquetaClima(
          _sugerenciaClima ?? '',
        );
        return etiqueta.isEmpty
            ? ''
            : 'Sugerencia para tu zona: $etiqueta. Confírmala o elige otro clima.';
      case EstadoClima.manual:
        final etiqueta = GenerationOptions.etiquetaClima(_clima ?? '');
        return 'Ya elegiste $etiqueta: mantenemos tu elección.';
      case EstadoClima.error:
        return 'No pudimos obtener el clima de tu zona. Puedes elegirlo manualmente y continuar.';
      case EstadoClima.idle:
        return '';
    }
  }

  /// Único camino que pide permiso. Nunca se llama desde `initState`.
  ///
  /// Si ya hay un clima elegido no se consulta nada: la elección (manual o
  /// confirmada) prevalece siempre. Las coordenadas se usan como variables
  /// locales de esta petición y no se guardan en el ViewModel.
  Future<void> sugerirClimaPorUbicacion() async {
    if (_estadoClima == EstadoClima.consultando) {
      return;
    }
    _sugerenciaClima = null;
    _estadoClima = EstadoClima.consultando;
    _emit();

    if (_clima != null) {
      _estadoClima = EstadoClima.manual;
      _emit();
      return;
    }

    try {
      final ubicacion = await _locationProvider.ubicacionBajoDemanda();
      if (!ubicacion.ok) {
        _falloClima();
        return;
      }
      final latitud = ubicacion.latitud!;
      final longitud = ubicacion.longitud!;
      final lectura = await _weatherFetcher.obtenerClima(
        latitud: latitud,
        longitud: longitud,
        fecha: _fecha,
      );
      if (lectura == null) {
        _falloClima();
        return;
      }
      _temperaturaConsultada = lectura.temperatura;
      final id = WeatherNormalizer.normalizar(
        temperatura: lectura.temperatura,
        precipitacion: lectura.precipitacion,
        codigoWmo: lectura.codigoWmo,
      );
      if (id == null) {
        _falloClima();
        return;
      }
      _sugerenciaClima = id;
      _estadoClima = EstadoClima.sugerido;
      _emit();
    } catch (_) {
      _falloClima();
    }
  }

  /// Aplica la sugerencia solo si no hay ya un clima elegido.
  void confirmarSugerencia() {
    if (!puedeConfirmarSugerencia || _clima != null) {
      return;
    }
    _clima = _sugerenciaClima;
    _sugerenciaClima = null;
    _estadoClima = EstadoClima.idle;
    _mostrarEstadoMotor = false;
    _emit();
  }

  void cambiarManualmente() {
    if (_estadoClima == EstadoClima.idle) {
      return;
    }
    _sugerenciaClima = null;
    _estadoClima = EstadoClima.idle;
    _emit();
  }

  void _falloClima() {
    _sugerenciaClima = null;
    _estadoClima = EstadoClima.error;
    _emit();
  }

  // --- RF-305/306: inclusión de accesorios y cartera ---------------------

  bool get incluirAccesorios => _incluirAccesorios;

  bool get incluirCartera => _incluirCartera;

  /// `false` por defecto: el maquillaje es una mejora opcional (RF-505).
  bool get incluirMaquillaje => _incluirMaquillaje;

  /// Contrato v7: `false` entrega guía general, `true` pide productos propios.
  bool get usarMaquillajePropio => _usarMaquillajePropio;

  /// `null` por defecto: RF-308 decide según clima.
  bool? get incluirChaqueta => _incluirChaqueta;

  /// RF-404: 1 por defecto, 0..3 según lo que pida la UI.
  int get maxAccesorios => _maxAccesorios;

  String? get tipoCartera => _tipoCartera;

  String? get tipoCalzado => _tipoCalzado;

  String get etiquetaTipoCalzado => TipoCalzadoOptions.etiqueta(
    _tipoCalzado ?? TipoCalzadoOptions.cualquieraId,
  );

  /// Solo acepta el selector cerrado; nunca texto libre ni un tipo inventado.
  void setTipoCalzado(String id) {
    if (!TipoCalzadoOptions.esValido(id)) {
      return;
    }
    final preferencia = TipoCalzadoOptions.preferencia(id);
    if (preferencia == _tipoCalzado) {
      return;
    }
    _tipoCalzado = preferencia;
    _emit();
  }

  /// Elegibles derivados de las prendas propias, activas y disponibles ya
  /// calculadas: no se consulta BD ni se inventa ninguna pieza.
  List<Garment> get accesoriosElegibles => _porCategoria('accesorios');

  List<Garment> get carterasElegibles => _porCategoria('carteras');

  /// Tipos reales tomados de la `subcategoria` de las carteras de la usuaria.
  /// El ID se normaliza desde ese dato existente; sin datos no hay selector.
  List<GenerationOption> get tiposCartera {
    final vistos = <String>{};
    final opciones = <GenerationOption>[];
    for (final cartera in carterasElegibles) {
      final etiqueta = cartera.subcategoria?.trim() ?? '';
      if (etiqueta.isEmpty) {
        continue;
      }
      final id = MetadataMatcher.normalizar(etiqueta).replaceAll(' ', '_');
      if (id.isEmpty || !vistos.add(id)) {
        continue;
      }
      opciones.add(GenerationOption(id: id, etiqueta: etiqueta));
    }
    return List<GenerationOption>.unmodifiable(opciones);
  }

  String get etiquetaTipoCartera {
    final id = _tipoCartera;
    if (id == null) {
      return '';
    }
    for (final opcion in tiposCartera) {
      if (opcion.id == id) {
        return opcion.etiqueta;
      }
    }
    return '';
  }

  void setIncluirAccesorios(bool valor) {
    if (_incluirAccesorios == valor) {
      return;
    }
    _incluirAccesorios = valor;
    _emit();
  }

  /// TASK-051: interruptor independiente; no modifica complementos ni clima.
  void setIncluirMaquillaje(bool valor) {
    if (_incluirMaquillaje == valor) {
      return;
    }
    _incluirMaquillaje = valor;
    if (!valor) {
      _usarMaquillajePropio = false;
    }
    _emit();
  }

  /// Contrato v7: solo tiene efecto cuando `incluirMaquillaje` está activo.
  void setUsarMaquillajePropio(bool valor) {
    if (!_incluirMaquillaje || _usarMaquillajePropio == valor) {
      return;
    }
    _usarMaquillajePropio = valor;
    _emit();
  }

  /// TASK-040/F4: alterna la compuerta tri-state. Aceptar «Según el clima»
  /// vuelve a `null`; el motor consume el valor al generar.
  void setIncluirChaqueta(bool? valor) {
    if (_incluirChaqueta == valor) {
      return;
    }
    _incluirChaqueta = valor;
    _emit();
  }

  /// RF-404: solo acepta el rango acordado 0..3; fuera de él no cambia nada.
  void setMaxAccesorios(int valor) {
    final tope = valor < 0 ? 0 : (valor > 3 ? 3 : valor);
    if (_maxAccesorios == tope) {
      return;
    }
    _maxAccesorios = tope;
    _emit();
  }

  void setIncluirCartera(bool valor) {
    if (_incluirCartera == valor) {
      return;
    }
    _incluirCartera = valor;
    if (!valor) {
      _tipoCartera = null;
    }
    _emit();
  }

  /// Solo acepta IDs respaldados por datos reales; nunca texto libre.
  void setTipoCartera(String? id) {
    if (id == null) {
      if (_tipoCartera == null) {
        return;
      }
      _tipoCartera = null;
      _emit();
      return;
    }
    if (!tiposCartera.any((opcion) => opcion.id == id)) {
      return;
    }
    _tipoCartera = id;
    _emit();
  }

  List<Garment> _porCategoria(String categoriaId) => List<Garment>.unmodifiable(
    _prendasElegibles.where(
      (prenda) => prenda.categoria.trim().toLowerCase() == categoriaId,
    ),
  );

  /// TASK-040: equivalencia de ocasiones históricas **en memoria**. La prenda
  /// guardada conserva `diario`/`deporte`; solo la copia que viaja al contexto
  /// usa el ID canónico `salida_casual` para que la comparación no excluya una
  /// prenda real. No hay UPDATE, migración ni borrado de metadatos.
  List<Garment> _conOcasionesCanonicas(List<Garment> prendas) {
    final resultado = <Garment>[];
    for (final prenda in prendas) {
      final canonicas = GarmentFormState.ocasionesCanonicas(prenda.ocasiones);
      var cambio = canonicas.length != prenda.ocasiones.length;
      if (!cambio) {
        for (var i = 0; i < canonicas.length; i++) {
          if (canonicas[i] != prenda.ocasiones[i]) {
            cambio = true;
            break;
          }
        }
      }
      resultado.add(cambio ? prenda.copyWith(ocasiones: canonicas) : prenda);
    }
    return List<Garment>.unmodifiable(resultado);
  }

  /// Instantánea inmutable del estado enviado al futuro motor.
  OutfitContext get contexto => OutfitContext(
    uid: uid,
    fecha: _fecha,
    ocasion: _ocasion,
    clima: _clima,
    prendasElegibles: _conOcasionesCanonicas(_prendasElegibles),
    anclaId: _ancla?.id,
    incluirAccesorios: _incluirAccesorios,
    incluirCartera: _incluirCartera,
    tipoCartera: _tipoCartera,
    tipoCalzado: _tipoCalzado,
    accesoriosElegibles: accesoriosElegibles,
    carterasElegibles: carterasElegibles,
    maxAccesorios: _maxAccesorios,
    incluirChaqueta: _incluirChaqueta,
    estilos: _estilosParaAgente,
    patron: _patronParaAgente,
    incluirMaquillaje: _incluirMaquillaje,
    usarMaquillajePropio: _usarMaquillajePropio,
  );

  /// TASK-044: los estilos de la prenda anclada (varios IDs separados por
  /// coma) llegan al agente como `estilos[]`; sin ancla se derivan de las
  /// prendas elegibles que declaran un estilo del catálogo.
  List<String> get _estilosParaAgente {
    final fuente = _ancla != null ? <Garment>[_ancla!] : _prendasElegibles;
    final valores = <String>{};
    for (final prenda in fuente) {
      valores.addAll(prenda.estilosIds);
    }
    return ProfilePreferenceCatalog.normalizeEstilos(valores);
  }

  /// TASK-044: el estampado guardado en `subcategoria` de una categoría base
  /// viaja al agente como `patron` (campo v2 aditivo, sin migración nueva).
  String? get _patronParaAgente {
    final candidatas = _ancla != null ? <Garment>[_ancla!] : _prendasElegibles;
    for (final prenda in candidatas) {
      final id = SubcategoriaCatalog.canonico(prenda.patron ?? '');
      if (SubcategoriaCatalog.esPatron(id)) {
        return id;
      }
    }
    return null;
  }

  /// Payload preparado para el motor con la compuerta tri-state incluida.
  /// `toPayload()` ya conserva los campos v2 en `OutfitContext`.
  Map<String, Object?> get payloadConChaqueta =>
      contexto.toPayloadConChaqueta(_incluirChaqueta);

  /// La fecha es opcional y se conserva tal cual (sin normalizar ni convertir).
  void setFecha(DateTime? fecha) {
    _fecha = fecha;
    _mostrarEstadoMotor = false;
    _emit();
  }

  /// Se corrigió la grafía del encargo (`setOcxasion` → `setOcasion`).
  /// Un ID fuera del catálogo se ignora: nunca se acepta texto libre.
  void setOcasion(String id) {
    if (!GenerationOptions.esOcasionValida(id)) {
      return;
    }
    _ocasion = id;
    _mostrarEstadoMotor = false;
    _emit();
  }

  void setClima(String id) {
    if (!GenerationOptions.esClimaValido(id)) {
      return;
    }
    _clima = id;
    _sugerenciaClima = null;
    _estadoClima = EstadoClima.idle;
    _mostrarEstadoMotor = false;
    _emit();
  }

  /// Única acción del botón «Buscar opciones»: revela el aviso honesto.
  /// Sin llamadas de red, spinner ni resultados ficticios.
  void buscarOpciones() {
    if (!puedeGenerarConAncla) {
      return;
    }
    _mostrarEstadoMotor = true;
    _emit();
  }

  /// TASK-157: pide cinco propuestas al endpoint. Devuelve `false` (con aviso
  /// discreto) si el backend no está configurado o falla; la pantalla conserva
  /// entonces el motor local.
  Future<bool> generarPropuestasRemotas() async {
    try {
      final respuesta = await _generateService.generar(
        clima: _clima,
        estilo: _estilosParaAgente,
        excluirFirmas: _firmasExcluidas,
      );
      final propuestas = _mapearPropuestas(respuesta);
      _outfitsGenerados
        ..clear()
        ..addAll(propuestas);
      _indiceRemoto = 0;
      _usandoRemotas = true;
      _avisoGeneracion = null;
      _emit();
      return true;
    } on GenerateOutfitException catch (error) {
      _usandoRemotas = false;
      _outfitsGenerados.clear();
      _indiceRemoto = 0;
      _avisoGeneracion = mensajeParaFallo(error);
      _emit();
      return false;
    }
  }

  /// TASK-157: avanza a la propuesta 2..5 SIN llamar al backend. Solo al
  /// rechazar la quinta pide cinco nuevas (con las firmas ya vistas excluidas).
  Future<void> siguientePropuestaRemota() async {
    if (!_usandoRemotas || _outfitsGenerados.isEmpty) {
      return;
    }
    if (_indiceRemoto < _outfitsGenerados.length - 1) {
      _indiceRemoto++;
      _emit();
      return;
    }
    for (final propuesta in _outfitsGenerados) {
      _firmasExcluidas.add(OutfitEngine.firmaCompleta(propuesta));
    }
    try {
      final respuesta = await _generateService.generar(
        clima: _clima,
        estilo: _estilosParaAgente,
        excluirFirmas: _firmasExcluidas,
      );
      final propuestas = _mapearPropuestas(respuesta);
      _outfitsGenerados
        ..clear()
        ..addAll(propuestas);
      _indiceRemoto = 0;
      _avisoGeneracion = null;
      _emit();
    } on GenerateOutfitException {
      _avisoGeneracion = 'No pudimos traer más propuestas.';
      _emit();
    }
  }

  /// Cierra la lista remota sin inventar resultados.
  void cerrarPropuestasRemotas() {
    _usandoRemotas = false;
    _outfitsGenerados.clear();
    _indiceRemoto = 0;
    _emit();
  }

  /// Convierte las propuestas del contrato en [OutfitProposal] con IDs reales
  /// del inventario de la sesión. Un ID desconocido o un conjunto que mezcle
  /// vestido con blusa/inferior activa el respaldo local.
  List<OutfitProposal> _mapearPropuestas(GenerateOutfitRespuesta respuesta) {
    final propuestas = <OutfitProposal>[];
    for (final remota in respuesta.propuestas) {
      final propuesta = _aPropuesta(remota);
      if (propuesta == null) {
        throw const GenerateOutfitErrorServidor();
      }
      propuestas.add(propuesta);
    }
    return List<OutfitProposal>.unmodifiable(propuestas);
  }

  OutfitProposal? _aPropuesta(GenerateOutfitPropuesta remota) {
    final porId = <String, Garment>{
      for (final prenda in _prendasElegibles) prenda.id: prenda,
    };
    final roles = <RolPrenda, String>{};
    final items = <ItemPropuesta>[];
    final conteo = <RolPrenda, int>{};
    for (final pieza in remota.prendas) {
      final prenda = porId[pieza.garmentId];
      if (prenda == null) {
        return null;
      }
      final rol = _rolDesdeTexto(pieza.rol) ?? OutfitEngine.rolDe(prenda);
      if (rol == null) {
        return null;
      }
      if (rol != RolPrenda.accesorio && roles.containsKey(rol)) {
        return null;
      }
      final posicion = conteo[rol] ?? 0;
      conteo[rol] = posicion + 1;
      items.add(
        ItemPropuesta(
          rol: rol,
          garmentId: prenda.id,
          subtipo: rol == RolPrenda.accesorio
              ? SubcategoriaCatalog.etiqueta(prenda.subcategoria)
              : null,
          posicion: posicion,
        ),
      );
      roles.putIfAbsent(rol, () => prenda.id);
    }
    // Regla dura TASK-146: el vestido ocupa el cuerpo completo.
    if (roles.containsKey(RolPrenda.vestido) &&
        (roles.containsKey(RolPrenda.superior) ||
            roles.containsKey(RolPrenda.inferior))) {
      return null;
    }
    final estilos = _estilosParaAgente;
    return OutfitProposal(
      id: remota.id,
      roles: roles,
      items: items,
      fechaCivil: contexto.fechaCivil,
      criterios: CriteriosOutfit(
        clima: _clima,
        estilo: estilos.isEmpty ? null : estilos.first,
      ),
      versionReglas: REGLA_VERSION,
      semilla: OutfitEngine.semillaPara(contexto),
      puntaje: 0,
      explicacion: remota.explicacion,
      compatibilidadClima: CompatibilidadClima.neutra,
    );
  }

  static RolPrenda? _rolDesdeTexto(String texto) {
    final normalizado = texto.trim().toLowerCase();
    for (final rol in RolPrenda.values) {
      if (rol.name == normalizado) {
        return rol;
      }
    }
    return null;
  }

  void editarSeleccion() {
    if (!_mostrarEstadoMotor) {
      return;
    }
    _mostrarEstadoMotor = false;
    _emit();
  }

  /// Reintento del estado de error de la lista propia, sin salir de P18.
  Future<void> reintentarCarga() => wardrobe.load();

  /// TASK-016 (corrección): vuelve a derivar las elegibles del inventario ya
  /// recargado. Se invoca después de `await reloadIfInvalid()` y justo antes
  /// de construir el `OutfitContext`, para que nunca viaje una instantánea
  /// capturada durante la carga. No toca fecha/ocasión/clima/calzado.
  Future<void> sincronizarInventario() async {
    _syncEligibles();
    _emit();
  }

  void _onWardrobeChanged() {
    _syncEligibles();
    _emit();
  }

  void _syncEligibles() {
    // Si el proveedor de las prendas no es la sesión actual, no se exponen
    // prendas: fallar cerrado evita cruzar cuentas aunque el servicio cambie.
    final elegibles = wardrobe.uid == uid
        ? wardrobe.garments
              .where((prenda) => prenda.activa && prenda.estaDisponible)
              .toList(growable: false)
        : const <Garment>[];
    _prendasElegibles = List<Garment>.unmodifiable(elegibles);
    // TASK-016: la prenda ancla también se resuelve del inventario vigente; si
    // cambió su disponibilidad mientras P18 está abierto, aparece el aviso.
    _resolverAnclaVigente();
  }

  void _emit() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    wardrobe.removeListener(_onWardrobeChanged);
    super.dispose();
  }
}

/// TASK-040/F4: extensión de solo lectura sobre `toPayload()`. `OutfitContext`
/// ya conserva `incluirChaqueta` y `maxAccesorios`; este método mantiene la
/// clave plana que consumían las pruebas y los contratos anteriores.
extension ContextoConChaqueta on OutfitContext {
  Map<String, Object?> toPayloadConChaqueta(bool? incluirChaqueta) =>
      <String, Object?>{...toPayload(), 'incluirChaqueta': incluirChaqueta};
}
