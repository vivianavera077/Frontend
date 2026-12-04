import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/models/cero_resultado.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fake_saved_outfit_service.dart';
import '../support/fakes_outfit_engine.dart';

class _EngineCero extends OutfitEngine {
  _EngineCero(this.estado, {this.faltantes = const <String>[]});

  final EstadoGeneracion estado;
  final List<String> faltantes;
  int llamadas = 0;

  @override
  GenerationResult generate(OutfitContext contexto, {int semilla = 1}) {
    llamadas++;
    return GenerationResult(
      outfits: const [],
      estado: estado,
      faltantes: faltantes,
      explicacion: 'Sin resultados',
    );
  }
}

List<Garment> _base() => <Garment>[
  prendaMotor('top', categoria: 'blusas-tops', clima: 'templado'),
  prendaMotor('pantalon', categoria: 'pantalones', clima: 'templado'),
  prendaMotor(
    'z-tenis',
    categoria: 'calzado',
    subcategoria: 'tenis',
    clima: 'templado',
  ),
];

OutfitContext _contexto({
  bool sinCalzado = false,
  String? tipoCalzado,
  String clima = 'templado',
}) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  ocasion: 'universidad',
  clima: clima,
  tipoCalzado: tipoCalzado,
  prendasElegibles: sinCalzado
      ? _base().where((p) => p.categoria != 'calzado').toList()
      : _base(),
);

Widget _app(
  OutfitResultsViewModel vm, {
  VoidCallback? onVolverAlArmario,
  VoidCallback? onCambiarPreferencia,
}) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: OutfitResultsScreen(
    argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
    viewModel: vm,
    saveController: OutfitSaveController(
      service: FakeSavedOutfitService(),
      uid: 'u-1',
    ),
    onVolverAlArmario: onVolverAlArmario,
    onCambiarPreferencia: onCambiarPreferencia,
  ),
);

void main() {
  group('RF-315: tres motivos diferenciados (lógica pura)', () {
    test('esenciales faltantes reutiliza calcularEsencialesFaltantes', () {
      final cero = clasificarCeroResultado(
        _contexto(sinCalzado: true),
        EstadoGeneracion.insuficiente,
      );
      expect(cero.motivo, MotivoCeroResultado.esenciales);
      expect(cero.faltantes, contains('calzado'));
      expect(cero.titulo, contains('Te faltan prendas esenciales'));
      expect(cero.explicacion, contains('Faltan en tu armario'));
    });

    test('ausencia del tipo de calzado es distinta de esenciales', () {
      final cero = clasificarCeroResultado(
        _contexto(tipoCalzado: 'botas'),
        EstadoGeneracion.sinCoincidencias,
      );
      expect(cero.motivo, MotivoCeroResultado.calzado);
      expect(cero.titulo, 'No encontramos calzado de ese tipo');
      expect(cero.faltantes, isEmpty);
      expect(cero.explicacion, contains('No hay calzado de Botas'));
    });

    test('incompatibilidad climática es el tercer motivo', () {
      final cero = clasificarCeroResultado(
        _contexto(clima: 'lluvioso'),
        EstadoGeneracion.sinCoincidencias,
      );
      expect(cero.motivo, MotivoCeroResultado.clima);
      expect(cero.titulo, 'Ninguna prenda es compatible con el clima elegido');
      expect(cero.explicacion, contains('Con Lluvioso'));
      expect(
        cero.contextoVisible,
        contains('clima Lluvioso · ocasión Universidad · calzado Cualquiera'),
      );
    });

    test('relajar opcionales no altera el contexto visible', () {
      final cero = clasificarCeroResultado(
        _contexto(tipoCalzado: 'botas'),
        EstadoGeneracion.sinCoincidencias,
      );
      final antes = cero.contextoVisible;
      // Las preferencias opcionales no entran en la firma del contexto.
      final otro = clasificarCeroResultado(
        _contexto(tipoCalzado: 'botas'),
        EstadoGeneracion.sinCoincidencias,
      );
      expect(otro.contextoVisible, antes);
      expect(otro.motivo, MotivoCeroResultado.calzado);
    });
  });

  group('RF-315: P19 sin resultados', () {
    testWidgets('muestra los tres bloques con accesos y preferencias', (
      tester,
    ) async {
      final casos = <MapEntry<String, OutfitResultsViewModel>>[
        MapEntry(
          'esenciales',
          OutfitResultsViewModel(
            contexto: _contexto(sinCalzado: true),
            engine: _EngineCero(
              EstadoGeneracion.insuficiente,
              faltantes: const <String>['calzado'],
            ),
          ),
        ),
        MapEntry(
          'calzado',
          OutfitResultsViewModel(
            contexto: _contexto(tipoCalzado: 'botas'),
            engine: _EngineCero(EstadoGeneracion.sinCoincidencias),
          ),
        ),
        MapEntry(
          'clima',
          OutfitResultsViewModel(
            contexto: _contexto(clima: 'lluvioso'),
            engine: _EngineCero(EstadoGeneracion.sinCoincidencias),
          ),
        ),
      ];
      for (final caso in casos) {
        // Root distinto entre casos: si no, Flutter reutiliza el State de P19
        // y no vuelve a llamar a `generar()` para el siguiente ViewModel.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(_app(caso.value));
        await tester.pumpAndSettle();

        expect(
          find.byKey(ValueKey<String>('cero-${caso.key}')),
          findsOneWidget,
        );
        expect(find.text('Ir a Mi armario'), findsOneWidget);
        expect(find.text('Editar selección'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('preferencias-opcionales')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('pref-estilo')), findsOneWidget);
        expect(find.byKey(const ValueKey('pref-color')), findsOneWidget);
        expect(find.byKey(const ValueKey('pref-complementos')), findsOneWidget);
        expect(caso.value.propuestas, isEmpty);
      }
    });

    testWidgets(
      'relajar preferencias no cambia clima/ocasión/calzado ni inventa resultados',
      (tester) async {
        var volvioArmario = false;
        var cambioPreferencia = false;
        final engine = _EngineCero(EstadoGeneracion.sinCoincidencias);
        final vm = OutfitResultsViewModel(
          contexto: _contexto(clima: 'lluvioso'),
          engine: engine,
        );
        await tester.pumpWidget(
          _app(
            vm,
            onVolverAlArmario: () => volvioArmario = true,
            onCambiarPreferencia: () => cambioPreferencia = true,
          ),
        );
        await tester.pumpAndSettle();

        final contextoAntes = find.textContaining('Tu selección sigue siendo:');
        expect(contextoAntes, findsOneWidget);
        final textoAntes = tester.widget<Text>(contextoAntes).data;

        final interruptor = find.byKey(const ValueKey('pref-estilo'));
        await tester.ensureVisible(interruptor);
        await tester.pumpAndSettle();
        await tester.tap(interruptor);
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(interruptor).value, isTrue);

        final buscar = find.byKey(const ValueKey('buscar-opcionales'));
        await tester.ensureVisible(buscar);
        await tester.pumpAndSettle();
        await tester.tap(buscar);
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('nota-opcionales')), findsOneWidget);
        expect(vm.propuestas, isEmpty);
        expect(vm.estado, EstadoResultados.sinCoincidencias);
        expect(engine.llamadas, 1);
        expect(tester.widget<Text>(contextoAntes).data, textoAntes);
        expect(
          find.textContaining('No mostramos conjuntos de relleno'),
          findsOneWidget,
        );

        final armario = find.byKey(const ValueKey('ir-mi-armario'));
        await tester.ensureVisible(armario);
        await tester.pumpAndSettle();
        await tester.tap(armario);
        await tester.pumpAndSettle();
        expect(volvioArmario, isTrue);
        expect(cambioPreferencia, isFalse);
      },
    );
  });
}
