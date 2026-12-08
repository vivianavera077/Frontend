import 'package:flutter/foundation.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/stats/data/stats_service.dart';
import 'package:stylemate/features/stats/models/stats_models.dart';

/// Estados de P23 con carga, vacío pedagógico, error y reintento.
enum EstadoCargaEstadisticas { cargando, listo, vacio, error }

/// ViewModel de P23. El filtro solo elige la ventana civil; el servicio trae
/// agregados ya calculados por el backend para la cuenta del JWT.
///
/// «Guardar», «planificar» y «usar» siguen siendo acciones distintas: este VM
/// nunca mezcla planes con eventos ni calcula cifras en el dispositivo.
class EstadisticasViewModel extends ChangeNotifier {
  EstadisticasViewModel({required this.service, String? hoy})
    : _hoy = hoy ?? FechaCivil.aTexto(FechaCivil.hoy()) {
    _periodo = PeriodoStats.preset(TipoPeriodoStats.treinta, hoy: _hoy);
    historialUsoActualizacion.addListener(_onUsoActualizado);
  }

  final StatsService service;

  /// Fecha civil local del dispositivo. Se inyecta en pruebas para que la
  /// ventana «Últimos N días» sea reproducible sin depender del reloj.
  final String _hoy;

  TipoPeriodoStats _tipo = TipoPeriodoStats.treinta;
  late PeriodoStats _periodo;
  String _desdePersonalizado = '';
  String _hastaPersonalizado = '';
  StatsSnapshot? _snapshot;
  EstadoCargaEstadisticas _estado = EstadoCargaEstadisticas.cargando;
  String? _mensajeError;
  String? _mensajeValidacion;
  DateTime? _consultadoEn;
  bool _datosAnteriores = false;
  bool _enCurso = false;
  bool _actualizacionPendiente = false;
  bool _refrescando = false;
  bool _editandoPersonalizado = false;
  int _solicitud = 0;
  bool _disposed = false;

  TipoPeriodoStats get tipo => _tipo;
  PeriodoStats get periodo => _periodo;
  String get periodoVisible => _periodo.etiquetaVisible;
  String get desdePersonalizado => _desdePersonalizado;
  String get hastaPersonalizado => _hastaPersonalizado;
  String get hoy => _hoy;
  StatsSnapshot? get snapshot => _snapshot;
  EstadoCargaEstadisticas get estado => _estado;
  String? get mensajeError => _mensajeError;
  String? get mensajeValidacion => _mensajeValidacion;
  bool get refrescando => _refrescando;
  bool get datosAnteriores => _datosAnteriores;
  bool get esPersonalizado => _tipo == TipoPeriodoStats.personalizado;

  /// TASK-144: el recuadro de fechas solo está abierto mientras se edita. Al
  /// aplicar un rango válido se oculta y queda el resumen del periodo.
  bool get editandoPersonalizado => _editandoPersonalizado;

  String? get validacionPersonalizado => ValidadorPeriodoStats.personalizado(
    desde: _desdePersonalizado,
    hasta: _hastaPersonalizado,
    hoy: _hoy,
  );

  bool get puedeAplicar => validacionPersonalizado == null;

  String get actualizadoTexto {
    final marca = StatsFecha.marca(_snapshot?.actualizadoEn);
    if (marca != null) {
      return 'Actualizado el $marca';
    }
    final consulta = _consultadoEn ?? DateTime.now();
    return 'Actualizado el ${StatsFecha.marcaDeConsulta(consulta)} '
        '(hora de consulta)';
  }

  void _emit() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    historialUsoActualizacion.removeListener(_onUsoActualizado);
    super.dispose();
  }

  /// Al cerrar sesión o cambiar de cuenta no queda ninguna cifra de la
  /// identidad anterior. La consulta solo se reanuda con el JWT nuevo.
  void limpiarPorCambioDeCuenta() {
    _solicitud++;
    _snapshot = null;
    _consultadoEn = null;
    _estado = EstadoCargaEstadisticas.cargando;
    _mensajeError = null;
    _mensajeValidacion = null;
    _datosAnteriores = false;
    _enCurso = false;
    _refrescando = false;
    _editandoPersonalizado = false;
    _emit();
  }

  /// Apertura de la sección: una sola consulta, sin cifras provisionales.
  Future<void> cargar() async {
    if (_disposed || _enCurso || _snapshot != null) {
      return;
    }
    await _consultar(inicial: true);
  }

  Future<void> seleccionarPreset(TipoPeriodoStats tipo) async {
    if (_disposed || tipo == TipoPeriodoStats.personalizado) {
      return;
    }
    if (_tipo == tipo && !_enCurso) {
      return;
    }
    _tipo = tipo;
    _periodo = PeriodoStats.preset(tipo, hoy: _hoy);
    _mensajeValidacion = null;
    _editandoPersonalizado = false;
    _emit();
    await _consultar();
  }

  /// Tocar «Personalizado» prepara los campos pero NO redibuja cifras hasta
  /// que el rango se aplica, de modo que el periodo visible siga siendo válido.
  ///
  /// TASK-144: si el recuadro se había ocultado al aplicar, vuelve a abrirse
  /// con las fechas vigentes precargadas; la lógica de consulta no cambia.
  void seleccionarPersonalizado() {
    if (_disposed || _editandoPersonalizado) {
      return;
    }
    if (_tipo != TipoPeriodoStats.personalizado) {
      _desdePersonalizado = _periodo.desde;
      _hastaPersonalizado = _periodo.hasta;
    }
    _tipo = TipoPeriodoStats.personalizado;
    _editandoPersonalizado = true;
    _mensajeValidacion = null;
    _emit();
  }

  void cambiarDesde(String valor) {
    _desdePersonalizado = valor.trim();
    _mensajeValidacion = null;
    _emit();
  }

  void cambiarHasta(String valor) {
    _hastaPersonalizado = valor.trim();
    _mensajeValidacion = null;
    _emit();
  }

  Future<void> aplicarPersonalizado() async {
    if (_disposed || _enCurso) {
      return;
    }
    final error = validacionPersonalizado;
    if (error != null) {
      // Se conserva el último periodo válido y no se pintan cifras del inválido.
      _mensajeValidacion = error;
      _emit();
      return;
    }
    _mensajeValidacion = null;
    _tipo = TipoPeriodoStats.personalizado;
    _periodo = PeriodoStats.personalizado(
      desde: _desdePersonalizado,
      hasta: _hastaPersonalizado,
    );
    // TASK-144: el rango válido queda resumido; el recuadro se oculta hasta
    // que la usuaria vuelva a pulsar «Personalizado».
    _editandoPersonalizado = false;
    _emit();
    await _consultar();
  }

  void _onUsoActualizado() {
    if (_disposed) return;
    if (_enCurso) {
      _actualizacionPendiente = true;
      return;
    }
    _consultar();
  }

  /// Refresco explícito con el mismo filtro: conserva los valores ya cargados
  /// bajo «Actualizando…» y deshabilita el botón mientras llega la respuesta.
  Future<void> actualizar() async {
    if (_disposed || _enCurso) {
      return;
    }
    await _consultar();
  }

  Future<void> reintentar() => actualizar();

  Future<void> _consultar({bool inicial = false}) async {
    if (_disposed || _enCurso) {
      return;
    }
    _enCurso = true;
    _actualizacionPendiente = false;
    if (inicial) {
      _estado = EstadoCargaEstadisticas.cargando;
      _snapshot = null;
    } else {
      _refrescando = true;
    }
    _mensajeError = null;
    _emit();

    final id = ++_solicitud;
    final consulta = _periodo.consulta;
    try {
      final dato = await service.cargar(
        desde: consulta['desde'] ?? '',
        hasta: consulta['hasta'] ?? '',
        hoy: _hoy,
      );
      if (_disposed || id != _solicitud) {
        return;
      }
      _snapshot = dato;
      _consultadoEn = DateTime.now();
      _datosAnteriores = false;
      _estado = dato.sinUsos
          ? EstadoCargaEstadisticas.vacio
          : EstadoCargaEstadisticas.listo;
    } on StatsServiceException catch (error) {
      if (_disposed || id != _solicitud) {
        return;
      }
      _mensajeError = error.message;
      _datosAnteriores = !error.sesionVencida && _snapshot != null;
      if (error.sesionVencida) {
        _snapshot = null;
        _consultadoEn = null;
      }
      _estado = EstadoCargaEstadisticas.error;
    } catch (_) {
      if (_disposed || id != _solicitud) {
        return;
      }
      _mensajeError = StatsMessages.generic;
      _datosAnteriores = _snapshot != null;
      _estado = EstadoCargaEstadisticas.error;
    } finally {
      if (!_disposed && id == _solicitud) {
        _enCurso = false;
        _refrescando = false;
        _emit();
        if (_actualizacionPendiente) {
          _actualizacionPendiente = false;
          _consultar();
        }
      }
    }
  }
}
