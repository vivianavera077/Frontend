import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/assistant/views/assistant_chat_sheet.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/views/history_tab.dart';
import 'package:stylemate/features/session/views/private_shell.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_history_service.dart';

/// Armario sin red para probar la píldora del asistente sin datos reales.
class _ArmarioVacio extends GarmentService {
  @override
  Future<List<Garment>> listMine(String uid) async => const <Garment>[];

  @override
  Future<void> removeStoredPhoto(String path) async {}

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();
}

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
      'Inicio',
      'Armario',
      'Historial',
      'Perfil',
    ]);
    expect(find.text('Estadísticas'), findsNothing);
    expect(find.byKey(const ValueKey('historial-guardados')), findsNothing);

    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('historial-guardados')), findsOneWidget);
    expect(find.byKey(const ValueKey('historial-calendario')), findsOneWidget);
    expect(find.text('Lista'), findsOneWidget);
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
        3,
      );

      await tester.tap(find.text('Historial'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calendario-mes')), findsOneWidget);
    },
  );

  testWidgets('píldora Estilista IA: solo con armario y abre el asistente', (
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

    // Sin WardrobeViewModel no se dibuja un botón muerto.
    expect(find.byKey(const ValueKey('historial-estilista-ia')), findsNothing);

    final armario = WardrobeViewModel(
      garmentService: _ArmarioVacio(),
      uid: 'uid-1',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: HistoryTab(viewModel: historial, wardrobeViewModel: armario),
      ),
    );
    await tester.pumpAndSettle();

    final pildora = find.byKey(const ValueKey('historial-estilista-ia'));
    expect(pildora, findsOneWidget);
    expect(tester.widget<InkWell>(pildora).onTap, isNotNull);

    await tester.tap(pildora);
    await tester.pumpAndSettle();
    expect(find.byType(AssistantChatSheet), findsOneWidget);
  });

  testWidgets('TASK-199: la píldora usa el diseño de Inicio', (tester) async {
    final historial = HistorialViewModel(service: FakeHistoryService());
    final armario = WardrobeViewModel(
      garmentService: _ArmarioVacio(),
      uid: 'uid-1',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: HistoryTab(viewModel: historial, wardrobeViewModel: armario),
      ),
    );
    await tester.pumpAndSettle();

    final pill = find.byKey(const ValueKey('historial-estilista-ia'));
    expect(pill, findsOneWidget);

    final material = tester.widget<Material>(
      find.ancestor(of: pill, matching: find.byType(Material)).first,
    );
    expect(material.color, StyleMateColors.oldMoneyGoldSoft);
    final shape = material.shape! as StadiumBorder;
    expect(
      shape.side.color,
      StyleMateColors.oldMoneyGold.withValues(alpha: 0.7),
    );

    final icono = tester.widget<Icon>(
      find.descendant(of: pill, matching: find.byIcon(Icons.auto_awesome)),
    );
    expect(icono.size, 16);
    expect(icono.color, StyleMateColors.oldMoneyText);

    // Sin emoji y con la tipografía de la app en 12.5/w600.
    expect(find.textContaining('✨'), findsNothing);
    final texto = tester.widget<Text>(
      find.descendant(of: pill, matching: find.text('Estilista IA')),
    );
    expect(texto.style?.fontSize, 12.5);
    expect(texto.style?.fontWeight, FontWeight.w600);
    expect(texto.style?.color, StyleMateColors.oldMoneyText);

    final padding = tester.widget<Padding>(
      find.descendant(of: pill, matching: find.byType(Padding)),
    );
    expect(
      padding.padding,
      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    );
    expect(tester.getSize(pill).height, greaterThanOrEqualTo(44));
  });

  testWidgets('TASK-199: sin desbordes a 320 dp con fuente ampliada', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final historial = HistorialViewModel(service: FakeHistoryService());
    final armario = WardrobeViewModel(
      garmentService: _ArmarioVacio(),
      uid: 'uid-1',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: HistoryTab(viewModel: historial, wardrobeViewModel: armario),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('historial-estilista-ia')),
      findsOneWidget,
    );
  });
}
