import 'dart:async' show Timer;

import 'package:flutter/foundation.dart' show kIsWeb;
// TASK-009: `flutter.Icons` evita el icono incorrecto de `material_ui`.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/config/app_config.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_action_toolbar.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';
import 'package:stylemate/core/widgets/stylemate_empty_state.dart';
import 'package:stylemate/core/widgets/stylemate_expandable_section.dart';
import 'package:stylemate/core/widgets/stylemate_header.dart';
import 'package:stylemate/core/widgets/stylemate_loading.dart';
import 'package:stylemate/core/widgets/stylemate_option_group.dart';
import 'package:stylemate/core/widgets/stylemate_outfit_flatlay.dart';
import 'package:stylemate/core/widgets/stylemate_overlays.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart'
    show mensajeAnclaNoDisponible, mensajeSinSustituto;
import 'package:stylemate/features/outfit/models/cero_resultado.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/models/tipo_calzado.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

/// P19 — resultados del generador (RF-307/308/309/310).
///
/// Galería editorial asimétrica con las prendas como protagonista y acciones
/// compactas (cambiar/quitar/guardar/valorar). La foto se resuelve desde el
/// `Garment` original por ID; aquí no aparecen IDs, rutas de Storage ni
/// mensajes de depuración.
class OutfitResultsScreen extends StatefulWidget {
  OutfitResultsScreen({
    super.key,
    required this.argumentos,
    OutfitResultsViewModel? viewModel,
    this.onCambiarPreferencia,
    this.onVolverAlArmario,
    this.onVolverAlInicio,
    this.onRegistrarAccesorio,
    this.wardrobeViewModel,
    SavedOutfitService? savedOutfitService,
    OutfitSaveController? saveController,
    this.onVerGuardados,
    this.onVerEstadoPrenda,
    AgentRecommendationPort? agentService,
    bool? showSourceIndicator,
    Future<String> Function(String fotoPath)? resolverFotoMaquillaje,
  }) : viewModel =
           viewModel ??
           OutfitResultsViewModel(
             contexto: argumentos.contexto,
             semilla: argumentos.semilla,
             wardrobe: wardrobeViewModel,
             agentService: agentService,
             resolverFotoMaquillaje: resolverFotoMaquillaje,
           ),
       saveController =
           saveController ??
           OutfitSaveController(
             service: savedOutfitService ?? DefaultSavedOutfitService(),
             uid: argumentos.contexto.uid,
           ),
       showSource = showSourceIndicator ?? AppConfig.showSource;

  final OutfitResultadosArgumentos argumentos;
  final OutfitResultsViewModel viewModel;

  /// TASK-020: por defecto `AppConfig.showSource` (false en producción). El
  /// parámetro opcional solo permite probar el chip sin recompilar con
  /// `--dart-define`; no altera la lógica de recomendación ni la navegación.
  final bool showSource;

  /// RF-314: controlador propio, inyectable; no altera la generación (TASK-017).
  final OutfitSaveController saveController;

  /// Acceso a P20 sin rediseñar la navegación inferior.
  final VoidCallback? onVerGuardados;
  final VoidCallback? onCambiarPreferencia;
  final VoidCallback? onVolverAlArmario;

  /// TASK-085: confirmación tras guardar. A la ruta principal directa, sin
  /// apilar otra copia del shell ni del generador.
  final VoidCallback? onVolverAlInicio;

  /// RF-406: abre el flujo M2 existente (cámara/galería → registro) desde el
  /// vacío del selector de accesorio. No crea ruta nueva: el retorno conserva
  /// la propuesta, el ancla, la recomendación y la selección de P18.
  final Future<void> Function()? onRegistrarAccesorio;

  /// RF-318: vuelve a la ficha P15 desde el aviso de ancla no disponible.
  final VoidCallback? onVerEstadoPrenda;

  /// TASK-016: mismo inventario que P11/P18 para avisar si las propuestas
  /// dejaron de ser válidas tras una mutación.
  final WardrobeViewModel? wardrobeViewModel;

  @override
  State<OutfitResultsScreen> createState() => _OutfitResultsScreenState();
}

class _OutfitResultsScreenState extends State<OutfitResultsScreen>
    with SingleTickerProviderStateMixin {
  final Map<(RolPrenda, int), FocusNode> _nodosCambio =
      <(RolPrenda, int), FocusNode>{};
  AnimationController? _controladorSheet;

  /// TASK-029/v2: D3′ revoca el cierre de la franja. La confirmación sigue
  /// visible hasta que la usuaria elige «Ver outfit guardado» (P20) o
  /// «Crear otro outfit» (`pop()` a P18).
  EstadoGuardado _estadoGuardadoPrevio = EstadoGuardado.listo;

  bool _mostrarAvisoOriginal = false;
  Timer? _timerAvisoOriginal;

  /// RF-405: aviso honesto cuando la revalidación rechaza el ID elegido.
  String? _avisoRechazo;

  AgentRecommendation? _recomendacionAnunciada;
  bool _anunciarExitoAsistente = false;

  /// Contrato v6 §3: el panel «¿Por qué este look?» empieza cerrado.
  bool _expandirPorQue = false;

  final FocusNode _nodoVerGuardados = FocusNode(
    debugLabel: 'ver-outfit-guardado',
  );
  final FocusNode _nodoAsistente = FocusNode(debugLabel: 'bloque-asistente');

  /// TASK-022/FE: el motivo y el valor viven en el ViewModel. Aquí solo se
  /// mantiene el controlador del campo para no perder lo escrito al repintar.
  final TextEditingController _comentarioController = TextEditingController();

  String? _notaOpcionales;

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onChanged);
    widget.saveController.addListener(_onChanged);
    _estadoGuardadoPrevio = widget.saveController.estado;
    widget.viewModel.generarConAsistente();
  }

  void _onChanged() {
    if (!mounted) {
      return;
    }
    final recomendacion = widget.viewModel.recomendacionIA;
    if (recomendacion != null && _recomendacionAnunciada == null) {
      _anunciarExitoAsistente = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() => _anunciarExitoAsistente = false);
        }
      });
    }
    _recomendacionAnunciada = recomendacion;
    final pendiente = widget.viewModel.comentarioPreparado;
    if ((pendiente == null || pendiente.isEmpty) &&
        _comentarioController.text.isNotEmpty) {
      _comentarioController.clear();
    }
    final estadoGuardado = widget.saveController.estado;
    final confirmacionNueva =
        estadoGuardado == EstadoGuardado.guardado &&
        _estadoGuardadoPrevio != EstadoGuardado.guardado;
    _estadoGuardadoPrevio = estadoGuardado;
    if (confirmacionNueva) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            widget.saveController.estado != EstadoGuardado.guardado) {
          return;
        }
        showStyleMateSnackBar(
          context,
          'Look guardado.',
          key: const ValueKey<String>('snackbar-look-guardado'),
          duration: const Duration(seconds: 10),
          actions: [
            _accionConfirmacion(
              'Volver al inicio',
              'volver-al-inicio',
              _volverAlInicio,
            ),
            _accionConfirmacion(
              'Seguir creando',
              'seguir-creando',
              _volverAGenerarOutfit,
            ),
            _accionConfirmacion(
              'Ver outfit guardado',
              'ver-guardados',
              _verGuardados,
            ),
          ],
        );
      });
    }
    setState(() {});
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onChanged);
    widget.saveController.removeListener(_onChanged);
    _comentarioController.dispose();
    _nodoVerGuardados.dispose();
    _nodoAsistente.dispose();
    _timerAvisoOriginal?.cancel();
    _timerAvisoOriginal = null;
    for (final nodo in _nodosCambio.values) {
      nodo.dispose();
    }
    _controladorSheet?.dispose();
    super.dispose();
  }

  void _ocultarAvisoOriginal() {
    _timerAvisoOriginal?.cancel();
    _timerAvisoOriginal = null;
    if (mounted && (_mostrarAvisoOriginal || _avisoRechazo != null)) {
      setState(() {
        _mostrarAvisoOriginal = false;
        _avisoRechazo = null;
      });
    }
  }

  FocusNode _nodoCambio(RolPrenda rol, int posicion) =>
      _nodosCambio.putIfAbsent((
        rol,
        posicion,
      ), () => FocusNode(debugLabel: 'cambiar-${rol.name}-$posicion'));

  Future<void> _abrirSelectorCambio(
    RolPrenda rol,
    String prendaId, {
    int? posicion,
  }) async {
    final nodo = _nodoCambio(rol, posicion ?? 0);
    final sinAnimacion = MediaQuery.disableAnimationsOf(context);
    final contenido = _SelectorPrendaSheet(
      viewModel: widget.viewModel,
      rol: rol,
      prendaId: prendaId,
      posicion: posicion,
      onRegistrarAccesorio: widget.onRegistrarAccesorio,
    );

    bool? aplicado;
    if (kIsWeb) {
      aplicado = await showGeneralDialog<bool>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Cerrar',
        barrierColor: StyleMateTheme.contrast.withValues(alpha: 0.4),
        useRootNavigator: true,
        transitionDuration: sinAnimacion
            ? Duration.zero
            : const Duration(milliseconds: 200),
        transitionBuilder: (context, animation, secondaryAnimation, child) {
          if (sinAnimacion) {
            return child;
          }
          return FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.02),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        pageBuilder: (context, animation, secondaryAnimation) =>
            SelectorPrendaDialogoWeb(child: contenido),
      );
    } else {
      final controlador = _controladorSheet ??= AnimationController(
        vsync: this,
        duration: sinAnimacion
            ? const Duration(milliseconds: 1)
            : const Duration(milliseconds: 200),
      );
      controlador.duration = sinAnimacion
          ? const Duration(milliseconds: 1)
          : const Duration(milliseconds: 200);
      final tope = MediaQuery.sizeOf(context).height - 24;
      aplicado = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        isDismissible: true,
        backgroundColor: StyleMateTheme.complementary,
        transitionAnimationController: controlador,
        constraints: BoxConstraints(maxHeight: tope > 0 ? tope : 0),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        builder: (context) => contenido,
      );
    }
    if (!mounted) {
      return;
    }
    nodo.requestFocus();
    if (aplicado == false) {
      setState(() => _avisoRechazo = mensajeSinSustituto);
    }
  }

  void _volverAlArmario() {
    _ocultarAvisoOriginal();
    final accion = widget.onVolverAlArmario;
    if (accion != null) {
      accion();
      return;
    }
    Navigator.of(context).pop('volverArmario');
  }

  void _volverAGenerarOutfit() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).pop();
  }

  void _editarSeleccion() => _volverAGenerarOutfit();

  Future<void> _guardar() async {
    _ocultarAvisoOriginal();
    final propuesta = widget.viewModel.propuestaActual;
    if (propuesta == null) {
      return;
    }
    await widget.saveController.guardar(
      propuesta: propuesta,
      contexto: widget.viewModel.contexto,
    );
  }

  void _verEstadoPrenda() {
    _ocultarAvisoOriginal();
    final accion = widget.onVerEstadoPrenda;
    if (accion != null) {
      accion();
      return;
    }
    final ancla = widget.argumentos.ancla;
    if (ancla == null) {
      return;
    }
    Navigator.of(context)
        .pushNamed(WardrobeRoutes.garmentDetail, arguments: ancla);
  }

  void _verGuardados() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    _ocultarAvisoOriginal();
    final accion = widget.onVerGuardados;
    if (accion != null) {
      accion();
    }
  }

  TextButton _accionConfirmacion(
    String etiqueta,
    String clave,
    VoidCallback accion,
  ) => TextButton(
    key: ValueKey<String>(clave),
    onPressed: accion,
    style: TextButton.styleFrom(
      foregroundColor: StyleMateTheme.contrast,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      minimumSize: const Size(48, 48),
      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    ),
    child: Text(etiqueta),
  );

  void _volverAlInicio() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    _ocultarAvisoOriginal();
    final accion = widget.onVolverAlInicio;
    if (accion != null) {
      accion();
      return;
    }
    final navegador = Navigator.of(context);
    final armario = widget.onVolverAlArmario;
    if (armario != null) {
      armario();
      return;
    }
    navegador.popUntil((ruta) => ruta.isFirst);
  }

  void _buscarConOpcionales() {
    _ocultarAvisoOriginal();
    setState(() {
      _notaOpcionales =
          'Con la misma fecha, clima, ocasión y calzado seguimos sin encontrar '
          'un outfit. No mostramos conjuntos de relleno: prueba «Editar '
          'selección» o ve a «Mi armario».';
    });
  }

  CeroResultado? _ceroResultado() {
    if (widget.viewModel.estado != EstadoResultados.insuficiente &&
        widget.viewModel.estado != EstadoResultados.sinCoincidencias) {
      return null;
    }
    final estado = widget.viewModel.estado == EstadoResultados.insuficiente
        ? EstadoGeneracion.insuficiente
        : EstadoGeneracion.sinCoincidencias;
    return clasificarCeroResultado(widget.viewModel.contexto, estado);
  }

  @override
  Widget build(BuildContext context) {
    final contexto = widget.viewModel.contexto;
    final ocasion = GenerationOptions.etiquetaOcasion(contexto.ocasion ?? '');
    final clima = GenerationOptions.etiquetaClima(contexto.clima ?? '');
    final calzado = TipoCalzadoOptions.etiqueta(
      contexto.tipoCalzado ?? TipoCalzadoOptions.cualquieraId,
    );
    final fecha = widget.viewModel.contexto.fechaCivil ?? '';
    final chaquetaVisible =
        contexto.incluirChaqueta == true ||
        (widget.viewModel.propuestaActual?.roles.containsKey(
              RolPrenda.chaqueta,
            ) ??
            false);
    final etiquetaChaqueta = switch (contexto.incluirChaqueta) {
      true => 'Sí, si tengo',
      false => 'No',
      null => 'Según el clima',
    };
    final resumen = <String>[
      if (fecha.isNotEmpty) 'Fecha: $fecha',
      if (ocasion.isNotEmpty) 'Ocasión: $ocasion',
      if (clima.isNotEmpty) 'Clima: $clima',
      'Calzado: $calzado',
      if (chaquetaVisible) 'Chaqueta: $etiquetaChaqueta',
      if (widget.viewModel.contexto.incluirAccesorios) 'Accesorios: incluidos',
      if (widget.viewModel.contexto.incluirCartera) 'Cartera: incluida',
    ].join(' · ');

    return StyleMateScreen(
      appBar: null,
      // TASK-145: la cabecera (con la fecha en el subtítulo) sube para
      // aprovechar el espacio sin perder el margen seguro.
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              button: true,
              label: 'Volver',
              excludeSemantics: true,
              child: SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  key: const ValueKey('volver-generar-outfit'),
                  tooltip: 'Volver',
                  icon: const Icon(
                    flutter.Icons.arrow_back,
                    color: StyleMateTheme.primary,
                  ),
                  onPressed: () {
                    _ocultarAvisoOriginal();
                    _volverAGenerarOutfit();
                  },
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StyleMateHeader(
                  kicker: 'Outfits',
                  title: 'Tus propuestas',
                  subtitle: resumen,
                ),
                const SizedBox(height: 20),
                if (widget.viewModel.inventarioCambio) _avisoInventario(),
                _contenido(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _avisoInventario() {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const ValueKey<String>('aviso-inventario-cambio'),
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
          border: const Border(
            left: BorderSide(color: StyleMateTheme.primary, width: 4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'El inventario cambió. Genera nuevas opciones.',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: StyleMateConstants.buttonHeight,
              child: StyleMateButton(
                key: const ValueKey('regenerar-opciones'),
                label: 'Generar nuevas opciones',
                onPressed: widget.viewModel.regenerar,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _contenido() {
    switch (widget.viewModel.estado) {
      case EstadoResultados.cargando:
        return StyleMateLoading(message: 'Estamos preparando tus propuestas…');
      case EstadoResultados.listo:
        return _listo();
      case EstadoResultados.insuficiente:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _insuficiente(),
            const SizedBox(height: 20),
            _bloqueCero(),
            // RF-315: sin resultados también se ofrecen accesos y preferencias.
            _pie(),
          ],
        );
      case EstadoResultados.sinCoincidencias:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sinCoincidencias(),
            const SizedBox(height: 20),
            _bloqueCero(),
            // RF-315: sin resultados también se ofrecen accesos y preferencias.
            _pie(),
          ],
        );
      case EstadoResultados.anclaNoDisponible:
        return _avisoAnclaNoDisponible();
    }
  }

  Widget _avisoAnclaNoDisponible() {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const ValueKey<String>('aviso-ancla-no-disponible'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
          border: const Border(
            left: BorderSide(color: StyleMateTheme.primary, width: 4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              mensajeAnclaNoDisponible,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: StyleMateConstants.buttonHeight,
              child: StyleMateButton(
                key: const ValueKey('ver-estado-prenda'),
                label: 'Ver estado de la prenda',
                onPressed: _verEstadoPrenda,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'No cambiamos su estado automáticamente y no generamos un outfit sin ella.',
              style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _insuficiente() {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Text(
          'Tus prendas disponibles no alcanzan para completar este outfit.',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
            height: 1.4,
          ),
        ),
      ),
    );
  }

  Widget _sinCoincidencias() {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Text(
          'No hay prendas que coincidan con esta ocasión y clima.',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
            height: 1.4,
          ),
        ),
      ),
    );
  }

  Widget _bloqueCero() {
    final cero = _ceroResultado();
    if (cero == null) {
      return const SizedBox.shrink();
    }
    return StyleMateEmptyState(
      title: cero.titulo,
      message: cero.explicacion,
      icon: Icons.inbox_outlined,
      actionLabel: 'Generar nuevas opciones',
      onAction: widget.viewModel.regenerar,
    );
  }

  Widget _listo() {
    final viewModel = widget.viewModel;
    final propuesta = viewModel.propuestaActual;
    if (propuesta == null) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_anunciarExitoAsistente)
          Semantics(
            liveRegion: true,
            label: 'Sugerencias del asistente listas.',
            child: const SizedBox.shrink(),
          ),
        if (widget.showSource) _indicadorOrigen(),
        const SizedBox(height: 12),
        if (viewModel.anclaId != null) ...[
          _franjaAncla(viewModel),
          const SizedBox(height: 12),
        ],
        _tarjetaPropuesta(propuesta, viewModel.indiceAlternativa + 1),
        if (viewModel.avisoCambio != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              viewModel.avisoCambio!,
              key: const ValueKey<String>('aviso-cambio'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
          ),
        ],
        if (_avisoRechazo != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              _avisoRechazo!,
              key: const ValueKey<String>('aviso-cambio-rechazado'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Focus(focusNode: _nodoAsistente, child: _porQueEsteLook()),
        _pie(),
      ],
    );
  }

  Widget _indicadorOrigen() {
    final etiqueta = widget.viewModel.origenEsAgente
        ? 'Asistente inteligente'
        : 'Modo local';
    return Semantics(
      label: 'Origen de las sugerencias: $etiqueta',
      child: Align(
        alignment: Alignment.centerLeft,
        child: Chip(
          key: const ValueKey<String>('indicador-origen'),
          label: Text(etiqueta),
          labelStyle: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
          ),
          backgroundColor: StyleMateTheme.secondary,
          side: const BorderSide(color: StyleMateTheme.primary),
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }

  Widget _franjaAncla(OutfitResultsViewModel viewModel) {
    return Semantics(
      container: true,
      child: Container(
        key: const ValueKey<String>('franja-ancla'),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
          border: const Border(
            left: BorderSide(color: StyleMateTheme.primary, width: 4),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              flutter.Icons.push_pin,
              size: 18,
              color: StyleMateTheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Prenda anclada: ${viewModel.etiquetaAncla ?? 'tu prenda'}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Se conserva en todas las propuestas.',
                    style: const TextStyle(
                      fontSize: 11,
                      color: StyleMateTheme.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tarjetaPropuesta(OutfitProposal propuesta, int indice) {
    final viewModel = widget.viewModel;
    final items = propuesta.items;
    final tieneAncla = viewModel.anclaId != null;
    return Semantics(
      container: true,
      label: 'Outfit con ${items.length} prendas',
      child: StyleMateCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Galería editorial asimétrica: las fotos reales son protagonista.
            if (items.isNotEmpty)
              StyleMateOutfitFlatlay(
                fotos: items
                    .map((item) => viewModel.fotoDe(item.garmentId) ?? '')
                    .where((url) => url.isNotEmpty)
                    .toList(growable: false),
              ),
            const SizedBox(height: 16),
            // Piezas con su rol y disponibilidad.
            for (final item in items) ...[
              _filaPieza(item, viewModel),
              const SizedBox(height: 10),
            ],
            // Acciones compactas: cambiar / quitar / guardar / valorar.
            const SizedBox(height: 8),
            _accionesCompactas(propuesta, viewModel),
            if (tieneAncla) ...[
              const SizedBox(height: 12),
              _botonRestablecer(viewModel),
            ],
          ],
        ),
      ),
    );
  }

  Widget _filaPieza(ItemPropuesta item, OutfitResultsViewModel viewModel) {
    final esAncla = item.garmentId == viewModel.anclaId;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 72,
            height: 72,
            child: StyleMatePhoto(
              imageUrl: viewModel.fotoDe(item.garmentId),
              semanticLabel:
                  'Foto propia de ${viewModel.etiquetaDe(item.garmentId)}',
              cacheWidth: 144,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // TASK-150: la etiqueta debe poder encogerse; con nombres
                  // largos la fila desbordaba en pantallas estrechas.
                  Flexible(
                    child: Text(
                      viewModel.etiquetaDe(item.garmentId),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: StyleMateTheme.contrast,
                      ),
                    ),
                  ),
                  if (esAncla) ...[
                    const SizedBox(width: 6),
                    const Icon(
                      flutter.Icons.push_pin,
                      size: 14,
                      color: StyleMateTheme.primary,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '${viewModel.categoriaDe(item.garmentId)} · '
                '${item.rol.etiqueta}',
                style: const TextStyle(
                  fontSize: 11,
                  color: StyleMateTheme.muted,
                ),
              ),
            ],
          ),
        ),
        // TASK-150/RF-317: la prenda anclada no se puede cambiar en esta
        // búsqueda, así que no se ofrece el botón (antes solo fallaba al pulsar).
        if (esAncla)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Icon(
              flutter.Icons.lock_outline,
              size: 20,
              color: StyleMateTheme.primary,
            ),
          )
        else
          StyleMateButton(
            key: ValueKey<String>('cambiar-prenda-${item.rol.name}'),
            label: 'Cambiar',
            variant: StyleMateButtonType.secondary,
            icon: flutter.Icons.edit_outlined,
            onPressed: () =>
                _abrirCambio(item.rol, item.garmentId, posicion: item.posicion),
          ),
      ],
    );
  }

  Widget _accionesCompactas(
    OutfitProposal propuesta,
    OutfitResultsViewModel viewModel,
  ) {
    return StyleMateActionToolbar(
      direccion: Axis.horizontal,
      actions: [
        StyleMateAction(
          label: 'Guardar outfit',
          icon: flutter.Icons.bookmark_add,
          onPressed: _guardar,
          enabled: viewModel.propuestaActual != null,
        ),
        StyleMateAction(
          label: 'Valorar',
          icon: flutter.Icons.rate_review,
          onPressed: () => _abrirValoracion(propuesta),
        ),
        // TASK-146: tras un cambio manual, recombina conservando esa prenda.
        if (viewModel.prendaFijadaId != null)
          StyleMateAction(
            label: 'Combinar con esta prenda',
            icon: flutter.Icons.auto_awesome,
            onPressed: viewModel.generarConservandoPrendaFijada,
          ),
        if (viewModel.origenEsAgente && viewModel.instantaneaIA != null)
          StyleMateAction(
            label: 'Usar este outfit',
            icon: flutter.Icons.check_circle_outline,
            onPressed: () {
              if (viewModel.usarOutfitEnCurso) {
                return;
              }
              viewModel.usarRecomendacionAsync(
                _primerPropuestaAgente(viewModel)!,
                widget.saveController.service,
              );
            },
            enabled: !viewModel.usarOutfitEnCurso,
          ),
      ],
    );
  }

  AgentProposalView? _primerPropuestaAgente(OutfitResultsViewModel viewModel) {
    final instantanea = viewModel.instantaneaIA;
    if (instantanea == null || instantanea.propuestas.isEmpty) {
      return null;
    }
    return instantanea.propuestas.first;
  }

  Widget _botonRestablecer(OutfitResultsViewModel viewModel) {
    if (!viewModel.hayCambios) {
      return const SizedBox.shrink();
    }
    return StyleMateButton(
      label: 'Restablecer look',
      variant: StyleMateButtonType.secondary,
      icon: flutter.Icons.refresh,
      onPressed: viewModel.restablecerLook,
    );
  }

  void _abrirCambio(RolPrenda rol, String prendaId, {int? posicion}) {
    _abrirSelectorCambio(rol, prendaId, posicion: posicion);
  }

  void _abrirValoracion(OutfitProposal propuesta) {
    // La valoración del asistente vive en el ViewModel; la vista solo abre el
    // bloque de confirmación dentro de «¿Por qué este look?».
    setState(() => _expandirPorQue = true);
  }

  /// Contrato v6 §3: explicación y valoración detrás de un acceso discreto.
  Widget _porQueEsteLook() {
    final viewModel = widget.viewModel;
    final instantanea = viewModel.instantaneaIA;
    final esAgente = viewModel.origenEsAgente;
    final explicacion = esAgente
        ? (instantanea?.explicacion ?? viewModel.mensaje)
        : viewModel.mensaje;
    final avisoLocal = viewModel.avisoFallbackAsistente;

    return StyleMateExpandableSection(
      key: const ValueKey<String>('toggle-por-que'),
      titulo: '¿Por qué este look?',
      inicialmenteExpandida: _expandirPorQue,
      child: KeyedSubtree(
        key: const ValueKey<String>('por-que-este-look'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (avisoLocal != null)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Text(
                    avisoLocal,
                    key: const ValueKey<String>('aviso-recomendacion-local'),
                    style: const TextStyle(
                      fontSize: 11,
                      color: StyleMateTheme.muted,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
            const Divider(color: StyleMateTheme.line, height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Text(
                _justificacionBreve(explicacion),
                key: const ValueKey<String>('explicacion-asistente-ia'),
                style: const TextStyle(
                  fontSize: 12,
                  color: StyleMateTheme.contrast,
                  height: 1.4,
                ),
              ),
            ),
            if (esAgente && instantanea != null) ...[
              const SizedBox(height: 8),
              for (
                var i = 0;
                i < instantanea.propuestas.length && i < 2;
                i++
              ) ...[
                _tarjetaSugerencia(instantanea.propuestas[i], i),
                const SizedBox(height: 8),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _valorarAsistente(viewModel),
              ),
              if (viewModel.estadoValoracion !=
                  EstadoValoracionAsistente.registrada)
                _estadoAccion(
                  viewModel.feedbackMensaje,
                  'estado-feedback-asistente',
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _deshacerValoracion(viewModel),
              ),
              _estadoAccion(viewModel.undoMensaje, 'estado-undo-asistente'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _restablecerPreferencias(viewModel),
              ),
              _estadoAccion(viewModel.resetMensaje, 'estado-reset-asistente'),
            ],
          ],
        ),
      ),
    );
  }

  static const _justificacionPorDefecto =
      'Sugerencias calculadas con tus prendas y tus valoraciones.';

  String _justificacionBreve(String texto) {
    final limpio = texto.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (limpio.isEmpty) {
      return _justificacionPorDefecto;
    }
    final utiles = _frasesDe(limpio).where((frase) => !_esTextoTecnico(frase));
    final frase = utiles.isEmpty ? null : utiles.first;
    if (frase == null || frase.isEmpty) {
      return _justificacionPorDefecto;
    }
    return frase;
  }

  List<String> _frasesDe(String texto) {
    final resultado = <String>[];
    final buffer = StringBuffer();
    for (var i = 0; i < texto.length; i++) {
      final caracter = texto[i];
      buffer.write(caracter);
      if ((caracter == '.' || caracter == '!' || caracter == '?') &&
          (i + 1 == texto.length || texto[i + 1] == ' ')) {
        resultado.add(buffer.toString().trim());
        buffer.clear();
      }
    }
    final resto = buffer.toString().trim();
    if (resto.isNotEmpty) {
      resultado.add(resto);
    }
    return resultado;
  }

  bool _esTextoTecnico(String frase) {
    final f = frase.toLowerCase();
    return const <String>[
      'modelo generativo',
      'entrenado',
      'basada en reglas',
      'no sustituimos',
      'no añadimos',
      'no agregamos',
      'versión del modelo',
      'version del modelo',
    ].any(f.contains);
  }

  List<String> _razonesVisibles(AgentProposalView propuesta) {
    final utiles = propuesta.razones
        .map((razon) => razon.trim())
        .where((razon) => razon.isNotEmpty && !_esTextoTecnico(razon))
        .toList();
    if (utiles.isEmpty) {
      final breve = _justificacionBreve(propuesta.explicacion);
      return breve == _justificacionPorDefecto
          ? const <String>[]
          : <String>[breve];
    }
    return utiles;
  }

  Widget _tarjetaSugerencia(AgentProposalView propuesta, int indice) {
    if (!widget.viewModel.esPropuestaUsable(propuesta)) {
      return const SizedBox.shrink();
    }
    final items = propuesta.items;
    final nombres = <String>{};
    for (final item in items) {
      if (item.nombre.isNotEmpty && !item.esDesconocido) {
        nombres.add(item.nombre);
      }
    }
    final resumen = nombres.isEmpty
        ? 'tus prendas disponibles'
        : nombres.join(', ');
    final razones = _razonesVisibles(propuesta);
    return Semantics(
      container: true,
      label: 'Sugerencia con $resumen',
      child: Container(
        key: ValueKey<String>('sugerencia-asistente-$indice'),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: StyleMateTheme.complementary,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: StyleMateTheme.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final item in items) _miniaturaAgente(item)],
            ),
            if (razones.isNotEmpty) ...[
              const SizedBox(height: 8),
              Column(
                key: ValueKey<String>('razones-asistente-$indice'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var j = 0; j < razones.length; j++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '• ${razones[j]}',
                        key: ValueKey<String>('razon-asistente-$indice-$j'),
                        style: const TextStyle(
                          fontSize: 12,
                          color: StyleMateTheme.muted,
                          height: 1.4,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            _botonUsarOutfit(propuesta, indice),
          ],
        ),
      ),
    );
  }

  Widget _miniaturaAgente(AgentItemView item) {
    final foto = item.fotoUrl;
    return Semantics(
      container: true,
      label:
          '${_etiquetaRolAgente(item.rol)}, ${item.nombre}, foto propia si está disponible',
      child: SizedBox(
        width: 92,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 64,
                height: 64,
                child: StyleMatePhoto(
                  imageUrl: foto,
                  semanticLabel: 'Foto propia de ${item.nombre}',
                  cacheWidth: 128,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _etiquetaRolAgente(item.rol),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: StyleMateTheme.contrast,
                height: 1.3,
              ),
            ),
            Text(
              item.nombre,
              style: const TextStyle(
                fontSize: 11,
                color: StyleMateTheme.muted,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _etiquetaRolAgente(RolPrenda? rol) => switch (rol) {
    RolPrenda.superior => 'Parte superior',
    RolPrenda.inferior => 'Parte inferior',
    RolPrenda.vestido => 'Vestido',
    RolPrenda.calzado => 'Calzado',
    RolPrenda.chaqueta => 'Chaqueta',
    RolPrenda.accesorio => 'Accesorio',
    RolPrenda.cartera => 'Cartera',
    null => 'Tu prenda',
  };

  Widget _botonUsarOutfit(AgentProposalView propuesta, int indice) {
    final viewModel = widget.viewModel;
    final ocupado =
        viewModel.usarOutfitEnCurso &&
        viewModel.idPropuestaUsada == propuesta.id;
    final esEsta = viewModel.idPropuestaUsada == propuesta.id;
    final mensaje = viewModel.avisoErrorAsistente != null
        ? null
        : (esEsta ? viewModel.mensajeUsarOutfit : null);
    final reintentar = mensaje != null && viewModel.puedeReintentarUsarOutfit;
    return Semantics(
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            enabled: !ocupado,
            label: 'Usar este outfit',
            hint: 'Aplicar esta sugerencia a tu outfit principal',
            child: SizedBox(
              height: 48,
              child: StyleMateButton(
                key: ValueKey<String>('usar-outfit-$indice'),
                label: ocupado ? 'Aplicando…' : 'Usar este outfit',
                variant: StyleMateButtonType.secondary,
                onPressed: ocupado
                    ? null
                    : () => viewModel.usarRecomendacionAsync(
                        propuesta,
                        widget.saveController.service,
                      ),
              ),
            ),
          ),
          if (mensaje != null) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                mensaje,
                style: const TextStyle(
                  fontSize: 11,
                  color: StyleMateTheme.contrast,
                  height: 1.3,
                ),
              ),
            ),
          ],
          if (reintentar) ...[
            const SizedBox(height: 8),
            StyleMateButton(
              key: ValueKey<String>('reintentar-usar-$indice'),
              label: 'Reintentar',
              variant: StyleMateButtonType.secondary,
              onPressed: () => viewModel.reintentarUsarOutfitAsync(
                widget.saveController.service,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _valorarAsistente(OutfitResultsViewModel viewModel) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            StyleMateButton(
              label: 'Me gusta',
              variant: StyleMateButtonType.secondary,
              icon: flutter.Icons.thumb_up,
              onPressed:
                  viewModel.estadoValoracion ==
                          EstadoValoracionAsistente.preparando ||
                      viewModel.recomendacionYaValorada
                  ? null
                  : viewModel.iniciarMeGusta,
            ),
            StyleMateButton(
              label: 'No me gusta',
              variant: StyleMateButtonType.secondary,
              icon: flutter.Icons.thumb_down,
              onPressed:
                  viewModel.estadoValoracion ==
                          EstadoValoracionAsistente.preparando ||
                      viewModel.recomendacionYaValorada
                  ? null
                  : viewModel.iniciarNoMeGusta,
            ),
          ],
        ),
        if (viewModel.estadoValoracion ==
            EstadoValoracionAsistente.preparando) ...[
          const SizedBox(height: 8),
          _panelValoracion(viewModel),
        ],
        if (viewModel.feedbackMensaje != null)
          _estadoAccion(viewModel.feedbackMensaje, 'estado-feedback-asistente'),
      ],
    );
  }

  Widget _panelValoracion(OutfitResultsViewModel viewModel) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (viewModel.valoracionPreparada == -1)
          StyleMateOptionGroup(
            titulo: 'Motivo (opcional)',
            grupo: 'motivo',
            opciones: const <StyleMateOption>[
              StyleMateOption(id: 'color', label: 'Color'),
              StyleMateOption(id: 'estilo', label: 'Estilo'),
              StyleMateOption(id: 'prenda', label: 'Prenda'),
              StyleMateOption(id: 'repeticion', label: 'Repetición'),
            ],
            seleccion: viewModel.motivoPreparado,
            onSeleccionar: viewModel.seleccionarMotivo,
          ),
        const SizedBox(height: 8),
        Semantics(
          label: 'Comentario opcional',
          child: TextField(
            controller: _comentarioController,
            maxLength: longitudMaximaComentarioValoracion,
            decoration: const InputDecoration(
              labelText: 'Comentario (opcional)',
              hintText: '¿Por qué no te gustó esta sugerencia?',
            ),
            onChanged: viewModel.cambiarComentario,
          ),
        ),
        const SizedBox(height: 8),
        StyleMateActionToolbar(
          direccion: Axis.horizontal,
          actions: [
            StyleMateAction(
              label: 'Confirmar',
              onPressed: viewModel.confirmarValoracion,
              enabled: !viewModel.valoracionEnCurso,
            ),
            StyleMateAction(
              label: 'Cancelar',
              variant: StyleMateButtonType.secondary,
              onPressed: viewModel.cancelarValoracion,
            ),
          ],
        ),
      ],
    );
  }

  Widget _deshacerValoracion(OutfitResultsViewModel viewModel) {
    if (!viewModel.recomendacionYaValorada) {
      return const SizedBox.shrink();
    }
    return StyleMateButton(
      label: 'Deshacer valoración',
      variant: StyleMateButtonType.secondary,
      icon: flutter.Icons.undo,
      onPressed: viewModel.deshacerUltimaValoracion,
    );
  }

  Widget _restablecerPreferencias(OutfitResultsViewModel viewModel) {
    return StyleMateButton(
      label: 'Restablecer preferencias',
      variant: StyleMateButtonType.secondary,
      icon: flutter.Icons.restore,
      onPressed: viewModel.restablecerPreferencias,
    );
  }

  Widget _estadoAccion(String? mensaje, String clave) {
    if (mensaje == null || mensaje.isEmpty) {
      return const SizedBox.shrink();
    }
    return Semantics(
      liveRegion: true,
      child: Container(
        key: ValueKey<String>(clave),
        margin: const EdgeInsets.only(top: 6),
        child: Text(
          mensaje,
          style: const TextStyle(
            fontSize: 11,
            color: StyleMateTheme.muted,
            height: 1.3,
          ),
        ),
      ),
    );
  }

  Widget _pie() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        StyleMateActionToolbar(
          direccion: Axis.horizontal,
          actions: [
            StyleMateAction(
              label: 'Editar selección',
              icon: flutter.Icons.edit,
              onPressed: _editarSeleccion,
            ),
            StyleMateAction(
              label: 'Volver al armario',
              variant: StyleMateButtonType.secondary,
              icon: flutter.Icons.arrow_back,
              onPressed: _volverAlArmario,
            ),
          ],
        ),
        if (_notaOpcionales != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: StyleMateTheme.secondary,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _notaOpcionales!,
                style: const TextStyle(
                  fontSize: 12,
                  color: StyleMateTheme.contrast,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        TextButton.icon(
          key: const ValueKey('buscar-con-opcionales'),
          onPressed: _buscarConOpcionales,
          icon: const Icon(flutter.Icons.tune, color: StyleMateTheme.primary),
          label: const Text('Ajustar preferencias'),
        ),
      ],
    );
  }
}

/// Selector de pieza para cambiar (hoja inferior / diálogo Web).
class _SelectorPrendaSheet extends StatelessWidget {
  const _SelectorPrendaSheet({
    required this.viewModel,
    required this.rol,
    required this.prendaId,
    this.posicion,
    this.onRegistrarAccesorio,
  });

  final OutfitResultsViewModel viewModel;
  final RolPrenda rol;
  final String prendaId;
  final int? posicion;
  final Future<void> Function()? onRegistrarAccesorio;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: const ValueKey<String>('selector-panel'),
      container: true,
      label: 'Elegir una prenda para sustituir',
      child: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final alternativas = viewModel.alternativasDelRol(
            rol,
            posicion: posicion,
          );
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Elige una ${_rolLabel(rol)}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                if (alternativas.isEmpty)
                  const Column(
                    children: [
                      Text(
                        'No hay otra prenda que encaje aquí.',
                        key: ValueKey<String>('selector-vacio-1'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: StyleMateTheme.contrast,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Las demás prendas de tu armario no cumplen una '
                        'condición de este conjunto: disponibilidad, clima, '
                        'ocasión, estilo, calzado o color. Tu prenda principal '
                        'se mantiene fija y tu conjunto sigue igual.',
                        key: ValueKey<String>('selector-vacio-2'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: StyleMateTheme.muted,
                          height: 1.4,
                        ),
                      ),
                    ],
                  )
                else
                  GridView.builder(
                    key: const ValueKey<String>('selector-cuadricula'),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          mainAxisExtent: 150,
                        ),
                    itemCount: alternativas.length,
                    itemBuilder: (context, indice) =>
                        _opcionPrenda(context, alternativas[indice]),
                  ),
                if (rol == RolPrenda.accesorio &&
                    onRegistrarAccesorio != null) ...[
                  const SizedBox(height: 12),
                  StyleMateButton(
                    label: 'Registrar accesorio nuevo',
                    variant: StyleMateButtonType.secondary,
                    icon: flutter.Icons.add,
                    onPressed: onRegistrarAccesorio,
                  ),
                ],
                const SizedBox(height: 16),
                StyleMateButton(
                  key: const ValueKey<String>('selector-cancelar'),
                  label: 'Cancelar',
                  variant: StyleMateButtonType.secondary,
                  onPressed: () => Navigator.of(context).pop<bool>(false),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _opcionPrenda(BuildContext context, Garment prenda) {
    final esSeleccionada = prenda.id == prendaId;
    return StyleMateCard(
      // TASK-150: clave estable para elegir una alternativa concreta.
      key: ValueKey<String>('selector-opcion-${prenda.id}'),
      onTap: esSeleccionada ? null : () => _aplicar(context, prenda),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 92,
              height: 92,
              child: StyleMatePhoto(
                imageUrl: prenda.photoUrl,
                semanticLabel:
                    'Foto propia de ${prenda.nombreEtiqueta ?? prenda.categoria}',
                cacheWidth: 184,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Flexible(
            child: Text(
              prenda.nombreEtiqueta?.isNotEmpty == true
                  ? prenda.nombreEtiqueta!
                  : prenda.categoria,
              key: ValueKey<String>('selector-nombre-${prenda.id}'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _aplicar(BuildContext context, Garment prenda) {
    final ok = viewModel.aplicarAlternativa(rol, prenda.id, posicion: posicion);
    Navigator.of(context).pop<bool>(ok);
  }

  String _rolLabel(RolPrenda rol) => switch (rol) {
    RolPrenda.superior => 'parte superior',
    RolPrenda.inferior => 'parte inferior',
    RolPrenda.vestido => 'vestido',
    RolPrenda.calzado => 'calzado',
    RolPrenda.chaqueta => 'chaqueta',
    RolPrenda.accesorio => 'accesorio',
    RolPrenda.cartera => 'cartera',
  };
}

/// Diálogo Web para el selector de prenda.
class SelectorPrendaDialogoWeb extends StatelessWidget {
  const SelectorPrendaDialogoWeb({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Dialog(
        key: const ValueKey<String>('selector-panel-web'),
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height - 48,
        ),
        child: child,
      ),
    );
  }
}
