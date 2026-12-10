import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/views/history_tab.dart';
import 'package:stylemate/features/session/views/private_shell.dart';
import 'package:stylemate/features/stats/view_models/estadisticas_view_model.dart';
import 'package:stylemate/features/stats/views/estadisticas_tab.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../../history/support/fake_history_service.dart';
import '../support/fake_stats_service.dart';

void main() {
  testWidgets(
    'P23 es el tercer segmento de Historial, sin quinto destino ni ruta',
    (tester) async {
      final historial = HistorialViewModel(
        service: FakeHistoryService()
          ..outfits = <ResumenOutfitHistorial>[resumenDePrueba()],
      );
      final stats = EstadisticasViewModel(
        service: FakeStatsService(snapshot: snapshotDePrueba()),
        hoy: '2026-11-28',
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: PrivateShell(
            wardrobe: const Text('armario'),
            history: HistoryTab(
              viewModel: historial,
              estadisticasViewModel: stats,
            ),
            profile: const Text('perfil'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final destinos = tester.widgetList<NavigationDestination>(
        find.byType(NavigationDestination),
      );
      expect(destinos.map((destino) => destino.label).toList(), <String>[
        'Inicio',
        'Armario',
        'Historial',
        'Perfil',
      ]);

      await tester.tap(find.text('Historial'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('historial-guardados')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('historial-calendario')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('historial-estadisticas')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('historial-estadisticas')));
      await tester.pumpAndSettle();
      expect(find.byType(EstadisticasTab), findsOneWidget);
      expect(find.text('Tu armario actual'), findsOneWidget);
      expect(find.text('12'), findsWidgets);

      // El estado de cada segmento se conserva al salir y volver, sin rutas nuevas.
      await tester.tap(find.text('Perfil'));
      await tester.pumpAndSettle();
      expect(find.text('perfil'), findsOneWidget);
      await tester.tap(find.text('Historial'));
      await tester.pumpAndSettle();
      expect(find.byType(EstadisticasTab), findsOneWidget);
      expect(find.text('Tu armario actual'), findsOneWidget);
      expect(tester.takeException(), isNull);
      historial.dispose();
      stats.dispose();
    },
  );

  testWidgets(
    'las miniaturas de P23 salen del inventario propio con foto real',
    (tester) async {
      final historial = HistorialViewModel(
        service: FakeHistoryService(),
        inventario: <String, Garment>{
          'g-1': Garment(
            id: 'g-1',
            photoPath: 'fotos/g-1.jpg',
            categoria: 'blusas-tops',
            createdAt: DateTime(2026),
            photoUrl: 'https://ejemplo.invalid/g-1.jpg',
            nombreEtiqueta: 'Blusa azul',
          ),
        },
      );
      final stats = EstadisticasViewModel(
        service: FakeStatsService(snapshot: snapshotDePrueba()),
        hoy: '2026-11-28',
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: HistoryTab(viewModel: historial, estadisticasViewModel: stats),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('historial-estadisticas')));
      await tester.pumpAndSettle();
      // TASK-185: el detalle por prenda vive en el segmento «Uso».
      await tester.tap(find.byKey(const ValueKey('stats-subtab-uso')));
      await tester.pumpAndSettle();

      expect(find.text('Blusa azul'), findsWidgets);
      expect(find.text('Vestido verde'), findsOneWidget);
      expect(tester.takeException(), isNull);
      historial.dispose();
      stats.dispose();
    },
  );

  testWidgets('sin ViewModel de M7 la pestaña M6 queda intacta', (
    tester,
  ) async {
    final historial = HistorialViewModel(service: FakeHistoryService());
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: HistoryTab(viewModel: historial),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('historial-guardados')), findsOneWidget);
    expect(find.byKey(const ValueKey('historial-calendario')), findsOneWidget);
    expect(find.byKey(const ValueKey('historial-estadisticas')), findsNothing);
    expect(find.text('Estadísticas'), findsNothing);
    historial.dispose();
  });
}
