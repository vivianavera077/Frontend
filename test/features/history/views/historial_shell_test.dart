import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/views/history_tab.dart';
import 'package:stylemate/features/session/views/private_shell.dart';

import '../support/fake_history_service.dart';

void main() {
  testWidgets('una sola pestaña Historial antes de Perfil; sin M7 ficticio', (
    tester,
  ) async {
    final vm = HistorialViewModel(service: FakeHistoryService());
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: PrivateShell(
          wardrobe: const Text('armario'),
          outfits: const Text('outfits'),
          history: HistoryTab(viewModel: vm),
          profile: const Text('perfil'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final destinos = tester.widgetList<NavigationDestination>(
      find.byType(NavigationDestination),
    );
    expect(destinos.map((destino) => destino.label).toList(), <String>[
      'Armario',
      'Outfits',
      'Historial',
      'Perfil',
    ]);
    expect(find.text('Estadísticas'), findsNothing);
    expect(find.byKey(const ValueKey('historial-guardados')), findsNothing);

    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('historial-guardados')), findsOneWidget);
    expect(find.byKey(const ValueKey('historial-calendario')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Perfil cierra la barra y el estado de cada pestaña se conserva',
    (tester) async {
      final vm = HistorialViewModel(service: FakeHistoryService());
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: PrivateShell(
            wardrobe: const Text('armario'),
            history: HistoryTab(viewModel: vm),
            profile: const Text('perfil'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final destinos = tester.widgetList<NavigationDestination>(
        find.byType(NavigationDestination),
      );
      expect(destinos.last.label, 'Perfil');

      await tester.tap(find.text('Historial'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('historial-calendario')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calendario-mes')), findsOneWidget);

      await tester.tap(find.text('Perfil'));
      await tester.pumpAndSettle();
      expect(find.text('perfil'), findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        2,
      );

      await tester.tap(find.text('Historial'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calendario-mes')), findsOneWidget);
    },
  );
}
