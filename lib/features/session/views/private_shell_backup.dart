import 'dart:async' show unawaited;

// TASK-009: `flutter.Icons` evita el glifo incorrecto de `material_ui`.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

/// TASK-023/Fase A: permite a una pestaña (P18) pedir al shell que conmute a
/// «Armario» (índice 0) sin apilar rutas ni reiniciar el `IndexedStack`.
/// Solo existe dentro del shell; fuera de él la pantalla usa `Navigator.pop()`.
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

/// Shell del área privada: mantiene el perfil (M1) y añade la pestaña del
/// armario (M2/TASK-007) sin alterar las pantallas aprobadas de autenticación.
///
/// Cada rama conserva su propio estado con `IndexedStack`; la navegación a
/// cámara/galería se apila encima de este shell y el `AuthGate` la retira al
/// cerrar sesión.
class PrivateShell extends StatefulWidget {
  const PrivateShell({
    super.key,
    required this.profile,
    required this.wardrobe,
    this.outfits,
    this.history,
    this.wardrobeViewModel,
  });

  final Widget profile;
  final Widget wardrobe;

  /// P18 (TASK-014). Es opcional para no alterar las pantallas aprobadas de
  /// M1/M2 ni las pruebas existentes del shell cuando aún no se entrega.
  final Widget? outfits;

  /// TASK-057 (M6): única pestaña «Historial» con Guardados y Calendario.
  /// Opcional para conservar las pantallas aprobadas de M1–M5 sin este módulo.
  /// Siempre se coloca inmediatamente antes de Perfil, que cierra la barra.
  final Widget? history;

  /// TASK-016 (corrección): inventario compartido por P11 y P18. Se pasa al
  /// shell para recargarlo solo al volver a una pestaña si hubo mutación real.
  final WardrobeViewModel? wardrobeViewModel;

  @override
  State<PrivateShell> createState() => _PrivateShellState();
}

class _PrivateShellState extends State<PrivateShell> {
  int _index = 0;

  /// TASK-016 (corrección): bloquea un segundo tap y muestra un velo mínimo
  /// mientras `reloadIfInvalid` consulta el inventario. Así la pestaña destino
  /// nunca se construye con la instantánea anterior al alta de una prenda.
  bool _recargando = false;

  /// TASK-023/Fase A: la pestaña P18 pide volver al índice 0 sin apilar rutas.
  void _irAlArmario() => _onDestinoSeleccionado(0);

  /// TASK-016 (corrección): la recarga va ANTES del cambio de pestaña. El VM
  /// compartido notifica al terminar `load()`, de modo que el
  /// `OutfitGenerationViewModel` ya escucha y recoge las elegibles frescas
  /// cuando P18 se hace visible.
  Future<void> _onDestinoSeleccionado(int index) async {
    if (_recargando) {
      return;
    }
    final inventario = widget.wardrobeViewModel;
    if (inventario == null || !inventario.invalido) {
      // TASK-085: volver a una pestaña renueva las URLs firmadas sin consultar
      // `garments` ni perder los filtros del armario.
      if (inventario != null) {
        unawaited(inventario.refrescarFotos());
      }
      if (mounted) {
        setState(() => _index = index);
      }
      return;
    }

    _recargando = true;
    if (mounted) {
      setState(() {});
    }
    try {
      await inventario.reloadIfInvalid();
    } finally {
      _recargando = false;
    }
    if (!mounted) {
      return;
    }
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: VolverAlArmarioScope(
        onVolverAlArmario: _irAlArmario,
        child: Stack(
          children: [
            IndexedStack(
              index: _index,
              // Regla (revisión Web de Viviana): Perfil siempre al final para
              // futuros módulos. Orden: 0 = Armario, 1 = Outfits (si se entrega),
              // 2 = Historial (M6, si se entrega), último = Perfil.
              // `destinations` sigue exactamente este mismo orden.
              children: [
                widget.wardrobe,
                if (widget.outfits != null) widget.outfits!,
                if (widget.history != null) widget.history!,
                widget.profile,
              ],
            ),
            if (_recargando)
              Positioned.fill(
                child: AbsorbPointer(
                  child: ColoredBox(
                    color: const Color(0x99FFFFFF),
                    child: Center(
                      child: Semantics(
                        liveRegion: true,
                        child: const Text(
                          'Actualizando tu armario…',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: StyleMateTheme.contrast,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        // TASK-016 (corrección): ya no es fire-and-forget. Ver
        // `_onDestinoSeleccionado`: await de la recarga antes de conmutar.
        onDestinationSelected: _onDestinoSeleccionado,
        backgroundColor: StyleMateTheme.complementary,
        // La píldora del indicador se dibuja en la misma pila que el icono. Si
        // el color es opaco y del mismo tono que el icono activo, el icono
        // queda invisible (violeta sobre violeta) en Web/Material. Un halo
        // semitransparente deja ver el icono primary encima y conserva Armario
        // a la izquierda y Perfil a la derecha.
        indicatorColor: StyleMateTheme.primary.withValues(alpha: 0.16),
        destinations: <NavigationDestination>[
          const NavigationDestination(
            icon: Icon(Icons.checkroom),
            selectedIcon: Icon(Icons.checkroom, color: StyleMateTheme.primary),
            label: 'Armario',
          ),
          if (widget.outfits != null)
            const NavigationDestination(
              icon: Icon(Icons.auto_awesome_outlined),
              selectedIcon: Icon(
                Icons.auto_awesome,
                color: StyleMateTheme.primary,
              ),
              label: 'Outfits',
            ),
          // TASK-057: un solo destino nuevo, justo antes de Perfil. No se
          // apila ruta ni se crea un quinto destino para Estadísticas (TASK-061).
          if (widget.history != null)
            const NavigationDestination(
              icon: Icon(flutter.Icons.history),
              selectedIcon: Icon(
                flutter.Icons.history,
                color: StyleMateTheme.primary,
              ),
              label: 'Historial',
            ),
          // Perfil cierra la barra: no se añaden módulos después de él.
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: StyleMateTheme.primary),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}
