import 'dart:async' show Timer;

// Fotos reales mediante StyleMatePhoto con URLs firmadas.
import 'package:flutter/foundation.dart' show kIsWeb;
// TASK-009: `flutter.Icons` evita el icono incorrecto de `material_ui`.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/config/app_config.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_overlays.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/core/widgets/stylemate_fashion_board.dart';
// Scaffold conserva SafeArea y scroll propio.
import 'package:stylemate/core/widgets/stylemate_button.dart';
// Superficie incluida por StyleMateFashionBoard.
import 'package:stylemate/core/widgets/stylemate_change_button.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/auth/widgets/auth_header.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart'
    show mensajeAnclaNoDisponible, mensajeSinSustituto;
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/subcategoria_catalog.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/cero_resultado.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/models/tipo_calzado.dart';
import 'package:stylemate/features/outfit/views/maquillaje_detalle.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

/// P19 — resultados del generador (RF-307/308/309/310).
///
/// Muestra solo propuestas completas construidas con prendas reales de la
/// usuaria. La foto se resuelve desde el `Garment` original por ID; aquí no
/// aparecen IDs, rutas de Storage ni mensajes de depuración.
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
  /// TASK-024/Fase B + TASK-042: foco estable por rol **y posición** para
  /// devolverlo al botón exacto que abrió el selector (varios accesorios
  /// comparten rol), y controlador de la transición breve del panel.
  final Map<(RolPrenda, int), FocusNode> _nodosCambio =
      <(RolPrenda, int), FocusNode>{};
  AnimationController? _controladorSheet;

  /// TASK-029/v2: D3′ revoca el cierre de la franja. La confirmación sigue
  /// visible hasta que la usuaria elige «Ver outfit guardado» (P20) o
  /// «Crear otro outfit» (`pop()` a P18). Sin temporizadores ni navegación
  /// automática.
  ///
  /// Estado previo del guardado: permite enfocar la confirmación solo cuando
  /// aparece, sin robar el foco en cada repintado de P19.
  EstadoGuardado _estadoGuardadoPrevio = EstadoGuardado.listo;

  /// Estado heredado del aviso de restauración: ya no se usa en la interfaz
  /// (el contrato v6 sustituye el panel por Snackbar). Se conserva solo hasta
  /// retirar los callbacks que lo referencian.
  bool _mostrarAvisoOriginal = false;
  Timer? _timerAvisoOriginal;

  /// RF-405: aviso honesto cuando la revalidación rechaza el ID elegido. Solo
  /// se publica tras un rechazo real; cancelar o «Continuar sin accesorios»
  /// cierran el panel sin mensaje. No altera la propuesta ni las reglas.
  String? _avisoRechazo;

  /// TASK-032: anuncio único de éxito del asistente, sin recuadro ni tooltip.
  AgentRecommendation? _recomendacionAnunciada;
  bool _anunciarExitoAsistente = false;

  /// Contrato v6 §3: el panel «¿Por qué este look?» empieza cerrado.
  bool _expandirPorQue = false;

  /// TASK-029/v2: foco en la primera acción activa al aparecer la confirmación,
  /// sin saltar al inicio de P19 (accesibilidad de la especificación DIS).
  final FocusNode _nodoVerGuardados = FocusNode(
    debugLabel: 'ver-outfit-guardado',
  );
  final FocusNode _nodoAsistente = FocusNode(debugLabel: 'bloque-asistente');

  /// RF-315: preferencias opcionales, separadas y locales. Ninguna cambia
  /// clima, ocasión ni calzado elegidos en P18.
  bool _relajarEstilo = false;
  bool _relajarColor = false;
  bool _relajarComplementos = false;
  String? _notaOpcionales;

  /// TASK-022/FE: el motivo y el valor viven en el ViewModel. Aquí solo se
  /// mantiene el controlador del campo para no perder lo escrito al repintar.
  final TextEditingController _comentarioController = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onChanged);
    widget.saveController.addListener(_onChanged);
    _estadoGuardadoPrevio = widget.saveController.estado;
    // Contrato v6 §2: el asistente se consulta AL generar, no desde un botón
    // independiente. Si falla, el motor local responde con aviso honesto.
    widget.viewModel.generarConAsistente();
  }

  void _onChanged() {
    if (!mounted) {
      return;
    }
    // TASK-032: el éxito se anuncia una sola vez por respuesta del asistente,
    // sin caja nueva ni tooltip redundante.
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
    // Cancelar, registrar, deshacer o cambiar de recomendación limpian el
    // ViewModel: el campo debe quedar vacío también en la pantalla.
    final pendiente = widget.viewModel.comentarioPreparado;
    if ((pendiente == null || pendiente.isEmpty) &&
        _comentarioController.text.isNotEmpty) {
      _comentarioController.clear();
    }
    // TASK-029/v2: la franja aparece una sola vez por guardado. Si «Guardar
    // outfit» se deshabilita al pasar a «Guardado», el foco va a la primera
    // acción activa; nunca al inicio de P19.
    final estadoGuardado = widget.saveController.estado;
    final confirmacionNueva =
        estadoGuardado == EstadoGuardado.guardado &&
        _estadoGuardadoPrevio != EstadoGuardado.guardado;
    _estadoGuardadoPrevio = estadoGuardado;
    if (confirmacionNueva) {
      // Contrato v6 §3: confirmación breve por Snackbar, sin panel permanente.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            widget.saveController.estado != EstadoGuardado.guardado) {
          return;
        }
        // Solo tras persistencia real; conserva las tres acciones acordadas.
        // La duración permite alcanzar los botones con lector de pantalla.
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

  /// TASK-032: cualquier otra acción retira el aviso de restauración antes de
  /// ejecutarse; el temporizador es el límite superior (2,5 s).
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

  // ignore: unused_element
  Future<void> _reproducirConAviso() async {
    await widget.viewModel.reproducir();
    if (!mounted) {
      return;
    }
    setState(() => _mostrarAvisoOriginal = true);
    _timerAvisoOriginal?.cancel();
    _timerAvisoOriginal = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) {
        setState(() => _mostrarAvisoOriginal = false);
      }
    });
  }

  /// Un foco por pieza: con varios accesorios del mismo rol, cada botón tiene
  /// su propio nodo y el foco vuelve exactamente al que abrió el panel.
  FocusNode _nodoCambio(RolPrenda rol, int posicion) =>
      _nodosCambio.putIfAbsent((
        rol,
        posicion,
      ), () => FocusNode(debugLabel: 'cambiar-${rol.name}-$posicion'));

  /// TASK-024/Fase B + TASK-027: abre el selector modal sin salir de P19. El
  /// botón de origen conserva su clave y recupera el foco al cerrarse, tanto
  /// al elegir como al cancelar. En Web es un diálogo centrado; en Android un
  /// bottom sheet anclado abajo. En ninguno se reserva altura fija: el panel
  /// mide su contenido y solo se limita si este excede el espacio disponible.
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

    // `true`: aplicado; `null`: cancelar/continuar/registrar sin cambios;
    // `false`: la revalidación rechazó el ID elegido (aviso honesto).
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

  void _cambiarPreferencia() {
    _ocultarAvisoOriginal();
    final accion = widget.onCambiarPreferencia;
    if (accion != null) {
      accion();
      return;
    }
    Navigator.of(context).pop('cambiarPreferencia');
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

  /// TASK-016 (corrección puntual): regresa a P18 «Generar outfit» sin acción.
  /// `pop()` sin dato ignora el resultado en `_generar` y conserva fecha,
  /// ocasión, clima, calzado y preferencias en el ViewModel de P18.
  void _volverAGenerarOutfit() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).pop();
  }

  /// RF-315 «Editar selección»: misma vuelta sin acción, sin cambiar clima,
  /// ocasión ni calzado automáticamente.
  void _editarSeleccion() => _volverAGenerarOutfit();

  /// RF-314: guardado explícito de la propuesta visible. No marca uso ni
  /// estadísticas; el controlador evita el doble guardado y deduplica.
  Future<void> _guardar() async {
    _ocultarAvisoOriginal();
    final propuesta = widget.viewModel.propuestaActual;
    if (propuesta == null) {
      return;
    }
    // Un nuevo intento (por ejemplo, tras un error) vuelve a mostrar la
    // confirmación; el estado anti-doble sigue vivo en el controlador.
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

  /// TASK-029: «Ver outfit guardado» usa exclusivamente el callback ya
  /// acordado con ORQ (en la app hace `pushNamed` a P20). No se reimplementa
  /// navegación ni se hace `pop` desde esta vista.
  void _verGuardados() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    _ocultarAvisoOriginal();
    final accion = widget.onVerGuardados;
    if (accion != null) {
      accion();
    }
  }

  Widget _accionConfirmacion(
    String etiqueta,
    String clave,
    VoidCallback accion,
  ) => TextButton(
    key: ValueKey<String>(clave),
    onPressed: accion,
    style: TextButton.styleFrom(
      foregroundColor: StyleMateTheme.contrast,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      // TASK-085: objetivo táctil de 48 px también en la confirmación.
      minimumSize: const Size(48, 48),
      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
    ),
    child: Text(etiqueta),
  );

  /// TASK-085: «Volver al inicio» sale de la confirmación hacia la ruta
  /// principal. Si no se inyecta callback (pruebas), se usa la acción del shell
  /// ya aprobada o un `popUntil` que no deja rutas duplicadas.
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

  /// RF-315: la búsqueda con preferencias opcionales mantiene el estado de
  /// cero resultados. No se inventan conjuntos ni se altera el contexto fijo.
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
    // DIS: la chaqueta solo aparece en el resumen si se pidió explícitamente
    // (`true`) o si una propuesta real la incluye; `null` = decisión por clima
    // y no debe anunciarse como contexto elegido.
    final chaquetaVisible =
        contexto.incluirChaqueta == true ||
        (widget.viewModel.propuestaActual?.roles.containsKey(
              RolPrenda.chaqueta,
            ) ??
            false);
    // TASK-046: la etiqueta acordada en P18 es la única fuente visible.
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

    return Scaffold(
      backgroundColor: StyleMateTheme.complementary,
      body: SafeArea(
        child: Center(
          // TASK-046: ancho máximo; a 320 dp no desborda.
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: StyleMateConstants.appMaxWidth.toDouble(),
            ),
            child: SingleChildScrollView(
              // TASK-032: la caja táctil de la flecha queda a 8 dp de la
              // SafeArea; el resto conserva su margen habitual de 24 dp.
              padding: const EdgeInsets.fromLTRB(8, 16, 16, 32),
              child: Theme(
                data: Theme.of(
                  context,
                ).copyWith(materialTapTargetSize: MaterialTapTargetSize.padded),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // TASK-016: fuera de `_contenido()` para estar presente en
                    // los cuatro estados (listo, insuficiente, sin coincidencias
                    // y cargando). No se añade AppBar ni PopScope: es equivalente
                    // al Atrás del sistema y no duplica rutas.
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
                          const SizedBox(height: 4),
                          StyleMateHeader(
                            kicker: 'Outfits',
                            title: 'Tus propuestas',
                            subtitle: resumen,
                          ),
                          const SizedBox(height: 20),
                          if (widget.viewModel.inventarioCambio)
                            _avisoInventario(),
                          _contenido(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// TASK-016: aviso breve sobre propuestas obsoletas. Conserva la selección
  /// de P18; solo ofrece regenerar con el inventario vigente.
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
              child: FilledButton(
                key: const ValueKey('regenerar-opciones'),
                onPressed: widget.viewModel.regenerar,
                style: FilledButton.styleFrom(
                  backgroundColor: StyleMateTheme.contrast,
                ),
                child: const Text('Generar nuevas opciones'),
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
        return _cargando();
      case EstadoResultados.listo:
        return _listo();
      case EstadoResultados.insuficiente:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _insuficiente(),
            const SizedBox(height: 20),
            _bloqueCero(),
          ],
        );
      case EstadoResultados.sinCoincidencias:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sinCoincidencias(),
            const SizedBox(height: 20),
            _bloqueCero(),
          ],
        );
      case EstadoResultados.anclaNoDisponible:
        return _avisoAnclaNoDisponible();
    }
  }

  /// RF-318: mismo texto y acción que P18. No se generó ninguna propuesta.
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
              child: FilledButton(
                key: const ValueKey('ver-estado-prenda'),
                onPressed: _verEstadoPrenda,
                style: FilledButton.styleFrom(
                  backgroundColor: StyleMateTheme.contrast,
                ),
                child: const Text('Ver estado de la prenda'),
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

  Widget _cargando() {
    return Semantics(
      liveRegion: true,
      label: 'Estamos preparando tus propuestas…',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Estamos preparando tus propuestas…',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: StyleMateTheme.contrast,
            ),
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < 3; i++) ...[
            Container(
              key: ValueKey<String>('esqueleto-$i'),
              height: 76,
              decoration: BoxDecoration(
                color: StyleMateTheme.disabledBackground,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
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
        // Contrato v6 §3: el contexto vive solo en el subtítulo de la
        // cabecera; no se repite aquí ni se explica el origen técnico.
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
        // Contrato v6 §3: la explicación y la valoración viven detrás de un
        // acceso discreto; no bloquean la vista de las fotos.
        Focus(focusNode: _nodoAsistente, child: _porQueEsteLook()),
        _pie(),
      ],
    );
  }

  /// TASK-020: etiqueta humana del origen de las sugerencias. Solo se
  /// construye cuando [showSource] es true; nunca muestra IDs, URLs, códigos
  /// de estado ni términos técnicos. No cambia qué propuestas se muestran.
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

  /// Contrato v6 §3: explicación y valoración detrás de un acceso discreto.
  /// No hay botón independiente del asistente ni párrafos de origen técnico;
  /// la generación ya consultó al agente y aplicó su propuesta cuando respondió.
  Widget _porQueEsteLook() {
    final viewModel = widget.viewModel;
    final instantanea = viewModel.instantaneaIA;
    final esAgente = viewModel.origenEsAgente;
    final explicacion = esAgente
        ? (instantanea?.explicacion ?? viewModel.mensaje)
        : viewModel.mensaje;
    final avisoLocal = viewModel.avisoFallbackAsistente;

    return Semantics(
      container: true,
      child: Container(
        key: const ValueKey<String>('por-que-este-look'),
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: StyleMateTheme.complementary,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: StyleMateTheme.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: _expandirPorQue,
              label: '¿Por qué este look?',
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: InkWell(
                  key: const ValueKey('toggle-por-que'),
                  onTap: () =>
                      setState(() => _expandirPorQue = !_expandirPorQue),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        const Icon(
                          flutter.Icons.info_outline,
                          size: 16,
                          color: StyleMateTheme.primary,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            '¿Por qué este look?',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: StyleMateTheme.contrast,
                              height: 1.3,
                            ),
                          ),
                        ),
                        Icon(
                          _expandirPorQue
                              ? flutter.Icons.expand_less
                              : flutter.Icons.expand_more,
                          size: 18,
                          color: StyleMateTheme.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Contrato v6 §2: una sola nota veraz cuando el asistente falló.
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
            if (_expandirPorQue) ...[
              const Divider(color: StyleMateTheme.line, height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                child: _explicacionAsistente(explicacion),
              ),
              if (esAgente && instantanea != null) ...[
                // M3/Fase C: «Usar este outfit» se conserva dentro del acceso
                // discreto para no perder la acción explícita de aplicar una
                // propuesta del agente (regresión detectada por QA).
                for (
                  var i = 0;
                  i < instantanea.propuestas.length && i < 2;
                  i++
                ) ...[
                  const SizedBox(height: 8),
                  _sugerenciaOCoincidencia(instantanea.propuestas[i], i),
                ],
                const SizedBox(height: 4),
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
          ],
        ),
      ),
    );
  }

  /// TASK-020 (limpieza visual): una sola justificación breve y natural.
  /// Sin rótulos técnicos ni descripciones del funcionamiento interno.
  Widget _explicacionAsistente(String explicacion) {
    final texto = _justificacionBreve(explicacion);
    return Semantics(
      liveRegion: true,
      label: texto,
      child: Text(
        texto,
        key: const ValueKey<String>('explicacion-asistente-ia'),
        style: const TextStyle(
          fontSize: 12,
          color: StyleMateTheme.contrast,
          height: 1.4,
        ),
      ),
    );
  }

  static const _justificacionPorDefecto =
      'Sugerencias calculadas con tus prendas y tus valoraciones.';

  /// Descarta el texto interno del agente y conserva una frase natural.
  /// Si es larga, la recorta con elipsis; nunca supera ~120 caracteres.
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
    // Contrato v6 §3: sin ellipsis en texto visible; la tarjeta crece en el
    // scroll y Semantics lee la explicación completa.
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

  /// TASK-020: si el agente devuelve exactamente las mismas prendas que la
  /// propuesta local *del momento de la consulta*, no se pinta una tarjeta
  /// idéntica: se dice de forma breve. La firma está congelada en la
  /// instantánea, de modo que «Cambiar esta prenda» no reevalúa este texto.
  // ignore: unused_element
  Widget _sugerenciaOCoincidencia(AgentProposalView propuesta, int indice) {
    if (!widget.viewModel.esPropuestaUsable(propuesta)) {
      return const SizedBox.shrink();
    }
    // Mostrar siempre la propuesta completa, incluso si coincide con la local:
    // no repetir texto ni ocultar sus piezas ni sus acciones.
    return _tarjetaSugerencia(propuesta, indice);
  }

  /// TASK-023/Fase A: palabras de relleno que no cambian el significado de una
  /// razón. Se conservan negaciones para no confundir frases opuestas.
  static const _palabrasDeRelleno = <String>{
    'a',
    'al',
    'de',
    'del',
    'la',
    'las',
    'el',
    'los',
    'un',
    'una',
    'unos',
    'unas',
    'y',
    'o',
    'que',
    'en',
    'por',
    'para',
    'con',
    'tu',
    'tus',
    'te',
    'va',
    'bien',
    'es',
    'son',
    'se',
    'su',
    'sus',
    'esta',
    'este',
    'estos',
    'estas',
    'muy',
    'ya',
    'lo',
    'le',
    'da',
    'tiene',
    'tienes',
    'hay',
  };

  /// Firma semántica de una razón: descarta diferencias de acento, puntuación
  /// y palabras de relleno («Para clima cálido» = «Te va bien el clima cálido»).
  static String _claveSemantica(String razon) {
    const acentos = <String, String>{
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'ü': 'u',
      'ñ': 'n',
    };
    final texto = razon.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9áéíóúñü\s]'),
      ' ',
    );
    final normalizado = StringBuffer();
    for (final caracter in texto.split('')) {
      normalizado.write(acentos[caracter] ?? caracter);
    }
    final palabras =
        normalizado
            .toString()
            .split(RegExp(r'\s+'))
            .where(
              (palabra) =>
                  palabra.isNotEmpty && !_palabrasDeRelleno.contains(palabra),
            )
            .toList()
          ..sort();
    return palabras.join(' ');
  }

  /// TASK-021: razones breves de la respuesta YA congelada del asistente.
  /// No lee inventario mutable ni modifica la instantánea: solo complementa
  /// la tarjeta. Máximo 3, deduplicadas y sin repetir un nombre ya visible.
  List<String> _razonesVisibles(AgentProposalView propuesta) {
    final nombresVisibles = <String>{
      for (final item in propuesta.items)
        if (item.nombre.isNotEmpty && !item.esDesconocido)
          item.nombre.trim().toLowerCase(),
    };
    final vistas = <String>{};
    final firmas = <String>{};
    final resultado = <String>[];
    for (final razonCruda in propuesta.razones) {
      if (resultado.length >= 3) {
        break;
      }
      final razon = razonCruda.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (razon.isEmpty) {
        continue;
      }
      final clave = razon.toLowerCase();
      final firma = _claveSemantica(razon);
      if (vistas.contains(clave) ||
          (firma.isNotEmpty && firmas.contains(firma)) ||
          nombresVisibles.any((nombre) => clave.contains(nombre))) {
        continue;
      }
      vistas.add(clave);
      if (firma.isNotEmpty) {
        firmas.add(firma);
      }
      resultado.add(razon);
    }
    return List<String>.unmodifiable(resultado);
  }

  /// TASK-020 (corrección de estado): tarjeta completa del asistente que
  /// reutiliza las filas visuales de P19, pero resuelve nombre, foto y
  /// categoría SOLO desde la instantánea congelada. Ningún ID de esta tarjeta
  /// se vuelve a buscar en el inventario mutable ni en `propuestaActual`.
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
            // Razones reales del backend, breves y sin repetir un nombre visible.
            if (razones.isNotEmpty) ...[
              Semantics(
                container: true,
                label: 'Razones de esta sugerencia: ${razones.join('. ')}',
                child: Column(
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
              ),
            ],
            // TASK-025/Fase C: una sola acción nueva por tarjeta, después de
            // las razones y sin duplicar «Cambiar esta prenda», «Deshacer»,
            // «Repetir combinación» ni «Guardar outfit».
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

  /// TASK-025/Fase C (P19): botón terciario discreto y su aviso asociado.
  /// Sin diálogo de confirmación (D3): aplicar no elimina datos y puede
  /// ajustarse después con «Cambiar esta prenda».
  Widget _botonUsarOutfit(AgentProposalView propuesta, int indice) {
    final viewModel = widget.viewModel;
    final ocupado =
        viewModel.usarOutfitEnCurso &&
        viewModel.idPropuestaUsada == propuesta.id;
    final esEsta = viewModel.idPropuestaUsada == propuesta.id;
    // TASK-035 (#10, parcial): ante un fallo de conexión, el aviso de
    // «recomendación incompleta» no compite con el error; este ya explica
    // por qué no hay sugerencias nuevas.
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
              child: OutlinedButton(
                key: ValueKey<String>('usar-outfit-$indice'),
                style: OutlinedButton.styleFrom(
                  backgroundColor: StyleMateTheme.complementary,
                  foregroundColor: StyleMateTheme.contrast,
                  side: const BorderSide(color: StyleMateTheme.primary),
                ),
                onPressed: ocupado
                    ? null
                    : () => viewModel.usarRecomendacionAsync(
                        propuesta,
                        widget.saveController.service,
                      ),
                child: const Text('Usar este outfit'),
              ),
            ),
          ),
          if (mensaje != null) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Container(
                key: ValueKey<String>('aviso-usar-outfit-$indice'),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: StyleMateTheme.secondary,
                  borderRadius: BorderRadius.circular(12),
                  border: const Border(
                    left: BorderSide(color: StyleMateTheme.primary, width: 4),
                  ),
                ),
                child: Text(
                  mensaje,
                  style: const TextStyle(
                    fontSize: 12,
                    color: StyleMateTheme.contrast,
                    height: 1.4,
                  ),
                ),
              ),
            ),
          ],
          if (reintentar) ...[
            const SizedBox(height: 6),
            SizedBox(
              height: 48,
              child: OutlinedButton(
                key: ValueKey<String>('reintentar-usar-outfit-$indice'),
                onPressed: () => viewModel.reintentarUsarOutfitAsync(
                  widget.saveController.service,
                ),
                child: const Text('Reintentar'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Un ID fuera del inventario de la sesión no tiene foto ni etiqueta real.
  bool _esIdDesconocido(String prendaId) {
    final viewModel = widget.viewModel;
    return viewModel.etiquetaDe(prendaId) == 'Prenda' &&
        viewModel.categoriaDe(prendaId).isEmpty;
  }

  /// TASK-022/FE: motivos del backend con etiquetas legibles. Solo aparecen
  /// dentro de la confirmación de «No me gusta».
  static const _motivosValoracion = <(String, String)>[
    ('color', 'Color'),
    ('estilo', 'Estilo'),
    ('prenda', 'Prenda'),
    ('repeticion', 'Repetición'),
  ];

  /// Estado 1: solo «Me gusta» y «No me gusta». Sin motivos ni comentario.
  Widget _valoracionInicial(OutfitResultsViewModel viewModel) {
    return Semantics(
      container: true,
      label: 'Valorar las sugerencias del asistente',
      child: Container(
        key: const ValueKey<String>('valoracion-sin-valorar'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: StyleMateTheme.complementary,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: StyleMateTheme.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '¿Te sirvieron estas sugerencias?',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                _botonValoracion(
                  clave: 'valorar-asistente-positivo',
                  etiqueta: 'Me gusta',
                  icono: flutter.Icons.favorite_border,
                  onPressed: viewModel.iniciarMeGusta,
                ),
                _botonValoracion(
                  clave: 'valorar-asistente-negativo',
                  etiqueta: 'No me gusta',
                  icono: flutter.Icons.thumb_down_alt_outlined,
                  onPressed: viewModel.iniciarNoMeGusta,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Estados 2 y 3: confirmación compacta. «Me gusta» solo ofrece comentario;
  /// «No me gusta» añade motivos opcionales. Nada se envía hasta Confirmar.
  Widget _valoracionPreparando(OutfitResultsViewModel viewModel) {
    final negativo = viewModel.valoracionPreparada == -1;
    return Semantics(
      container: true,
      label: negativo
          ? 'Confirmar valoración: no me gusta'
          : 'Confirmar valoración: me gusta',
      child: Container(
        key: const ValueKey<String>('valoracion-preparando'),
        padding: const EdgeInsets.all(12),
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
            Text(
              negativo ? '¿Qué no te gustó?' : '¿Qué te gustó?',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
            if (negativo) ...[
              const SizedBox(height: 8),
              _selectorMotivo(viewModel),
            ],
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey<String>('campo-comentario-valoracion'),
              controller: _comentarioController,
              maxLength: longitudMaximaComentarioValoracion,
              // No truncar comentario opcional; crece con la escala.
              onChanged: viewModel.cambiarComentario,
              decoration: const InputDecoration(
                labelText: 'Comentario (opcional)',
                hintText: 'Cuéntanos brevemente por qué',
                alignLabelWithHint: true,
              ),
              style: const TextStyle(
                fontSize: 13,
                color: StyleMateTheme.contrast,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      key: const ValueKey('cancelar-valoracion'),
                      onPressed: viewModel.cancelarValoracion,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: StyleMateTheme.contrast,
                      ),
                      child: const Text('Cancelar'),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: FilledButton(
                      key: const ValueKey('confirmar-valoracion'),
                      onPressed: viewModel.confirmarValoracion,
                      style: FilledButton.styleFrom(
                        backgroundColor: StyleMateTheme.primary,
                      ),
                      child: const Text('Confirmar'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Motivos opcionales y únicos. Tocar el activo lo desactiva; se puede
  /// confirmar con ninguno seleccionado.
  Widget _selectorMotivo(OutfitResultsViewModel viewModel) {
    return Semantics(
      container: true,
      label: 'Motivo de tu valoración (opcional)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '¿Por qué? (opcional)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: StyleMateTheme.contrast,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Puedes valorar sin elegir un motivo. Toca de nuevo para quitarlo.',
            style: TextStyle(
              fontSize: 11,
              color: StyleMateTheme.muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (id, etiqueta) in _motivosValoracion)
                StyleMateCatalogChip(
                  value: 'motivo-$id',
                  label: etiqueta,
                  semanticsLabel: 'Motivo $etiqueta',
                  selected: viewModel.motivoPreparado == id,
                  onSelected: (_) => viewModel.seleccionarMotivo(
                    viewModel.motivoPreparado == id ? null : id,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Petición en vuelo: sin botones que permitan un doble envío.
  Widget _valoracionEnviando() {
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey<String>('valoracion-enviando'),
        padding: const EdgeInsets.all(12),
        child: const Text(
          'Guardando tu valoración…',
          style: TextStyle(
            fontSize: 12,
            color: StyleMateTheme.muted,
            fontStyle: FontStyle.italic,
          ),
        ),
      ),
    );
  }

  /// Estado 4: confirmación breve, sin botones de valoración. «Deshacer»
  /// permanece en el bloque del asistente, fuera de esta tarjeta.
  Widget _valoracionRegistrada() {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const ValueKey<String>('valoracion-registrada'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
          border: const Border(
            left: BorderSide(color: StyleMateTheme.accent, width: 4),
          ),
        ),
        child: Row(
          children: const [
            Icon(
              flutter.Icons.favorite,
              size: 18,
              color: StyleMateTheme.accent,
            ),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                '¡Listo! Gracias por ayudarnos a mejorar.',
                key: ValueKey<String>('estado-feedback-asistente'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: StyleMateTheme.contrast,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Si la API falló, no se muestra éxito: se ofrece reintentar con los mismos
  /// motivos y comentario, o cancelar sin guardar.
  Widget _valoracionError(OutfitResultsViewModel viewModel) {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const ValueKey<String>('valoracion-error'),
        padding: const EdgeInsets.all(12),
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
              'No pudimos guardar tu valoración. ¿Lo intentamos de nuevo?',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      key: const ValueKey('cancelar-valoracion'),
                      onPressed: viewModel.cancelarValoracion,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: StyleMateTheme.contrast,
                      ),
                      child: const Text('Cancelar'),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: FilledButton(
                      key: const ValueKey('reintentar-valoracion'),
                      onPressed: viewModel.reintentarValoracion,
                      style: FilledButton.styleFrom(
                        backgroundColor: StyleMateTheme.primary,
                      ),
                      child: const Text('Reintentar'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Único punto de construcción: el ViewModel decide el estado visible.
  Widget _valorarAsistente(OutfitResultsViewModel viewModel) {
    return switch (viewModel.estadoValoracion) {
      EstadoValoracionAsistente.sinValorar => _valoracionInicial(viewModel),
      EstadoValoracionAsistente.preparando => _valoracionPreparando(viewModel),
      EstadoValoracionAsistente.enviando => _valoracionEnviando(),
      EstadoValoracionAsistente.registrada => _valoracionRegistrada(),
      EstadoValoracionAsistente.error => _valoracionError(viewModel),
    };
  }

  /// TASK-022/RF-326: confirmación breve antes de deshacer. El foco inicial
  /// está en «Cancelar» (opción segura) y no se cierra al tocar fuera.
  Future<void> _confirmarDeshacer(OutfitResultsViewModel viewModel) async {
    final confirma = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        key: const ValueKey<String>('confirmar-deshacer-dialog'),
        backgroundColor: StyleMateTheme.complementary,
        title: const Text(
          '¿Deshacer tu última valoración?',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
          ),
        ),
        content: const Text(
          'Recalcularemos tus preferencias con el resto de tus valoraciones. '
          'No se borra tu historial, no cambian tus prendas y tu recomendación '
          'actual se mantiene visible.',
          key: ValueKey<String>('confirmar-deshacer-contenido'),
          style: TextStyle(
            fontSize: 14,
            color: StyleMateTheme.muted,
            height: 1.5,
          ),
        ),
        actions: <Widget>[
          TextButton(
            key: const ValueKey<String>('confirmar-deshacer-cancel'),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop<bool>(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            key: const ValueKey<String>('confirmar-deshacer-confirm'),
            onPressed: () => Navigator.of(context).pop<bool>(true),
            child: const Text('Deshacer'),
          ),
        ],
      ),
    );
    if (confirma != true || !mounted) {
      return;
    }
    await viewModel.deshacerUltimaValoracion();
  }

  /// TASK-022/RF-326: el reset ya existente pasa por confirmación. Aclara que
  /// solo se reinician los pesos: no se tocan prendas, outfits guardados ni
  /// perfil. Sin esta confirmación un toque accidental bastaba para ejecutarlo.
  Future<void> _confirmarRestablecer(OutfitResultsViewModel viewModel) async {
    final confirma = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        key: const ValueKey<String>('confirmar-reset-dialog'),
        backgroundColor: StyleMateTheme.complementary,
        title: const Text(
          '¿Restablecer preferencias?',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
          ),
        ),
        content: const Text(
          'Solo se reinician tus preferencias del asistente. No se borran tus '
          'prendas, tus outfits guardados ni tu perfil.',
          key: ValueKey<String>('confirmar-reset-contenido'),
          style: TextStyle(
            fontSize: 14,
            color: StyleMateTheme.muted,
            height: 1.5,
          ),
        ),
        actions: <Widget>[
          TextButton(
            key: const ValueKey<String>('confirmar-reset-cancel'),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop<bool>(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            key: const ValueKey<String>('confirmar-reset-confirm'),
            onPressed: () => Navigator.of(context).pop<bool>(true),
            child: const Text('Restablecer'),
          ),
        ],
      ),
    );
    if (confirma != true || !mounted) {
      return;
    }
    await viewModel.restablecerPreferencias();
  }

  /// TASK-022/RF-326: acción explícita junto al feedback. Se deshabilita
  /// mientras la petición está en vuelo para impedir un doble deshacer.
  Widget _deshacerValoracion(OutfitResultsViewModel viewModel) {
    final ocupado = viewModel.undoEstado == EstadoAccionAsistente.enviando;
    return Align(
      alignment: Alignment.centerLeft,
      child: Tooltip(
        message: 'Deshacer última valoración',
        child: _botonValoracion(
          clave: 'deshacer-ultima-valoracion',
          etiqueta: 'Deshacer',
          semantica: 'Deshacer última valoración',
          icono: flutter.Icons.undo,
          onPressed: ocupado ? null : () => _confirmarDeshacer(viewModel),
        ),
      ),
    );
  }

  Widget _restablecerPreferencias(OutfitResultsViewModel viewModel) {
    final ocupado = viewModel.resetEstado == EstadoAccionAsistente.enviando;
    return Align(
      alignment: Alignment.centerLeft,
      child: _botonValoracion(
        clave: 'restablecer-preferencias',
        etiqueta: 'Restablecer preferencias',
        icono: flutter.Icons.restore,
        onPressed: ocupado ? null : () => _confirmarRestablecer(viewModel),
      ),
    );
  }

  Widget _botonValoracion({
    required String clave,
    required String etiqueta,
    required IconData icono,
    required VoidCallback? onPressed,
    String? semantica,
  }) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: Semantics(
      button: true,
      enabled: onPressed != null,
      label: semantica ?? etiqueta,
      excludeSemantics: true,
      child: TextButton(
        key: ValueKey<String>(clave),
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: StyleMateTheme.contrast,
          disabledForegroundColor: StyleMateTheme.contrast,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          minimumSize: Size.zero,
          alignment: Alignment.centerLeft,
          tapTargetSize: MaterialTapTargetSize.padded,
          textStyle: StyleMateChangeButton.textStyle,
        ),
        child: Wrap(
          spacing: 4,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(icono, size: 16, color: StyleMateTheme.primary),
            Text(etiqueta, style: StyleMateChangeButton.textStyle),
          ],
        ),
      ),
    ),
  );

  Widget _estadoAccion(String? mensaje, String clave) {
    if (mensaje == null || mensaje.isEmpty) {
      return const SizedBox.shrink();
    }
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          mensaje,
          key: ValueKey<String>(clave),
          style: const TextStyle(fontSize: 11, color: StyleMateTheme.muted),
        ),
      ),
    );
  }

  /// RF-317: franja fija fuera de las piezas intercambiables. La foto se
  /// resuelve por ID desde el inventario; no se duplica en la lista de roles.
  Widget _franjaAncla(OutfitResultsViewModel viewModel) {
    final foto = viewModel.fotoAncla;
    return Semantics(
      container: true,
      label:
          'Prenda fija. Combinando con: ${viewModel.etiquetaAncla ?? 'tu prenda'}',
      child: Container(
        key: const ValueKey<String>('franja-ancla'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
          border: const Border(
            left: BorderSide(color: StyleMateTheme.primary, width: 4),
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 52,
                height: 52,
                child: StyleMatePhoto(
                  imageUrl: foto,
                  semanticLabel:
                      'Foto propia de ${viewModel.etiquetaAncla ?? 'tu prenda'}',
                  cacheWidth: 104,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Prenda fija',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.primary,
                    ),
                  ),
                  Text(
                    'Combinando con: ${viewModel.etiquetaAncla ?? 'tu prenda'}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                  const Text(
                    'Está en todas las propuestas. No se puede cambiar aquí.',
                    style: TextStyle(fontSize: 11, color: StyleMateTheme.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tarjetaPropuesta(OutfitProposal propuesta, int numero) {
    final fecha = propuesta.fechaCivil ?? '';
    // TASK-046: la cabecera es la única fuente de contexto; aquí solo la
    // fecha, para no repetir ocasión/clima dentro de cada propuesta.
    final contextoVisible = fecha.isNotEmpty ? 'Fecha: $fecha' : '';
    final ancla = widget.viewModel.anclaId;
    final accesorios = propuesta.items
        .where(
          (item) => item.rol == RolPrenda.accesorio && item.garmentId != ancla,
        )
        .toList(growable: false);
    // Nunca truncar accesorios: todas las piezas reales quedan accesibles.
    final accesoriosVisibles = accesorios;
    final cartera = propuesta.items
        .where(
          (item) => item.rol == RolPrenda.cartera && item.garmentId != ancla,
        )
        .toList(growable: false);
    return StyleMateFashionBoard(
      key: ValueKey<String>('fashion-board-$numero'),
      children: [
        Semantics(
          container: true,
          child: Container(
            key: ValueKey<int>(numero),
            // TASK-037 (#15): 12 dp dentro de la tarjeta; el margen de pantalla
            // sigue siendo 16 dp y el panel selector conserva su token aprobado.
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
            decoration: BoxDecoration(
              color: StyleMateTheme.complementary,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: StyleMateTheme.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Propuesta $numero',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: StyleMateTheme.contrast,
                  ),
                ),
                if (contextoVisible.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    contextoVisible,
                    style: const TextStyle(
                      fontSize: 12,
                      color: StyleMateTheme.muted,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                for (final item in propuesta.items)
                  if (item.garmentId != ancla && !_esComplemento(item.rol))
                    _filaItem(item),
                for (final item in accesoriosVisibles)
                  _tarjetaAccesorio(item, total: accesorios.length),
                for (final item in cartera) _tarjetaAccesorio(item),
                if (accesorios.length > accesoriosVisibles.length) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    container: true,
                    child: Text(
                      'y ${accesorios.length - accesoriosVisibles.length} accesorios más',
                      style: const TextStyle(
                        fontSize: 12,
                        color: StyleMateTheme.muted,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                const Divider(color: StyleMateTheme.line, height: 1),
                const SizedBox(height: 12),
                Semantics(
                  label: 'Explicación: ${propuesta.explicacion}',
                  child: Text(
                    propuesta.explicacion,
                    style: const TextStyle(
                      fontSize: 13,
                      color: StyleMateTheme.contrast,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // TASK-085: cuando la usuaria pidió maquillaje y el agente respondió,
                // `_adjuntarMaquillaje` congela `propuesta.maquillaje` y se muestra
                // el detalle completo (look, labiales, sombras, hex y consejo).
                if (propuesta.maquillaje != null)
                  MaquillajeDetalle(
                    maquillaje: propuesta.maquillaje!,
                    fotoUrls: widget.viewModel.maquillajeFotoUrls,
                  )
                else
                  _consejo(
                    propuesta.consejoMaquillaje,
                    guiaGeneral:
                        widget.viewModel.contexto.incluirMaquillaje &&
                        widget.viewModel.avisoFallbackAsistente != null,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Todas las piezas reales se conservan; no se ocultan accesorios.

  /// TASK-085: si el agente falló, la guía se nombra y se etiqueta como
  /// **general** para no fingir una recomendación personalizada. El aviso
  /// honesto ya se muestra en «¿Por qué este look?»; aquí se diferencia el
  /// texto cromático de lo que sí vendría del asistente.
  Widget _consejo(String texto, {bool guiaGeneral = false}) {
    final titulo = guiaGeneral
        ? 'Guía cromática general'
        : 'Consejo de maquillaje';
    final aviso = guiaGeneral
        ? 'El asistente no pudo darte una sugerencia personalizada. '
              'Esta guía es general y opcional.'
        : '';
    return Semantics(
      container: true,
      label: guiaGeneral
          ? '$aviso $titulo opcional: $texto'
          : 'Consejo de maquillaje opcional: $texto',
      child: Container(
        key: const ValueKey<String>('consejo-maquillaje'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
          border: const Border(
            left: BorderSide(color: StyleMateTheme.primary, width: 4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Opcional',
              style: TextStyle(fontSize: 11, color: StyleMateTheme.muted),
            ),
            if (guiaGeneral) ...[
              const SizedBox(height: 6),
              Text(
                aviso,
                style: const TextStyle(
                  fontSize: 11,
                  color: StyleMateTheme.contrast,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              texto,
              style: const TextStyle(
                fontSize: 12,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Fila de la propuesta local: mismo componente visual que usa el
  /// asistente, con la acción RF-319 de sustituir solo esta pieza.
  Widget _filaItem(ItemPropuesta item) {
    final esComplemento =
        item.rol == RolPrenda.accesorio || item.rol == RolPrenda.cartera;
    final subtipo = esComplemento
        ? (item.subtipo != null && item.subtipo!.trim().isNotEmpty
              ? SubcategoriaCatalog.etiqueta(item.subtipo)
              : widget.viewModel.subtipoDe(item.garmentId))
        : '';
    return _filaPrenda(
      rolEtiqueta: item.rol.etiqueta,
      prendaId: item.garmentId,
      rol: item.rol,
      posicion: item.posicion,
      subtipo: subtipo,
      compacta: esComplemento,
      // El ancla nunca se ofrece como alternativa; los demás accesorios sí.
      mostrarCambiar: item.garmentId != widget.viewModel.anclaId,
    );
  }

  bool _esComplemento(RolPrenda rol) =>
      rol == RolPrenda.accesorio || rol == RolPrenda.cartera;

  /// TASK-046/P19: una tarjeta compacta por accesorio real. La foto se
  /// resuelve por ID desde el inventario propio; nunca se inventa una pieza.
  /// «Cambiar este accesorio» y «Quitar» afectan solo esta instancia.
  Widget _tarjetaAccesorio(ItemPropuesta item, {int? total}) {
    final viewModel = widget.viewModel;
    final id = item.garmentId;
    final foto = viewModel.fotoDe(id) ?? '';
    final nombre = viewModel.etiquetaDe(id);
    final subtipoId = item.subtipo ?? viewModel.subtipoDe(id);
    final subtipo = subtipoId.trim().isEmpty
        ? ''
        : SubcategoriaCatalog.etiqueta(subtipoId);
    final rolLinea = item.rol == RolPrenda.cartera
        ? 'Cartera'
        : <String>['Accesorio', if (subtipo.isNotEmpty) subtipo].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        container: true,
        label: item.rol == RolPrenda.accesorio && total != null && total > 0
            ? 'Foto de $rolLinea, ${item.rol.etiqueta} '
                  '${item.posicion + 1} de $total'
                  '${nombre.isNotEmpty ? ': $nombre' : ''}'
            : 'Foto de $rolLinea${nombre.isNotEmpty ? ': $nombre' : ''}',
        child: Container(
          key: ValueKey<String>(
            'tarjeta-${item.rol.name}-${item.posicion}-$id',
          ),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: StyleMateTheme.complementary,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: StyleMateTheme.cardBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: StyleMatePhoto(
                    imageUrl: foto,
                    semanticLabel: 'Foto propia de $nombre',
                    cacheWidth: 112,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rolLinea,
                      style: const TextStyle(
                        fontSize: 11,
                        color: StyleMateTheme.muted,
                      ),
                    ),
                    if (item.rol == RolPrenda.accesorio &&
                        total != null &&
                        total > 0) ...[
                      const SizedBox(height: 2),
                      Semantics(
                        container: true,
                        child: Text(
                          'Pieza ${item.posicion + 1} de $total',
                          key: ValueKey<String>(
                            'pieza-${item.posicion}-de-$total',
                          ),
                          style: const TextStyle(
                            fontSize: 11,
                            color: StyleMateTheme.muted,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 2),
                    Text(
                      nombre,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: StyleMateTheme.contrast,
                      ),
                    ),
                    const SizedBox(height: 4),
                    // TASK-047: mismo componente y mismo estilo que el botón
                    // canónico de `_filaPrenda`. Sin ancho fijo en «Quitar»:
                    // el Wrap reparte las dos acciones a 320 dp y el texto se
                    // envuelve sin ellipsis con escalado extremo.
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _botonCambiar(
                          texto: item.rol == RolPrenda.accesorio
                              ? 'Cambiar este accesorio'
                              : 'Cambiar esta cartera',
                          envolver: true,
                          clave:
                              'cambiar-prenda-${item.rol.name}${item.posicion > 0 ? '-${item.posicion}' : ''}',
                          nodo: _nodoCambio(item.rol, item.posicion),
                          onPressed: () {
                            _ocultarAvisoOriginal();
                            _abrirSelectorCambio(
                              item.rol,
                              id,
                              posicion: item.posicion,
                            );
                          },
                        ),
                        SizedBox(
                          height: 48,
                          child: TextButton(
                            key: ValueKey<String>(
                              'quitar-${item.rol.name}-${item.posicion}',
                            ),
                            onPressed: () {
                              _ocultarAvisoOriginal();
                              viewModel.quitarItem(item.rol, item.posicion);
                            },
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              minimumSize: Size.zero,
                              alignment: Alignment.centerLeft,
                              tapTargetSize: MaterialTapTargetSize.padded,
                              foregroundColor: StyleMateTheme.contrast,
                            ),
                            child: Builder(
                              builder: (context) =>
                                  _textoBoton(context, 'Quitar'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// TASK-047: tipografía canónima del botón de acción, reutilizada también
  /// en «Quitar». No define un estilo nuevo: es el mismo `TextStyle` que
  /// usaba el botón «Cambiar esta prenda» en `_filaPrenda`. Con escalado
  /// normal cabe en una línea; solo con fuentes del sistema muy ampliadas se
  /// degrada a dos líneas, sin ellipsis ni `FittedBox`.
  Widget _textoBoton(BuildContext context, String texto) {
    const estilo = StyleMateChangeButton.textStyle;
    return Text(texto, softWrap: true, style: estilo);
  }

  /// TASK-047: botón canónico extraído de `_filaPrenda` sin alterar su árbol
  /// ni su estilo. Solo se parametrizan el texto visible, la clave, el foco
  /// y la acción; la etiqueta Semantics es siempre el texto mostrado.
  Widget _botonCambiar({
    required String texto,
    required String clave,
    required FocusNode nodo,
    required VoidCallback onPressed,
    bool envolver = false,
  }) {
    // TASK-085: se reutiliza el componente canónico de TASK-047, compartido
    // con P14B. La clave sigue en el TextButton y el foco por instancia no
    // cambia, por lo que las pruebas de accesibilidad conservan su contrato.
    return StyleMateChangeButton(
      label: texto,
      buttonKey: ValueKey<String>(clave),
      focusNode: nodo,
      wrap: envolver,
      onPressed: onPressed,
    );
  }

  /// Componente visual compartido por P19 y por las tarjetas del asistente.
  /// Las filas del outfit resuelven por ID desde el inventario vigente; las
  /// del asistente reciben una instantánea y no consultan nada mutable.
  /// Nunca se muestran IDs ni rutas de Storage.
  Widget _filaPrenda({
    required String rolEtiqueta,
    required String prendaId,
    RolPrenda? rol,
    int? posicion,
    bool mostrarCambiar = false,
    bool evitarRepeticion = false,
    AgentItemView? sugerencia,
    String subtipo = '',
    bool compacta = false,
  }) {
    final viewModel = widget.viewModel;
    final etiqueta = sugerencia?.nombre ?? viewModel.etiquetaDe(prendaId);
    final categoria = sugerencia?.categoria ?? viewModel.categoriaDe(prendaId);
    final foto = sugerencia != null
        ? sugerencia.fotoUrl
        : viewModel.fotoDe(prendaId);
    final desconocido = sugerencia?.esDesconocido ?? _esIdDesconocido(prendaId);
    // DIS: en accesorios y cartera el rol y el subtipo ya identifican la
    // pieza; repetir «Categoría: …» es texto redundante (también en las
    // tarjetas del asistente, donde el rol llega como etiqueta).
    final etiquetaRol = rolEtiqueta.trim().toLowerCase();
    final esComplemento =
        rol == RolPrenda.accesorio ||
        rol == RolPrenda.cartera ||
        const <String>{
          'accesorio',
          'accesorios',
          'cartera',
          'carteras',
        }.contains(etiquetaRol);
    // En las tarjetas del asistente el rol YA es la categoría: repetir el
    // nombre o la categoría debajo añadiría texto sin información nueva.
    final mostrarEtiqueta =
        etiqueta.isNotEmpty &&
        (!evitarRepeticion || (etiqueta != rolEtiqueta && !desconocido));
    final mostrarCategoria =
        !esComplemento &&
        categoria.isNotEmpty &&
        (!evitarRepeticion ||
            (categoria != rolEtiqueta && categoria != etiqueta));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        label:
            'Foto de $rolEtiqueta'
            '${mostrarEtiqueta ? ': $etiqueta' : ''}'
            '${mostrarCategoria ? '. Categoría: $categoria' : ''}'
            '${subtipo.isNotEmpty ? '. Subtipo: $subtipo' : ''}'
            '${desconocido ? '. Prenda no disponible en tu armario actual.' : ''}',
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: compacta ? 48 : 64,
                height: compacta ? 48 : 64,
                child: StyleMatePhoto(
                  imageUrl: foto,
                  semanticLabel: 'Foto propia de $etiqueta',
                  cacheWidth: compacta ? 96 : 128,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rolEtiqueta,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                  if (mostrarEtiqueta) ...[
                    const SizedBox(height: 2),
                    Text(
                      etiqueta,
                      style: const TextStyle(
                        fontSize: 12,
                        color: StyleMateTheme.muted,
                      ),
                    ),
                  ],
                  if (mostrarCategoria) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Categoría: $categoria',
                      style: const TextStyle(
                        fontSize: 11,
                        color: StyleMateTheme.muted,
                      ),
                    ),
                  ],
                  if (subtipo.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtipo,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: StyleMateTheme.muted,
                      ),
                    ),
                  ],
                  // TASK-020: un ID ausente del inventario no inventa foto.
                  if (desconocido) ...[
                    const SizedBox(height: 2),
                    const Text(
                      'Sin foto disponible en tu armario actual',
                      style: TextStyle(
                        fontSize: 11,
                        color: StyleMateTheme.muted,
                      ),
                    ),
                  ],
                  // TASK-032: una sola línea a 320 dp. Foto 64, icono 16,
                  // tipografía 12 y padding 6; sin ellipsis. El texto íntegro
                  // vive en Semantics y, si el escalado del sistema no cabe,
                  // se degrada a dos líneas sin recortar palabras.
                  if (mostrarCambiar && rol != null) ...[
                    const SizedBox(height: 4),
                    // TASK-047: se sustituye el bloque por el método
                    // compartido; la clave heredada y el callback se
                    // conservan literalmente.
                    _botonCambiar(
                      texto: 'Cambiar esta prenda',
                      // Los roles principales y el primer accesorio
                      // conservan su clave heredada; las posiciones
                      // adicionales son identificables de forma única.
                      clave: rol == RolPrenda.accesorio && (posicion ?? 0) > 0
                          ? 'cambiar-prenda-${rol.name}-$posicion'
                          : 'cambiar-prenda-${rol.name}',
                      nodo: _nodoCambio(rol, posicion ?? 0),
                      onPressed: () {
                        _ocultarAvisoOriginal();
                        _abrirSelectorCambio(rol, prendaId, posicion: posicion);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Contrato v6 §3: una principal «Guardar look» y dos secundarias compactas.
  /// «Restablecer» aparece solo cuando la propuesta visible cambió y devuelve
  /// el look generado, sin tocar preferencias ni guardados.
  Widget _pie() {
    final viewModel = widget.viewModel;
    final agotado = viewModel.agotado;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _accionSecundaria(
                clave: 'otra-propuesta',
                icono: flutter.Icons.autorenew,
                etiqueta: 'Otra propuesta',
                habilitado: !agotado,
                onPressed: () {
                  _ocultarAvisoOriginal();
                  viewModel.siguiente();
                },
              ),
            ),
            if (viewModel.hayCambios) ...[
              const SizedBox(width: 8),
              Expanded(
                child: _accionSecundaria(
                  clave: 'restablecer-look',
                  icono: Icons.replay,
                  etiqueta: 'Restablecer',
                  habilitado: true,
                  onPressed: _restablecerLook,
                ),
              ),
            ],
          ],
        ),
        if (agotado)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'No hay más alternativas',
              key: ValueKey<String>('sin-alternativas'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: StyleMateTheme.muted,
                height: 1.4,
              ),
            ),
          ),
        const SizedBox(height: 12),
        _guardarAccion(),
      ],
    );
  }

  Widget _accionSecundaria({
    required String clave,
    required IconData icono,
    required String etiqueta,
    required bool habilitado,
    required VoidCallback onPressed,
  }) {
    return StyleMateButton(
      key: ValueKey(clave),
      label: etiqueta,
      onPressed: habilitado ? onPressed : null,
      enabled: habilitado,
      variant: StyleMateButtonType.secondary,
      icon: icono,
    );
  }

  void _restablecerLook() {
    widget.viewModel.restablecerLook();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Look restablecido.'),
        duration: Duration(seconds: 4),
      ),
    );
  }

  /// RF-314: única acción principal. El éxito se confirma con Snackbar, sin
  /// panel permanente; los errores sí permanecen hasta el reintento.
  Widget _guardarAccion() {
    final control = widget.saveController;
    final estado = control.estado;
    final habilitado = control.habilitado;
    final (String etiqueta, IconData icono) = switch (estado) {
      EstadoGuardado.guardando => ('Guardando…', flutter.Icons.hourglass_empty),
      EstadoGuardado.guardado => ('Guardado', flutter.Icons.bookmark),
      EstadoGuardado.error => ('Reintentar', flutter.Icons.bookmark_border),
      EstadoGuardado.listo => ('Guardar look', flutter.Icons.bookmark_border),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StyleMateButton(
          key: const ValueKey('guardar-outfit'),
          label: etiqueta,
          onPressed: habilitado ? _guardar : null,
          enabled: habilitado,
          isLoading: estado == EstadoGuardado.guardando,
          icon: icono,
        ),
        if (estado == EstadoGuardado.error)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'No pudimos guardar el outfit. ${control.mensajeError ?? ''}',
                key: const ValueKey<String>('error-guardado'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: StyleMateTheme.contrast,
                  height: 1.3,
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// RF-315: bloque honesto y diferenciado que se AÑADE a los estados de
  /// P19/P19B sin borrar sus textos ni sus acciones aprobadas.
  Widget _bloqueCero() {
    final cero = _ceroResultado();
    if (cero == null) {
      return const SizedBox.shrink();
    }
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: ValueKey<String>('cero-${cero.motivo.name}'),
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
            Text(
              cero.titulo,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              cero.explicacion,
              style: const TextStyle(
                fontSize: 12,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              cero.nota,
              style: const TextStyle(
                fontSize: 11,
                color: StyleMateTheme.muted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tu selección sigue siendo: ${cero.contextoVisible}. Relajar estos '
              'interruptores no cambia esos valores.',
              style: const TextStyle(
                fontSize: 11,
                color: StyleMateTheme.muted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: StyleMateConstants.buttonHeight,
              child: FilledButton(
                key: const ValueKey('ir-mi-armario'),
                onPressed: _volverAlArmario,
                style: FilledButton.styleFrom(
                  backgroundColor: StyleMateTheme.contrast,
                ),
                child: const Text('Ir a Mi armario'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: StyleMateConstants.buttonHeight,
              child: OutlinedButton(
                key: const ValueKey('editar-seleccion'),
                onPressed: _editarSeleccion,
                child: const Text('Editar selección'),
              ),
            ),
            const SizedBox(height: 16),
            _preferenciasOpcionales(),
          ],
        ),
      ),
    );
  }

  Widget _preferenciasOpcionales() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Preferencias opcionales',
          key: ValueKey<String>('preferencias-opcionales'),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
          ),
        ),
        // Material propio: el ListTile pinta su fondo sobre el DecoratedBox
        // contenedor; sin este Material el ripple quedaría oculto (assert de
        // Flutter 3.50) y el contraste del interruptor no sería fiable.
        Material(
          color: Colors.transparent,
          child: SwitchListTile(
            key: const ValueKey('pref-estilo'),
            contentPadding: EdgeInsets.zero,
            value: _relajarEstilo,
            onChanged: (valor) => setState(() => _relajarEstilo = valor),
            title: const Text('Relajar la preferencia de estilo'),
            subtitle: const Text(
              'Deja de filtrar por el estilo elegido; conserva clima, ocasión y '
              'calzado.',
            ),
          ),
        ),
        Material(
          color: Colors.transparent,
          child: SwitchListTile(
            key: const ValueKey('pref-color'),
            contentPadding: EdgeInsets.zero,
            value: _relajarColor,
            onChanged: (valor) => setState(() => _relajarColor = valor),
            title: const Text('Relajar la preferencia de color'),
            subtitle: const Text(
              'Deja de filtrar por el color elegido; conserva clima, ocasión y '
              'calzado.',
            ),
          ),
        ),
        Material(
          color: Colors.transparent,
          child: SwitchListTile(
            key: const ValueKey('pref-complementos'),
            contentPadding: EdgeInsets.zero,
            value: _relajarComplementos,
            onChanged: (valor) => setState(() => _relajarComplementos = valor),
            title: const Text('No exigir accesorio ni cartera'),
            subtitle: const Text(
              'Permite propuestas sin esos complementos; nunca inventa una '
              'pieza.',
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: StyleMateConstants.buttonHeight,
          child: OutlinedButton(
            key: const ValueKey('buscar-opcionales'),
            onPressed: _buscarConOpcionales,
            child: const Text('Buscar con estas preferencias'),
          ),
        ),
        if (_notaOpcionales != null) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              _notaOpcionales!,
              key: const ValueKey<String>('nota-opcionales'),
              style: const TextStyle(
                fontSize: 11,
                color: StyleMateTheme.muted,
                height: 1.4,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _insuficiente() {
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: StyleMateTheme.secondary,
              borderRadius: BorderRadius.circular(14),
              border: const Border(
                left: BorderSide(color: StyleMateTheme.primary, width: 4),
              ),
            ),
            child: Text(
              widget.viewModel.mensaje,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: StyleMateConstants.buttonHeight,
            child: FilledButton(
              onPressed: _volverAlArmario,
              style: FilledButton.styleFrom(
                backgroundColor: StyleMateTheme.contrast,
              ),
              child: const Text('Volver a mi armario'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sinCoincidencias() {
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: StyleMateTheme.secondary,
              borderRadius: BorderRadius.circular(14),
              border: const Border(
                left: BorderSide(color: StyleMateTheme.primary, width: 4),
              ),
            ),
            child: Text(
              widget.viewModel.mensaje,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'No cambiamos tu elección ni usamos otro tipo de calzado sin tu permiso.',
            style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: StyleMateConstants.buttonHeight,
            child: FilledButton(
              key: const ValueKey('cambiar-preferencia'),
              onPressed: _cambiarPreferencia,
              style: FilledButton.styleFrom(
                backgroundColor: StyleMateTheme.contrast,
              ),
              child: const Text('Cambiar preferencia'),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: StyleMateConstants.buttonHeight,
            child: OutlinedButton(
              onPressed: _volverAlArmario,
              child: const Text('Volver a mi armario'),
            ),
          ),
        ],
      ),
    );
  }
}

/// TASK-024/Fase B: selector visual de alternativas compatibles (P19).
///
/// Solo presenta lo que el ViewModel ya resolvió con las reglas RF-319/320.
/// No filtra, no puntúa, no guarda y no construye URLs: foto y nombre salen
/// de `fotoDe` y `etiquetaDe`. La prenda actual se identifica en la cabecera;
/// nunca es una celda elegible.
class _SelectorPrendaSheet extends StatefulWidget {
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

  /// RF-404: posición del accesorio que se sustituye. `null` es el
  /// comportamiento heredado de un único ID por rol.
  final int? posicion;

  /// RF-406: acción del vacío de accesorio/cartera. Opcional para no alterar
  /// los roles principales ni las pruebas aprobadas del selector.
  final Future<void> Function()? onRegistrarAccesorio;

  @override
  State<_SelectorPrendaSheet> createState() => _SelectorPrendaSheetState();
}

class _SelectorPrendaSheetState extends State<_SelectorPrendaSheet> {
  late List<Garment> _alternativas;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _preparar();
    widget.viewModel.addListener(_onViewModelChanged);
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onViewModelChanged);
    super.dispose();
  }

  /// La consulta es local y pura: se calcula una sola vez al abrir. No hay
  /// skeleton decorativo; el error solo aparece si ocurre una excepción real.
  void _preparar() {
    try {
      _alternativas = widget.viewModel.alternativasDelRol(
        widget.rol,
        posicion: widget.posicion,
      );
      _error = null;
    } catch (error) {
      _alternativas = const <Garment>[];
      _error = error;
    }
  }

  /// TASK-027: si el inventario cambia mientras el panel sigue abierto, el
  /// ViewModel notifica y aquí se recalculan las alternativas sin exigir que
  /// la usuaria cierre y vuelva a abrir. El ViewModel cachea por firma estable:
  /// cuando no hay cambio devuelve la misma lista y no se reconstruye nada.
  void _onViewModelChanged() {
    if (!mounted) {
      return;
    }
    try {
      final actuales = widget.viewModel.alternativasDelRol(
        widget.rol,
        posicion: widget.posicion,
      );
      if (identical(actuales, _alternativas) && _error == null) {
        return;
      }
      setState(() {
        _alternativas = actuales;
        _error = null;
      });
    } catch (error) {
      // TASK-037 (#18): se publica el estado de error ya existente del panel
      // (texto acordado y «Reintentar»); el conjunto queda intacto.
      if (!mounted) {
        return;
      }
      setState(() {
        _alternativas = const <Garment>[];
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Tope de seguridad, no altura fija: solo limita si el contenido excede
    // el espacio. Con una opción o sin opciones el panel queda compacto.
    final margen = kIsWeb ? 48.0 : 24.0;
    final tope = MediaQuery.sizeOf(context).height - margen;
    return Focus(
      key: const ValueKey<String>('selector-panel'),
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          Navigator.of(context).pop();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: tope > 0 ? tope : 0),
        child: SafeArea(
          // TASK-038 (obs. 17): el botón «Cancelar» se superpone como último
          // hijo del Stack. Así el recorrido Semantics termina en él
          // (título → ayuda → «En uso» → opciones/estado vacío → «Cancelar»)
          // sin desplazar ni un píxel el diseño aprobado. El foco sigue
          // entrando en «Cancelar» por su `autofocus` (excepción documentada).
          child: Stack(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _cabecera(),
                  _franjaEnUso(),
                  const Divider(color: StyleMateTheme.line, height: 1),
                  Flexible(child: _cuerpo()),
                ],
              ),
              Positioned(
                top: 12,
                right: 12,
                height: 48,
                child: Semantics(
                  // Nodo explícito: en Flutter 3.50 `container` por omisión es
                  // false y el texto se fusionaría con la cabecera (obs. 17).
                  container: true,
                  button: true,
                  label: 'Cancelar sin cambios',
                  child: TextButton(
                    key: const ValueKey<String>('selector-cancelar'),
                    autofocus: true,
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cabecera() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cambiar ${widget.rol.etiqueta.toLowerCase()}',
                  key: const ValueKey<String>('selector-titulo'),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: StyleMateTheme.contrast,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Elige otra prenda compatible de tu armario. Tu prenda '
                  'principal y las demás piezas siguen igual.',
                  key: ValueKey<String>('selector-ayuda'),
                  style: TextStyle(
                    fontSize: 12,
                    color: StyleMateTheme.muted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // TASK-038: se conserva el hueco del botón (48 + 8 de separación +
          // 12 del padding derecho de esta Row = 68 dp) para que el texto no
          // se desplace. El botón real vive ahora al final del árbol Semantics.
          const SizedBox(width: 48, height: 48),
        ],
      ),
    );
  }

  Widget _franjaEnUso() {
    final viewModel = widget.viewModel;
    final foto = viewModel.fotoDe(widget.prendaId);
    final nombre = viewModel.etiquetaDe(widget.prendaId);
    // Todos los nombres se mantienen completos y pueden envolver.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Semantics(
        container: true,
        label: 'En uso: $nombre',
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 48,
                height: 48,
                child: StyleMatePhoto(
                  key: const ValueKey<String>('selector-foto-actual'),
                  imageUrl: foto,
                  semanticLabel: 'Foto actual de $nombre',
                  cacheWidth: 96,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                nombre,
                key: const ValueKey<String>('selector-nombre-actual'),
                softWrap: true,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: StyleMateTheme.contrast,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              key: const ValueKey<String>('selector-badge-en-uso'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: StyleMateTheme.secondary,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: StyleMateTheme.primary),
              ),
              child: const Text(
                'En uso',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: StyleMateTheme.contrast,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cuerpo() {
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text(
              'No pudimos cargar las opciones. Tu conjunto no cambió.',
              key: ValueKey<String>('selector-error'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: OutlinedButton(
                key: const ValueKey<String>('selector-reintentar'),
                onPressed: () => setState(_preparar),
                child: const Text('Reintentar'),
              ),
            ),
          ],
        ),
      );
    }
    if (_alternativas.isEmpty) {
      // TASK-027/DIS + RF-406: estado vacío compacto y honesto. Se retira la
      // frase provisional de TASK-034 (podía ser falsa): los dos textos son
      // los acordados por DIS para todos los roles. Solo accesorio/cartera
      // añaden las dos acciones dentro del mismo cuerpo lavanda ya existente.
      final esComplemento =
          widget.rol == RolPrenda.accesorio || widget.rol == RolPrenda.cartera;
      // El lavanda se aplica SIN padding extra para no cambiar la altura
      // compacta ya verificada en TASK-027 para los roles principales.
      return DecoratedBox(
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
          border: const Border(
            left: BorderSide(color: StyleMateTheme.primary, width: 4),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text(
                'No hay otra prenda que encaje aquí.',
                key: ValueKey<String>('selector-vacio-1'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: StyleMateTheme.contrast,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Las demás prendas de tu armario no cumplen una condición de '
                'este conjunto: disponibilidad, clima, ocasión, estilo, '
                'calzado o color. Tu prenda principal se mantiene fija y tu '
                'conjunto sigue igual.',
                key: ValueKey<String>('selector-vacio-2'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: StyleMateTheme.muted,
                  height: 1.4,
                ),
              ),
              if (esComplemento) ...[
                const SizedBox(height: 16),
                Semantics(
                  button: true,
                  label: 'Continuar sin accesorios',
                  child: SizedBox(
                    height: 48,
                    child: FilledButton(
                      key: const ValueKey<String>(
                        'selector-continuar-sin-accesorios',
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      style: FilledButton.styleFrom(
                        backgroundColor: StyleMateTheme.primary,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      child: const Text('Continuar sin accesorios'),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Semantics(
                  button: true,
                  label: 'Registrar un accesorio',
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      key: const ValueKey<String>(
                        'selector-registrar-accesorio',
                      ),
                      onPressed: widget.onRegistrarAccesorio == null
                          ? null
                          : _registrarAccesorio,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: StyleMateTheme.contrast,
                        side: const BorderSide(color: StyleMateTheme.primary),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      child: const Text('Registrar un accesorio'),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columnas = _columnas(constraints.maxWidth);
        const separacion = 10.0;
        final anchoCelda =
            (constraints.maxWidth - separacion * (columnas + 1)) / columnas;
        // TASK-037 (#16): el nombre de accesorio/cartera puede ocupar dos
        // líneas; 121 px (1 sobre el rango aproximado 104-120 de TASK-027)
        // evita el desborde medido en la regression. Roles principales: 112 px.
        final esComplemento =
            widget.rol == RolPrenda.accesorio ||
            widget.rol == RolPrenda.cartera;
        final altoCelda = kIsWeb
            ? 136.0
            : esComplemento
            ? 121.0
            : 112.0;
        return Scrollbar(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: GridView.builder(
              key: const ValueKey<String>('selector-cuadricula'),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _alternativas.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columnas,
                crossAxisSpacing: separacion,
                mainAxisSpacing: separacion,
                childAspectRatio: anchoCelda / altoCelda,
              ),
              itemBuilder: (context, indice) => _celda(_alternativas[indice]),
            ),
          ),
        );
      },
    );
  }

  /// TASK-035/TASK-027/DIS: 3 columnas por debajo de 360 px, 4 desde 400 px
  /// (también en Web), sin cambiar el orden de las opciones.
  static int _columnas(double ancho) {
    if (ancho >= 400) {
      return 4;
    }
    return 3;
  }

  Widget _celda(Garment prenda) => _CeldaAlternativa(
    prendaId: prenda.id,
    nombre: widget.viewModel.etiquetaDe(prenda.id),
    foto: widget.viewModel.fotoDe(prenda.id),
    // TASK-037 (#16): TASK-035 prevalece para accesorio/cartera; los roles
    // principales conservan una línea con ellipsis y Semantics íntegro.
    nombreCompleto:
        widget.rol == RolPrenda.accesorio || widget.rol == RolPrenda.cartera,
    onElegir: () => _elegir(prenda.id),
  );

  /// RF-406: cierra el panel SIN aplicar cambios antes de abrir el flujo M2
  /// existente, para que el retorno no apile una segunda instancia de P19 ni
  /// regenere silenciosamente. El callback vive en la app (main.dart).
  Future<void> _registrarAccesorio() async {
    final registrar = widget.onRegistrarAccesorio;
    if (registrar == null) {
      return;
    }
    if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
    await registrar();
  }

  Future<void> _elegir(String prendaId) async {
    final aplicado = widget.viewModel.aplicarAlternativa(
      widget.rol,
      prendaId,
      posicion: widget.posicion,
    );
    if (!mounted) {
      return;
    }
    // `false` = revalidación rechazó el ID: la vista lo informa con un aviso
    // honesto. `true` = sustitución aplicada. El ancla y el agente intactos.
    Navigator.of(context).pop(aplicado);
  }
}

/// TASK-027/DIS: contenedor del selector en Web. Extraído como widget sin
/// lógica de negocio para poder verificar sus límites de ancho y alto con
/// pruebas de widget sin depender de un navegador. Ancho máximo ~520 px,
/// altura igual al contenido y tope de seguridad de 48 px por encima y abajo.
class SelectorPrendaDialogoWeb extends StatelessWidget {
  const SelectorPrendaDialogoWeb({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tope = MediaQuery.sizeOf(context).height - 48;
    return Center(
      child: Dialog(
        key: const ValueKey<String>('selector-panel-web'),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        backgroundColor: StyleMateTheme.complementary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: tope > 0 ? tope : 0,
        ),
        child: child,
      ),
    );
  }
}

/// TASK-027/DIS: celda compacta con miniatura real y nombre único. Toda la
/// celda es el objetivo (≥48 px) y muestra borde violeta cuando tiene foco.
class _CeldaAlternativa extends StatefulWidget {
  const _CeldaAlternativa({
    required this.prendaId,
    required this.nombre,
    required this.foto,
    required this.nombreCompleto,
    required this.onElegir,
  });

  final String prendaId;
  final String nombre;
  final String? foto;
  final bool nombreCompleto;
  final VoidCallback onElegir;

  @override
  State<_CeldaAlternativa> createState() => _CeldaAlternativaState();
}

class _CeldaAlternativaState extends State<_CeldaAlternativa> {
  bool _enfocado = false;

  @override
  Widget build(BuildContext context) {
    final tamano = kIsWeb ? 96.0 : 72.0;
    return Focus(
      onFocusChange: (enfocado) {
        if (enfocado != _enfocado) {
          setState(() => _enfocado = enfocado);
        }
      },
      child: Semantics(
        button: true,
        enabled: true,
        label: 'Elegir ${widget.nombre}',
        child: ExcludeSemantics(
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 120),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              // Borde transparente cuando no hay foco: no desplaza la celda.
              border: Border.all(
                color: _enfocado ? StyleMateTheme.primary : Colors.transparent,
                width: 2,
              ),
            ),
            child: InkWell(
              key: ValueKey<String>('selector-opcion-${widget.prendaId}'),
              borderRadius: BorderRadius.circular(12),
              onTap: widget.onElegir,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: tamano,
                        height: tamano,
                        child: StyleMatePhoto(
                          key: ValueKey<String>(
                            'selector-foto-${widget.prendaId}',
                          ),
                          imageUrl: widget.foto,
                          semanticLabel: 'Foto propia de ${widget.nombre}',
                          cacheWidth: (tamano * 2).round(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.nombre,
                      key: ValueKey<String>(
                        'selector-nombre-${widget.prendaId}',
                      ),
                      softWrap: true,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: StyleMateTheme.contrast,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
