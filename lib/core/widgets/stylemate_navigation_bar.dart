import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';

/// Navegación inferior responsive: cinco destinos, icono + etiqueta + semántica.
class StyleMateNavigationBar extends StatelessWidget {
  const StyleMateNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  }) : assert(destinations.length == 5, 'StyleMate conserva cinco secciones');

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
            // TASK-176: crema Old Money; estructura y destinos intactos.
            color: StyleMateColors.oldMoneyCream,
            border: Border(
              top: BorderSide(color: StyleMateColors.oldMoneyLine),
            ),
          ),
          child: NavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: onDestinationSelected,
            backgroundColor: StyleMateColors.oldMoneyCream,
            surfaceTintColor: StyleMateColors.oldMoneyCream,
            elevation: 0,
            height: height,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            indicatorColor: StyleMateColors.oldMoneyGold.withValues(alpha: 0.3),
            destinations: destinations,
          ),
        ),
      ),
    );
  }
}
