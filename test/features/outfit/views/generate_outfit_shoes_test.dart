import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/outfit_routes.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/models/tipo_calzado.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/outfit/views/generate_outfit_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';

Future<OutfitGenerationViewModel> _vm() async {
  final armario = WardrobeViewModel(
    garmentService: FakeOutfitGarmentService(<Garment>[prendaDePrueba('top')]),
    uid: 'u-1',
  );
  await armario.load();
  return OutfitGenerationViewModel(uid: 'u-1', wardrobe: armario);
}

Widget _app(
  OutfitGenerationViewModel vm, {
  required void Function(Object? argumentos) alAbrirP19,
}) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: GenerateOutfitScreen(viewModel: vm),
  onGenerateRoute: (settings) {
    if (settings.name != OutfitRoutes.resultados) {
      return null;
    }
    alAbrirP19(settings.arguments);
    return MaterialPageRoute<String>(
      settings: settings,
      builder: (_) => const _P19Falsa(),
    );
  },
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _elegir(WidgetTester tester, String id) async {
  await _tap(
    tester,
    find.descendant(
      of: find.byKey(ValueKey<String>(id)),
      matching: find.byType(ChoiceChip),
    ),
  );
}

class _P19Falsa extends StatelessWidget {
  const _P19Falsa();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: FilledButton(
        key: const ValueKey('p19-cambiar'),
        onPressed: () => Navigator.of(context).pop('cambiarPreferencia'),
        child: const Text('P19 abierta'),
      ),
    ),
  );
}

void main() {
  testWidgets('P18B ofrece los seis tipos estables más Cualquiera', (
    tester,
  ) async {
    final vm = await _vm();
    await tester.pumpWidget(_app(vm, alAbrirP19: (_) {}));
    await _elegir(tester, 'cita');
    await _elegir(tester, 'templado');
    await _tap(tester, find.widgetWithText(FilledButton, 'Buscar opciones'));

    for (final opcion in TipoCalzadoOptions.opciones) {
      expect(
        find.bySemanticsLabel('Calzado: ${opcion.etiqueta}'),
        findsOneWidget,
      );
    }
    expect(find.textContaining('id:'), findsNothing);
    expect(
      find.bySemanticsLabel(
        'Calzado: ${TipoCalzadoOptions.cualquiera.etiqueta}',
      ),
      findsOneWidget,
    );

    await _tap(tester, find.byKey(const ValueKey('botas')));
    expect(vm.tipoCalzado, 'botas');
    expect(vm.contexto.tipoCalzado, 'botas');
  });

  testWidgets('Generar abre P19 con la preferencia exacta en el contexto', (
    tester,
  ) async {
    final vm = await _vm();
    Object? argumentos;
    await tester.pumpWidget(
      _app(vm, alAbrirP19: (value) => argumentos = value),
    );
    await _elegir(tester, 'trabajo');
    await _elegir(tester, 'frio');
    await _tap(tester, find.widgetWithText(FilledButton, 'Buscar opciones'));
    await _tap(tester, find.byKey(const ValueKey('tacones')));

    await _tap(tester, find.widgetWithText(FilledButton, 'Generar outfits'));

    expect(find.text('P19 abierta'), findsOneWidget);
    expect(argumentos, isA<OutfitResultadosArgumentos>());
    final args = argumentos as OutfitResultadosArgumentos;
    expect(args.contexto.tipoCalzado, 'tacones');
    expect(args.contexto.ocasion, 'trabajo');
    expect(args.contexto.clima, 'frio');
    expect(
      args.contexto.elegibilidad.values
          .map((elegibilidad) => elegibilidad.ocasion)
          .toList(),
      isNotEmpty,
    );
  });

  testWidgets('Cambiar preferencia vuelve a Cualquiera y no sustituye', (
    tester,
  ) async {
    final vm = await _vm();
    await tester.pumpWidget(_app(vm, alAbrirP19: (_) {}));
    await _elegir(tester, 'cita');
    await _elegir(tester, 'templado');
    await _tap(tester, find.widgetWithText(FilledButton, 'Buscar opciones'));
    await _tap(tester, find.byKey(const ValueKey('botas')));
    await _tap(tester, find.widgetWithText(FilledButton, 'Generar outfits'));

    await _tap(tester, find.byKey(const ValueKey('p19-cambiar')));

    expect(find.text('P19 abierta'), findsNothing);
    expect(vm.tipoCalzado, isNull);
    expect(vm.contexto.tipoCalzado, isNull);
    expect(find.bySemanticsLabel('Calzado: Cualquiera'), findsOneWidget);
  });
}
