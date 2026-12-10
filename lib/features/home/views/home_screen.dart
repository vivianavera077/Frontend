import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/views/history_dialogs.dart'
    show FechaPicker, pedirFechaPlan;
import 'package:stylemate/features/home/data/home_look_cache.dart';
import 'package:stylemate/features/home/view_models/home_view_model.dart';
import 'package:stylemate/features/home/widgets/home_sections.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

/// P-Inicio: portada Old Money del shell privado.
///
/// Reutiliza los ViewModels ya creados por la sesión (armario, perfil e
/// historial) y el mismo motor/IA de outfits. No consulta endpoints nuevos,
/// no duplica reglas y no inventa prendas, temperaturas ni cifras: todo dato
/// ausente se informa como tal.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.wardrobe,
    this.profile,
    this.historial,
    this.savedOutfits,
    this.outfitGeneration,
    this.cache = const HomeLookCache(),
    this.reloj,
    this.selectorFecha,
    this.onOpenAssistant,
  });

  final WardrobeViewModel? wardrobe;
  final ProfileViewModel? profile;
  final HistorialViewModel? historial;
  final SavedOutfitService? savedOutfits;

  /// Motor de generación ya existente. Si falta y hay armario, Inicio crea uno
  /// con el servicio real del estilista y lo libera al salir.
  final OutfitGenerationViewModel? outfitGeneration;
  final HomeLookCache cache;
  final Reloj? reloj;
  final FechaPicker? selectorFecha;
  final VoidCallback? onOpenAssistant;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late HomeViewModel _vm;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _vm = _crearViewModel();
    unawaited(_vm.iniciar());
  }

  HomeViewModel _crearViewModel() => HomeViewModel(
    wardrobe: widget.wardrobe,
    profile: widget.profile,
    historial: widget.historial,
    savedOutfits: widget.savedOutfits,
    outfitGeneration: widget.outfitGeneration,
    cache: widget.cache,
    reloj: widget.reloj,
  );

  @override
  void didUpdateWidget(HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final cambiaron =
        oldWidget.wardrobe != widget.wardrobe ||
        oldWidget.profile != widget.profile ||
        oldWidget.historial != widget.historial ||
        oldWidget.savedOutfits != widget.savedOutfits ||
        oldWidget.outfitGeneration != widget.outfitGeneration ||
        oldWidget.cache != widget.cache ||
        oldWidget.reloj != widget.reloj;
    if (!cambiaron) {
      return;
    }
    _vm.dispose();
    _vm = _crearViewModel();
    unawaited(_vm.iniciar());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Si la app quedó abierta y cambió el día civil, el look se regenera.
    if (state == AppLifecycleState.resumed) {
      _vm.verificarDia();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _vm.dispose();
    super.dispose();
  }

  /// Abre el selector real de fecha de planificación (nunca hoy ni pasado) y
  /// reutiliza el flujo de planes del historial para el look mostrado.
  Future<void> _agendar() async {
    final fecha = await pedirFechaPlan(
      context: context,
      hoy: _vm.hoy,
      picker: widget.selectorFecha,
    );
    if (fecha == null || !mounted) {
      return;
    }
    await _vm.planificarLook(fecha);
  }

  /// La MISMA ruta que el botón «+» del armario (`WardrobeRoutes.register`).
  Future<void> _abrirRegistro() async {
    final registrado = await Navigator.of(context)
        .pushNamed<bool>(WardrobeRoutes.register);
    if (!mounted || registrado != true) {
      return;
    }
    final armario = widget.wardrobe;
    if (armario == null) {
      return;
    }
    armario.markInvalido();
    await armario.load();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: const ValueKey<String>('home-screen'),
      color: HomePalette.fondo,
      child: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) {
          final aviso = _vm.aviso;
          final look = _vm.look;
          return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                HomeHeader(
                  saludo: _vm.saludoCompleto,
                  onAbrirEstilista: widget.onOpenAssistant,
                ),
                const SizedBox(height: 16),
                if (aviso != null)
                  HomeAviso(
                    mensaje: aviso,
                    esError: _vm.avisoEsError,
                    onCerrar: _vm.descartarAviso,
                  ),
                HomeLookCard(
                  cargando: _vm.cargandoLook,
                  look: look,
                  mensaje: _vm.mensajeLook,
                  regenerando: _vm.regenerando,
                  planificando: _vm.planificando,
                  onReintentar: _vm.estadoLook == EstadoLook.error
                      ? _vm.reintentarLook
                      : null,
                  onOtroLook: look == null ? null : _vm.otroLook,
                  onAgendar: look == null ? null : _agendar,
                ),
                const SizedBox(height: 18),
                HomeAgendaSection(
                  hoy: _vm.hoy,
                  dias: _vm.agenda,
                  cargando: _vm.agendaCargando,
                  mensaje: _vm.agendaMensaje,
                  // TASK-201: Planificar abre el mismo Estilista IA que la
                  // píldora (la hoja AssistantChatSheet que monta el shell),
                  // no el flujo de planificación. Agendar en la tarjeta del
                  // look conserva `_agendar`.
                  puedePlanificar: widget.onOpenAssistant != null,
                  planificando: false,
                  onPlanificar: widget.onOpenAssistant,
                ),
                const SizedBox(height: 18),
                HomeWardrobeSummary(
                  disponibles: _vm.prendasDisponibles,
                  totales: _vm.prendasTotales,
                  mostrarAnillo: _vm.hayArmario,
                  onAnadir: _abrirRegistro,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
