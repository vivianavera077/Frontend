import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/outfit_routes.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/generate_outfit_screen.dart';
import 'package:stylemate/features/session/views/private_shell.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/shared_wardrobe.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';
import '../support/fakes_outfit_engine.dart';

/// TASK-016 (corrección): recorrido completo sin F5. Alta de calzado en P11 →
/// `markInvalido` → vuelta a Outfits con `await reloadIfInvalid` → elegibles
/// frescas en P18 → P19 genera con tacones reales.
const String _uid = 'u-1';

List<Garment> _base() => <Garment>[
  prendaMotor(
    'top',
    categoria: 'blusas-tops',
    clima: 'templado',
    color: 'blanco',
    ocasiones: const <String>['universidad'],
  ),
  prendaMotor(
    'pantalon',
    categoria: 'pantalones',
    clima: 'templado',
    color: 'azul',
    ocasiones: const <String>['universidad'],
  ),
];

Garment _tacones() => prendaMotor(
  'z-tacones',
  categoria: 'calzado',
  subcategoria: 'Tacones',
  clima: 'templado',
  color: 'negro',
  ocasiones: const <String>['universidad'],
);

Garment _tenis() => prendaMotor(
  'z-tenis',
  categoria: 'calzado',
  subcategoria: 'tenis',
  clima: 'templado',
  color: 'gris',
  ocasiones: const <String>['universidad'],
);

Widget _shell({
  required WardrobeViewModel armario,
  required GenerateOutfitScreen outfits,
  required void Function(Object? argumentos) alAbrirP19,
}) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: PrivateShell(
    wardrobe: const Text('armario'),
    outfits: outfits,
    profile: const Text('perfil'),
    wardrobeViewModel: armario,
  ),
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

class _P19Falsa extends StatelessWidget {
  const _P19Falsa();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: Text('P19 abierta')));
}

Future<void> _bombas(WidgetTester tester, [int veces = 8]) async {
  for (var i = 0; i < veces; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Acerca un control al área visible con arrastres acotados. Se evita
/// `ensureVisible`/`scrollUntilVisible`: su animación nunca convergen en este
/// test y dejan el caso colgado.
Future<void> _traerAVista(WidgetTester tester, Finder finder) async {
  final scrollable = find.byType(Scrollable).first;
  for (var intento = 0; intento < 4; intento++) {
    final objetivo = tester.getCenter(finder).dy;
    final centro = tester.getCenter(scrollable).dy;
    if (objetivo >= 100 && objetivo <= 480) {
      return;
    }
    await tester.drag(scrollable, Offset(0, centro - objetivo));
    await _bombas(tester, 3);
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _traerAVista(tester, finder);
  await tester.tap(finder);
  await _bombas(tester);
}

Future<void> _elegir(WidgetTester tester, String id) => _tap(
  tester,
  find.descendant(
    of: find.byKey(ValueKey<String>(id)),
    matching: find.byType(ChoiceChip),
  ),
);

Future<void> _destino(WidgetTester tester, String etiqueta) async {
  // La barra siempre está visible; el `Scrollable` de P18 aún está offstage.
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(etiqueta),
    ),
  );
  await _bombas(tester);
}

void main() {
  testWidgets(
    'alta de tacones se propaga a P19 sin F5 y genera propuestas reales',
    (tester) async {
      final service = FakeOutfitGarmentService(_base());
      final compartido = SharedWardrobe();
      final armario = compartido.forSession(uid: _uid, garmentService: service);
      await armario.load();

      // VM creado ANTES de la mutación, como hace main.dart al construir la
      // ruta: captura una instantánea sin calzado (raíz de la carrera).
      final vm = OutfitGenerationViewModel(uid: _uid, wardrobe: armario);
      expect(vm.prendasElegibles.map((p) => p.id), <String>['top', 'pantalon']);

      Object? argumentos;
      await tester.pumpWidget(
        _shell(
          armario: armario,
          outfits: GenerateOutfitScreen(viewModel: vm),
          alAbrirP19: (value) => argumentos = value,
        ),
      );
      await _bombas(tester);

      // Flujo de mutación real: el alta añade la fila y dispara el mismo
      // `onMutated` (armario.markInvalido) que main.dart inyecta en P14.
      service.rows.add(_tacones());
      final onMutated = armario.markInvalido;
      onMutated();
      expect(armario.invalido, isTrue);

      // Volver a Outfits espera la recarga ANTES de conmutar de pestaña.
      await _destino(tester, 'Outfits');
      expect(service.listCalls, 2);
      expect(armario.invalido, isFalse);
      expect(
        vm.contexto.prendasElegibles.map((p) => p.id),
        contains('z-tacones'),
      );

      // La elección de la usuaria sobrevive a la recarga.
      await _elegir(tester, 'universidad');
      await _elegir(tester, 'templado');
      await _tap(tester, find.widgetWithText(FilledButton, 'Buscar opciones'));
      await _elegir(tester, 'tacones');
      expect(vm.tipoCalzado, 'tacones');

      await _tap(tester, find.widgetWithText(FilledButton, 'Generar outfits'));

      expect(argumentos, isA<OutfitResultadosArgumentos>());
      final args = argumentos as OutfitResultadosArgumentos;
      expect(args.contexto.tipoCalzado, 'tacones');
      expect(args.contexto.ocasion, 'universidad');
      expect(args.contexto.clima, 'templado');
      expect(
        args.contexto.prendasElegibles.map((p) => p.id),
        contains('z-tacones'),
      );

      final resultados = OutfitResultsViewModel(
        contexto: args.contexto,
        wardrobe: armario,
      );
      // `generar()` espera un Duration.zero: en testWidgets hay que bombear
      // mientras se espera para que el temporizador avance.
      final generando = resultados.generar();
      await _bombas(tester);
      await generando;
      expect(resultados.estado, EstadoResultados.listo);
      expect(resultados.propuestas, isNotEmpty);
      expect(
        resultados.propuestas.every(
          (propuesta) => propuesta.roles.values.contains('z-tacones'),
        ),
        isTrue,
      );

      resultados.dispose();
      vm.dispose();
      compartido.dispose();
    },
  );

  test('sin tacones (solo tenis) responde sinCoincidencias; sin calzado, insuficiente', () async {
    final compartido = SharedWardrobe();

    // Hay calzado, pero no del tipo elegido: el motor no sustituye tenis por
    // tacones y lo dice explícitamente.
    final service = FakeOutfitGarmentService(_base()..add(_tenis()));
    final armario = compartido.forSession(uid: _uid, garmentService: service);
    await armario.load();
    final vm = OutfitGenerationViewModel(uid: _uid, wardrobe: armario);
    await vm.sincronizarInventario();
    expect(vm.prendasElegibles.map((p) => p.id), <String>[
      'top',
      'pantalon',
      'z-tenis',
    ]);

    vm
      ..setOcasion('universidad')
      ..setClima('templado')
      ..setTipoCalzado('tacones');

    final resultados = OutfitResultsViewModel(
      contexto: vm.contexto,
      wardrobe: armario,
    );
    await resultados.generar();
    expect(resultados.estado, EstadoResultados.sinCoincidencias);
    expect(resultados.propuestas, isEmpty);
    expect(resultados.mensaje, contains('No encontramos calzado de ese tipo'));

    // Sin ningún calzado, la degradación honesta es «insuficiente».
    final otro = compartido.forSession(
      uid: 'otra',
      garmentService: FakeOutfitGarmentService(_base()),
    );
    await otro.load();
    final vmOtro = OutfitGenerationViewModel(uid: 'otra', wardrobe: otro)
      ..setOcasion('universidad')
      ..setClima('templado')
      ..setTipoCalzado('tacones');
    final sinCalzado = OutfitResultsViewModel(
      contexto: vmOtro.contexto,
      wardrobe: otro,
    );
    await sinCalzado.generar();
    expect(sinCalzado.estado, EstadoResultados.insuficiente);
    expect(sinCalzado.faltantes, contains('calzado'));

    sinCalzado.dispose();
    resultados.dispose();
    vmOtro.dispose();
    vm.dispose();
    compartido.dispose();
  });
}
