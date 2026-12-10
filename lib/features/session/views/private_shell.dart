import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_empty_state.dart';
import 'package:stylemate/core/widgets/stylemate_loading.dart';
import 'package:stylemate/features/assistant/views/assistant_chat_sheet.dart';
import 'package:stylemate/features/assistant/widgets/assistant_bubble.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/views/history_dialogs.dart'
    show FechaPicker;
import 'package:stylemate/features/history/views/history_tab.dart';
import 'package:stylemate/features/home/views/home_screen.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/profile/views/profile_screen.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

/// Permite volver a Armario sin apilar rutas ni reiniciar `IndexedStack`.
class VolverAlArmarioScope extends InheritedWidget {
  const VolverAlArmarioScope({
    super.key,
    required this.onVolverAlArmario,
    required super.child,
  });

  final VoidCallback onVolverAlArmario;

  static VolverAlArmarioScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<VolverAlArmarioScope>();

  @override
  bool updateShouldNotify(VolverAlArmarioScope oldWidget) =>
      oldWidget.onVolverAlArmario != onVolverAlArmario;
}

/// Shell privado con cuatro destinos y estado por pestaña.
///
/// TASK-192: «Inicio» es el primer destino (portada Old Money) y conserva los
/// tres destinos existentes: Armario, Historial y Perfil. El shell no crea
/// ViewModels nuevos de producto: los toma de las pantallas que ya recibe
/// (`ProfileScreen`, `HistoryTab`) y del armario de la sesión, porque
/// `main.dart` no forma parte de esta tarjeta.
///
/// TASK-127: la sección de maquillaje se retiró de la interfaz por decisión de
/// Viviana (app de moda, no de belleza). El código y el backend de M5 siguen
/// intactos hasta la revisión formal del DERCAS.
class PrivateShell extends StatefulWidget {
  const PrivateShell({
    super.key,
    required this.profile,
    required this.wardrobe,
    this.history,
    this.wardrobeViewModel,
  });

  final Widget profile;
  final Widget wardrobe;
  final Widget? history;
  final WardrobeViewModel? wardrobeViewModel;

  @override
  State<PrivateShell> createState() => _PrivateShellState();
}

class _PrivateShellState extends State<PrivateShell> {
  int _index = 0;
  bool _recargando = false;

  /// TASK-118: posición de la burbuja del asistente dentro del área segura.
  /// Se conserva mientras el shell viva; no se persiste entre sesiones.
  Offset? _burbujaOffset;

  static const double _margenBurbuja = 8;

  /// Arranca a la izquierda, lejos del FAB «+» del armario (abajo a la derecha).
  Offset _posicionInicialBurbuja(Size area) =>
      _limitarBurbuja(Offset(_margenBurbuja, area.height * 0.35), area);

  /// Mantiene la burbuja completa dentro del área segura.
  Offset _limitarBurbuja(Offset posicion, Size area) {
    final maxX = (area.width - AssistantBubble.tamano - _margenBurbuja)
        .clamp(_margenBurbuja, double.infinity)
        .toDouble();
    final maxY = (area.height - AssistantBubble.tamano - _margenBurbuja)
        .clamp(_margenBurbuja, double.infinity)
        .toDouble();
    return Offset(
      posicion.dx.clamp(_margenBurbuja, maxX),
      posicion.dy.clamp(_margenBurbuja, maxY),
    );
  }

  /// Un arrastre mueve la burbuja; nunca abre el chat. El toque sigue siendo
  /// competencia del `InkWell` interno de la burbuja.
  void _moverBurbuja(Offset delta, Size area) {
    final actual = _burbujaOffset ?? _posicionInicialBurbuja(area);
    final nuevo = _limitarBurbuja(actual + delta, area);
    if (nuevo == actual) {
      return;
    }
    setState(() => _burbujaOffset = nuevo);
  }

  void _irAlArmario() => _onDestinoSeleccionado(1);

  /// TASK-116: abre el asistente sobre el shell. La hoja crea su propio
  /// `OutfitGenerationViewModel` y lo libera al cerrarse; no comparte estado
  /// con las rutas apiladas de outfits.
  Future<void> _abrirAsistente(WardrobeViewModel wardrobe) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AssistantChatSheet(wardrobe: wardrobe),
    );
  }

  /// Las URLs firmadas se renuevan UNA sola vez por ejecución de la app:
  /// regenerarlas en cada pestaña invalida la caché de imágenes.
  bool _fotosRefrescadas = false;

  Future<void> _onDestinoSeleccionado(int index) async {
    if (_recargando) return;
    final inventario = widget.wardrobeViewModel;
    if (inventario == null || !inventario.invalido) {
      if (inventario != null && !_fotosRefrescadas) {
        _fotosRefrescadas = true;
        unawaited(inventario.refrescarFotos());
      }
      if (mounted) setState(() => _index = index);
      return;
    }

    _recargando = true;
    if (mounted) setState(() {});
    try {
      await inventario.reloadIfInvalid();
    } finally {
      _recargando = false;
    }
    if (!mounted) return;
    setState(() => _index = index);
  }

  /// Las pantallas llegan ya construidas desde `main.dart` (fuera de esta
  /// tarjeta): el shell solo lee sus ViewModels públicos para Inicio.
  ProfileViewModel? get _perfilViewModel {
    final perfil = widget.profile;
    return perfil is ProfileScreen ? perfil.viewModel : null;
  }

  HistorialViewModel? get _historialViewModel {
    final historial = widget.history;
    return historial is HistoryTab ? historial.viewModel : null;
  }

  SavedOutfitService? get _savedOutfitService {
    final perfil = widget.profile;
    return perfil is ProfileScreen ? perfil.savedOutfitService : null;
  }

  FechaPicker? get _selectorFecha {
    final historial = widget.history;
    return historial is HistoryTab ? historial.selectorFecha : null;
  }

  @override
  Widget build(BuildContext context) {
    const semanticLoading = 'Actualizando tu armario…';

    return Scaffold(
      backgroundColor: StyleMateTheme.complementary,
      body: SafeArea(
        bottom: false,
        child: VolverAlArmarioScope(
          onVolverAlArmario: _irAlArmario,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final area = constraints.biggest;
              final posicion = _limitarBurbuja(
                _burbujaOffset ?? _posicionInicialBurbuja(area),
                area,
              );
              return Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  IndexedStack(
                    index: _index,
                    children: <Widget>[
                      // TASK-192: Inicio primero, con el armario de la sesión y
                      // los ViewModels ya existentes de Perfil e Historial.
                      HomeScreen(
                        wardrobe: widget.wardrobeViewModel,
                        profile: _perfilViewModel,
                        historial: _historialViewModel,
                        savedOutfits: _savedOutfitService,
                        selectorFecha: _selectorFecha,
                        onOpenAssistant: widget.wardrobeViewModel == null
                            ? null
                            : () => unawaited(
                                _abrirAsistente(widget.wardrobeViewModel!),
                              ),
                      ),
                      widget.wardrobe,
                      widget.history ??
                          const StyleMateEmptyState(
                            title: 'Historial no disponible',
                            message:
                                'No hay historial disponible en esta sesión.',
                          ),
                      widget.profile,
                    ],
                  ),
                  // TASK-116/118: burbuja del asistente sobre las pestañas,
                  // arrastrable y sin tapar el FAB «+» del armario. Solo
                  // aparece cuando el shell tiene el armario de la sesión.
                  if (widget.wardrobeViewModel != null)
                    Positioned(
                      left: posicion.dx,
                      top: posicion.dy,
                      child: GestureDetector(
                        onPanUpdate: (detalle) =>
                            _moverBurbuja(detalle.delta, area),
                        child: AssistantBubble(
                          onPressed: () => unawaited(
                            _abrirAsistente(widget.wardrobeViewModel!),
                          ),
                        ),
                      ),
                    ),
                  if (_recargando)
                    Positioned.fill(
                      child: AbsorbPointer(
                        child: ColoredBox(
                          color: StyleMateTheme.complementary.withValues(
                            alpha: 0.92,
                          ),
                          child: const StyleMateLoading(
                            message: semanticLoading,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
      bottomNavigationBar: _BarraNavegacion(
        selectedIndex: _index,
        onDestinationSelected: _onDestinoSeleccionado,
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Inicio',
            tooltip: 'Inicio',
          ),
          NavigationDestination(
            icon: Icon(Icons.checkroom_outlined),
            selectedIcon: Icon(Icons.checkroom),
            label: 'Armario',
            tooltip: 'Armario',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'Historial',
            tooltip: 'Historial',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Perfil',
            tooltip: 'Perfil',
          ),
        ],
      ),
    );
  }
}

/// Barra inferior con cuatro destinos (TASK-118).
///
/// Reproduce el contrato visual y semántico de `StyleMateNavigationBar`
/// (fondo, borde, altura adaptable al texto, indicador lavanda y etiqueta de
/// «Navegación principal») sin su aserción fija de cinco secciones: esa
/// aserción pertenece al diseño anterior con la pestaña Outfits y vive en un
/// archivo fuera de esta tarjeta.
class _BarraNavegacion extends StatelessWidget {
  const _BarraNavegacion({
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<NavigationDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final height = 72 + ((textScale - 1).clamp(0.0, 2.0) * 32);
    return SafeArea(
      top: false,
      child: Semantics(
        container: true,
        label: 'Navegación principal',
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: StyleMateTheme.complementary,
            border: Border(top: BorderSide(color: StyleMateTheme.cardBorder)),
          ),
          child: NavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: onDestinationSelected,
            backgroundColor: StyleMateTheme.complementary,
            surfaceTintColor: StyleMateTheme.complementary,
            elevation: 0,
            height: height,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            indicatorColor: StyleMateTheme.secondary,
            destinations: destinations,
          ),
        ),
      ),
    );
  }
}
