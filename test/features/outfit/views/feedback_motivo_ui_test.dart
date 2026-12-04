import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

/// TASK-021: captura el contexto enviado y construye una sugerencia distinta
/// de la local para que se pinte la tarjeta del asistente.
class _Puerto implements AgentRecommendationPort {
  _Puerto(this.razones);

  @override
  Future<bool> undoFeedback() async => false;

  final List<String> razones;
  bool feedbackOk = true;

  List<String> locales = const <String>[];
  int feedback = 0;
  Map<String, dynamic>? ultimoContexto;
  Completer<bool>? compuerta;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    locales =
        (contexto['prendasActuales'] as List?)
            ?.map((id) => id.toString())
            .toList() ??
        const <String>[];
    return AgentRecommendation(
      propuestas: <AgentProposal>[
        AgentProposal(
          propuestaIds: <String>[...locales, 'extra'],
          razones: razones,
          explicacion: 'Conjunto formado por tus prendas.',
        ),
      ],
      explicacion: 'Sugerencias calculadas con tus prendas y tus valoraciones.',
    );
  }

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async {
    feedback++;
    ultimoContexto = Map<String, dynamic>.from(contexto);
    final espera = compuerta;
    if (espera != null) {
      return espera.future;
    }
    return feedbackOk;
  }

  @override
  Future<bool> resetPreferences() async => true;
}

Garment _conNombre(String id, String categoria, String etiqueta) => Garment(
  id: id,
  photoPath: 'u-1/$id.jpg',
  categoria: categoria,
  nombreEtiqueta: etiqueta,
  photoUrl: 'https://fotos.stylemate.test/$id.jpg',
  createdAt: DateTime(2026),
);

Future<OutfitResultsViewModel> _abrir(
  WidgetTester tester,
  _Puerto puerto,
) async {
  final vm = OutfitResultsViewModel(
    contexto: OutfitContext(
      uid: 'u-1',
      fecha: DateTime(2026, 11, 22),
      ocasion: 'universidad',
      clima: 'templado',
      prendasElegibles: <Garment>[
        _conNombre('top', 'blusas-tops', 'Blusa de lino'),
        _conNombre('pantalon', 'pantalones', 'Pantalón beige'),
        prendaMotor('z-tenis', categoria: 'calzado', subcategoria: 'tenis'),
        prendaMotor('z-tacones', categoria: 'calzado', subcategoria: 'tacones'),
        _conNombre('extra', 'vestidos', 'Vestido midi floral'),
      ],
    ),
    agentService: puerto,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: OutfitResultsScreen(
        argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
        viewModel: vm,
      ),
    ),
  );
  await tester.pumpAndSettle();
  final boton = find.byKey(const ValueKey('toggle-por-que'));
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
  expect(
    find.byKey(const ValueKey('explicacion-asistente-ia')),
    findsOneWidget,
  );
  return vm;
}

Future<void> _tapon(WidgetTester tester, String clave) async {
  final finder = find.byKey(ValueKey(clave));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('TASK-021 — selector de motivo y razones en la tarjeta', () {
    testWidgets('sin valorar no hay motivos ni comentario; gusta sin motivo', (
      tester,
    ) async {
      final puerto = _Puerto(const <String>[]);
      final vm = await _abrir(tester, puerto);

      expect(
        find.byKey(const ValueKey('valoracion-sin-valorar')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('motivo-color')), findsNothing);
      expect(
        find.byKey(const ValueKey('campo-comentario-valoracion')),
        findsNothing,
      );

      await _tapon(tester, 'valorar-asistente-positivo');
      expect(
        find.byKey(const ValueKey('valoracion-preparando')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('campo-comentario-valoracion')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('motivo-color')), findsNothing);
      expect(puerto.feedback, 0);

      await _tapon(tester, 'confirmar-valoracion');
      expect(puerto.feedback, 1);
      expect(puerto.ultimoContexto!.containsKey('motivo'), isFalse);
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
      expect(vm.recomendacionIA, isNotNull);
    });

    testWidgets('motivo seleccionado viaja en contexto y se limpia al éxito', (
      tester,
    ) async {
      final puerto = _Puerto(const <String>[]);
      final vm = await _abrir(tester, puerto);

      await _tapon(tester, 'valorar-asistente-negativo');
      for (final id in <String>['color', 'estilo', 'prenda', 'repeticion']) {
        expect(find.byKey(ValueKey('motivo-$id')), findsOneWidget, reason: id);
      }
      expect(find.text('¿Por qué? (opcional)'), findsOneWidget);
      expect(find.text('Repetición'), findsOneWidget);

      await _tapon(tester, 'motivo-repeticion');
      await _tapon(tester, 'confirmar-valoracion');

      expect(puerto.ultimoContexto!['motivo'], 'repeticion');
      expect(puerto.ultimoContexto!['ocasion'], 'universidad');
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
      expect(vm.motivoPreparado, isNull);
      expect(vm.recomendacionIA, isNotNull);
      expect(vm.propuestaActual, isNotNull);
    });

    testWidgets('tocar el chip activo quita el motivo antes de valorar', (
      tester,
    ) async {
      final puerto = _Puerto(const <String>[]);
      await _abrir(tester, puerto);

      await _tapon(tester, 'valorar-asistente-negativo');
      await _tapon(tester, 'motivo-color');
      await _tapon(tester, 'motivo-color');
      await _tapon(tester, 'confirmar-valoracion');

      expect(puerto.feedback, 1);
      expect(puerto.ultimoContexto!.containsKey('motivo'), isFalse);
    });

    testWidgets('máximo tres razones, sin duplicar ni repetir nombres', (
      tester,
    ) async {
      final puerto = _Puerto(<String>[
        'Coincide con Blusa de lino',
        'Coincide con tu estilo',
        'Cumple el clima templado',
        'Buena combinación de colores',
        'Coincide con tu estilo',
        'Suma una pieza que ya tienes',
      ]);
      await _abrir(tester, puerto);

      final tarjeta = find.byKey(const ValueKey('sugerencia-asistente-0'));
      expect(
        find.descendant(of: tarjeta, matching: find.text('Blusa de lino')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('razones-asistente-0')), findsOneWidget);

      final finder = find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            widget.key is ValueKey<String> &&
            (widget.key as ValueKey<String>).value.startsWith(
              'razon-asistente-0-',
            ),
      );
      expect(finder, findsNWidgets(3));
      final textos = tester
          .widgetList<Text>(finder)
          .map((texto) => texto.data!.replaceFirst('• ', ''))
          .toList();
      expect(textos, <String>[
        'Coincide con tu estilo',
        'Cumple el clima templado',
        'Buena combinación de colores',
      ]);
      expect(textos.toSet().length, 3);
      expect(
        textos.any((texto) => texto.toLowerCase().contains('blusa de lino')),
        isFalse,
      );
    });

    testWidgets('razones sin duplicado semántico ni caja interior', (
      tester,
    ) async {
      final puerto = _Puerto(<String>[
        'Para clima cálido',
        'Te va bien el clima cálido',
        'Coincide con tu estilo',
      ]);
      await _abrir(tester, puerto);

      final finder = find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            widget.key is ValueKey<String> &&
            (widget.key as ValueKey<String>).value.startsWith(
              'razon-asistente-0-',
            ),
      );
      final textos = tester
          .widgetList<Text>(finder)
          .map((texto) => texto.data!.replaceFirst('• ', ''))
          .toList();
      expect(textos, <String>['Para clima cálido', 'Coincide con tu estilo']);
      expect(find.textContaining('Por qué esta combinación'), findsNothing);
    });

    testWidgets('anti-duplicado: no hay botones de valoración mientras envía', (
      tester,
    ) async {
      final puerto = _Puerto(const <String>[]);
      puerto.compuerta = Completer<bool>();
      await _abrir(tester, puerto);

      await _tapon(tester, 'valorar-asistente-positivo');
      await _tapon(tester, 'confirmar-valoracion');
      expect(puerto.feedback, 1);
      expect(find.byKey(const ValueKey('valoracion-enviando')), findsOneWidget);
      expect(find.byKey(const ValueKey('confirmar-valoracion')), findsNothing);
      expect(
        find.byKey(const ValueKey('valorar-asistente-positivo')),
        findsNothing,
      );

      puerto.compuerta!.complete(true);
      await tester.pumpAndSettle();
      expect(puerto.feedback, 1);
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
    });
  });
}
