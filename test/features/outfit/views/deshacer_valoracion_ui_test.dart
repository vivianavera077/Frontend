import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// TASK-022/RF-326: comprueba la confirmación, el resultado y que ni deshacer
/// ni reset alteran la tarjeta congelada ni el motor local.
class _Puerto implements AgentRecommendationPort {
  _Puerto({this.undoOk = true});

  bool undoOk;
  Completer<bool>? compuerta;

  int undo = 0;
  int resets = 0;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async => AgentRecommendation(
    propuestas: <AgentProposal>[
      AgentProposal(
        propuestaIds: const <String>['top', 'pantalon', 'extra'],
        razones: const <String>['Combina con tu estilo.'],
        explicacion: 'Conjunto formado por tus prendas.',
      ),
    ],
    explicacion: 'Sugerencias calculadas con tus prendas y tus valoraciones.',
  );

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async => true;

  @override
  Future<bool> resetPreferences() async {
    resets++;
    return true;
  }

  @override
  Future<bool> undoFeedback() async {
    undo++;
    final espera = compuerta;
    if (espera != null) {
      return espera.future;
    }
    return undoOk;
  }
}

Garment _prenda(String id, String categoria) => Garment(
  id: id,
  photoPath: 'u-1/$id.jpg',
  categoria: categoria,
  nombreEtiqueta: id,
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
        _prenda('top', 'blusas-tops'),
        _prenda('pantalon', 'pantalones'),
        _prenda('extra', 'vestidos'),
        _prenda('z-tenis', 'calzado'),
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
  await _tapon(tester, 'toggle-por-que');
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

List<String> _fotosDeTarjeta(WidgetTester tester) => tester
    .widgetList<CachedNetworkImage>(
      find.descendant(
        of: find.byKey(const ValueKey('explicacion-asistente-ia')),
        matching: find.byType(CachedNetworkImage),
      ),
    )
    .map((widget) => widget.imageUrl)
    .toList();

void main() {
  group('TASK-022/RF-326 — P19: deshacer y reset con confirmación', () {
    testWidgets(
      'cancelar no deshace; confirmar deshace y conserva la tarjeta',
      (tester) async {
        final puerto = _Puerto();
        final vm = await _abrir(tester, puerto);
        // TASK-023/Fase A: texto visible «Deshacer»; la descripción completa
        // permanece en Semantics y en el tooltip.
        expect(find.text('Deshacer'), findsOneWidget);
        expect(find.text('Deshacer última valoración'), findsNothing);
        expect(
          find.bySemanticsLabel('Deshacer última valoración'),
          findsWidgets,
        );
        final fotos = _fotosDeTarjeta(tester);

        await _tapon(tester, 'deshacer-ultima-valoracion');
        expect(
          find.byKey(const ValueKey('confirmar-deshacer-dialog')),
          findsOneWidget,
        );
        final contenido = tester
            .widget<Text>(
              find.byKey(const ValueKey('confirmar-deshacer-contenido')),
            )
            .data!;
        expect(contenido, contains('No se borra tu historial'));
        expect(contenido, isNot(contains('503')));

        await _tapon(tester, 'confirmar-deshacer-cancel');
        expect(puerto.undo, 0);
        expect(
          find.byKey(const ValueKey('estado-undo-asistente')),
          findsNothing,
        );

        await _tapon(tester, 'deshacer-ultima-valoracion');
        await _tapon(tester, 'confirmar-deshacer-confirm');

        expect(puerto.undo, 1);
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('estado-undo-asistente')))
              .data,
          'Última valoración deshecha',
        );
        expect(
          find.byKey(const ValueKey('explicacion-asistente-ia')),
          findsOneWidget,
        );
        expect(_fotosDeTarjeta(tester), fotos);
        expect(vm.instantaneaIA, isNotNull);
        expect(vm.propuestaActual, isNotNull);
        expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
      },
    );

    testWidgets('error de deshacer: aviso comprensible y tarjeta intacta', (
      tester,
    ) async {
      final puerto = _Puerto(undoOk: false);
      await _abrir(tester, puerto);
      final fotos = _fotosDeTarjeta(tester);

      await _tapon(tester, 'deshacer-ultima-valoracion');
      await _tapon(tester, 'confirmar-deshacer-confirm');

      final mensaje = tester
          .widget<Text>(find.byKey(const ValueKey('estado-undo-asistente')))
          .data!;
      expect(mensaje, contains('No pudimos'));
      for (final token in <String>['503', '401', 'token', 'JWT', 'Exception']) {
        expect(mensaje.toLowerCase(), isNot(contains(token.toLowerCase())));
      }
      expect(_fotosDeTarjeta(tester), fotos);
    });

    testWidgets('anti-doble envío: el botón se deshabilita mientras deshace', (
      tester,
    ) async {
      final puerto = _Puerto();
      await _abrir(tester, puerto);
      puerto.compuerta = Completer<bool>();

      await _tapon(tester, 'deshacer-ultima-valoracion');
      await _tapon(tester, 'confirmar-deshacer-confirm');
      expect(puerto.undo, 1);
      final boton = find.byKey(const ValueKey('deshacer-ultima-valoracion'));
      expect(tester.widget<TextButton>(boton).onPressed, isNull);

      puerto.compuerta!.complete(true);
      await tester.pumpAndSettle();
      expect(puerto.undo, 1);
      expect(tester.widget<TextButton>(boton).onPressed, isNotNull);
    });

    testWidgets('reset: confirmación, cancelación y éxito sin borrar datos', (
      tester,
    ) async {
      final puerto = _Puerto();
      final vm = await _abrir(tester, puerto);
      final fotos = _fotosDeTarjeta(tester);

      await _tapon(tester, 'restablecer-preferencias');
      expect(
        find.byKey(const ValueKey('confirmar-reset-dialog')),
        findsOneWidget,
      );
      final contenido = tester
          .widget<Text>(find.byKey(const ValueKey('confirmar-reset-contenido')))
          .data!;
      expect(contenido, contains('No se borran tus prendas'));
      expect(contenido, contains('outfits guardados'));
      expect(contenido, contains('perfil'));

      await _tapon(tester, 'confirmar-reset-cancel');
      expect(puerto.resets, 0);

      await _tapon(tester, 'restablecer-preferencias');
      await _tapon(tester, 'confirmar-reset-confirm');
      expect(puerto.resets, 1);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('estado-reset-asistente')))
            .data,
        contains('restablecidas'),
      );
      expect(_fotosDeTarjeta(tester), fotos);
      expect(vm.instantaneaIA, isNotNull);
      expect(vm.propuestaActual, isNotNull);
    });

    testWidgets(
      '«Volver a la combinación original» no rehabilita la valoración registrada',
      (tester) async {
        final vm = await _abrir(tester, _Puerto());
        await _tapon(tester, 'valorar-asistente-positivo');
        await _tapon(tester, 'confirmar-valoracion');
        expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);

        // Contrato v6: no hay «Volver a la combinación original»; se verifica
        // que una valoración registrada no se rehabilita al cerrar/abrir el panel.
        await _tapon(tester, 'toggle-por-que');
        await _tapon(tester, 'toggle-por-que');

        expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('valorar-asistente-positivo')),
          findsNothing,
        );
        expect(vm.instantaneaIA, isNotNull);
      },
    );
  });
}
