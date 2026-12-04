import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_empty_state.dart';
import 'package:stylemate/core/widgets/stylemate_loading.dart';
import 'package:stylemate/core/widgets/stylemate_navigation_bar.dart';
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

/// Shell privado con exactamente cinco destinos y estado por pestaña.
class PrivateShell extends StatefulWidget {
  const PrivateShell({
    super.key,
    required this.profile,
    required this.wardrobe,
    this.outfits,
    this.history,
    this.maquillaje,
    this.wardrobeViewModel,
  });

  final Widget profile;
  final Widget wardrobe;
  final Widget? outfits;
  final Widget? history;
  final Widget? maquillaje;
  final WardrobeViewModel? wardrobeViewModel;

  @override
  State<PrivateShell> createState() => _PrivateShellState();
}

class _PrivateShellState extends State<PrivateShell> {
  int _index = 0;
  bool _recargando = false;

  void _irAlArmario() => _onDestinoSeleccionado(0);

  Future<void> _onDestinoSeleccionado(int index) async {
    if (_recargando) return;
    final inventario = widget.wardrobeViewModel;
    if (inventario == null || !inventario.invalido) {
      if (inventario != null) {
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

  @override
  Widget build(BuildContext context) {
    const semanticLoading = 'Actualizando tu armario…';

    return Scaffold(
      backgroundColor: StyleMateTheme.complementary,
      body: SafeArea(
        bottom: false,
        child: VolverAlArmarioScope(
          onVolverAlArmario: _irAlArmario,
          child: Stack(
            children: <Widget>[
              IndexedStack(
                index: _index,
                children: <Widget>[
                  widget.wardrobe,
                  widget.maquillaje ??
                      const StyleMateEmptyState(
                        title: 'Maquillaje no disponible',
                        message: 'No hay inventario disponible en esta sesión.',
                      ),
                  widget.outfits ??
                      const StyleMateEmptyState(
                        title: 'Outfits no disponibles',
                        message:
                            'No hay propuestas disponibles en esta sesión.',
                      ),
                  widget.history ??
                      const StyleMateEmptyState(
                        title: 'Historial no disponible',
                        message: 'No hay historial disponible en esta sesión.',
                      ),
                  widget.profile,
                ],
              ),
              if (_recargando)
                Positioned.fill(
                  child: AbsorbPointer(
                    child: ColoredBox(
                      color: StyleMateTheme.complementary.withValues(
                        alpha: 0.92,
                      ),
                      child: const StyleMateLoading(message: semanticLoading),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: StyleMateNavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _onDestinoSeleccionado,
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.checkroom_outlined),
            selectedIcon: Icon(Icons.checkroom),
            label: 'Armario',
            tooltip: 'Armario',
          ),
          NavigationDestination(
            icon: Icon(Icons.palette_outlined),
            selectedIcon: Icon(Icons.palette),
            label: 'Maquillaje',
            tooltip: 'Maquillaje',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome),
            label: 'Outfits',
            tooltip: 'Outfits',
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
