import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';

import '../support/fakes_outfit_engine.dart';

class _Puerto implements AgentRecommendationPort {
  _Puerto({this.error});

  final Object? error;
  AgentRecommendation? respuesta;
  int llamadas = 0;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    llamadas++;
    if (error != null) {
      throw error!;
    }
    return respuesta;
  }

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async => true;

  @override
  Future<bool> resetPreferences() async => true;

  @override
  Future<bool> undoFeedback() async => false;
}

Widget _app(OutfitResultsViewModel vm) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: OutfitResultsScreen(
    argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
    viewModel: vm,
  ),
);

OutfitResultsViewModel _vm(AgentRecommendationPort puerto) =>
    OutfitResultsViewModel(
      contexto: OutfitContext(
        uid: 'u-1',
        fecha: DateTime(2026, 11, 22),
        ocasion: 'universidad',
        clima: 'templado',
        prendasElegibles: inventarioMotor(),
      ),
      agentService: puerto,
    );

class _PuertoPausado implements AgentRecommendationPort {
  _PuertoPausado(this.respuesta);

  final Completer<AgentRecommendation?> respuesta;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) => respuesta.future;

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async => true;

  @override
  Future<bool> resetPreferences() async => true;

  @override
  Future<bool> undoFeedback() async => false;
}

Future<void> _pantallaEstrecha(WidgetTester tester, Widget app) async {
  tester.view.physicalSize = const Size(320, 720);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
}

void main() {
  group('TASK-032 — contrato visual P19', () {
    testWidgets('«Cambiar esta prenda» ocupa una línea sin ellipsis a 320 dp', (
      tester,
    ) async {
      final vm = _vm(_Puerto());
      await _pantallaEstrecha(tester, _app(vm));

      final boton = find.byKey(const ValueKey('cambiar-prenda-superior'));
      expect(boton, findsOneWidget);
      final etiqueta = find.descendant(
        of: boton,
        matching: find.text('Cambiar esta prenda'),
      );
      final textos = tester.widgetList<Text>(etiqueta);
      expect(textos, isNotEmpty);
      final texto = textos.first;
      expect(texto.maxLines, 1);
      expect(texto.softWrap, isFalse);
      expect(texto.style?.fontSize, 12);
      // TASK-047: contrato de estilo compartido con accesorio y cartera.
      expect(texto.style?.fontWeight, FontWeight.w500);
      expect(texto.style?.height, 1.3);
      expect(texto.style?.color, StyleMateTheme.contrast);
      expect(texto.overflow, isNull);
      final botonTexto = tester.widget<TextButton>(boton);
      expect(botonTexto.style?.alignment, Alignment.centerLeft);
      expect(botonTexto.style?.tapTargetSize, MaterialTapTargetSize.padded);
      expect(
        botonTexto.style?.padding?.resolve(<WidgetState>{}),
        const EdgeInsets.symmetric(horizontal: 6),
      );
      expect(
        botonTexto.style?.foregroundColor?.resolve(<WidgetState>{}),
        StyleMateTheme.primary,
      );
      expect(
        botonTexto.style?.minimumSize?.resolve(<WidgetState>{}),
        Size.zero,
      );
      final iconos = tester.widgetList<Icon>(
        find.descendant(of: boton, matching: find.byIcon(Icons.swap_horiz)),
      );
      expect(iconos, isNotEmpty);
      expect(iconos.first.icon, Icons.swap_horiz);
      expect(iconos.first.size, 16);
      expect(tester.takeException(), isNull);
    });

    testWidgets('flecha a 8 dp de SafeArea, 48×48 y semántica «Volver»', (
      tester,
    ) async {
      final vm = _vm(_Puerto());
      await _pantallaEstrecha(tester, _app(vm));

      final flecha = find.byKey(const ValueKey('volver-generar-outfit'));
      expect(tester.getTopLeft(flecha).dx, 8);
      expect(tester.getSize(flecha).width, 48);
      expect(tester.getSize(flecha).height, 48);
      expect(find.bySemanticsLabel('Volver'), findsOneWidget);
      expect(tester.widget<IconButton>(flecha).tooltip, 'Volver');
    });

    testWidgets('«Restablecer» solo con cambios y confirmación por Snackbar', (
      tester,
    ) async {
      final vm = _vm(_Puerto());
      await _pantallaEstrecha(tester, _app(vm));

      expect(find.text('Repetir combinación'), findsNothing);
      expect(find.byKey(const ValueKey('restablecer-look')), findsNothing);
      expect(find.byKey(const ValueKey('otra-propuesta')), findsOneWidget);

      final antes = vm.propuestas.first;
      vm.cambiarPiezaDelRol(RolPrenda.calzado);
      await tester.pumpAndSettle();
      final restablecer = find.byKey(const ValueKey('restablecer-look'));
      expect(restablecer, findsOneWidget);
      await tester.ensureVisible(restablecer);
      await tester.tap(restablecer);
      await tester.pumpAndSettle();

      expect(find.text('Look restablecido.'), findsOneWidget);
      expect(vm.propuestas.first, antes);
      expect(find.byKey(const ValueKey('restablecer-look')), findsNothing);
    });

    testWidgets(
      'fallo de red: error distinto, fallback del armario y reintento',
      (tester) async {
        final vm = _vm(_Puerto(error: const AgentConnectionException()));
        await _pantallaEstrecha(tester, _app(vm));
        final locales = vm.propuestas.toList();

        final boton = find.byKey(const ValueKey('toggle-por-que'));
        await tester.ensureVisible(boton);
        await tester.tap(boton);
        await tester.pumpAndSettle();

        expect(find.text(mensajeDegradacionAsistente), findsOneWidget);
        expect(
          find.byKey(const ValueKey('aviso-recomendacion-local')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
        expect(find.byKey(const ValueKey('por-que-este-look')), findsOneWidget);
        expect(find.byKey(const ValueKey('bloque-asistente-ia')), findsNothing);
        expect(find.textContaining('192.'), findsNothing);
        expect(vm.propuestas, locales);
        expect(vm.origenEsAgente, isFalse);
      },
    );

    testWidgets('carga sin botón técnico y aviso honesto al resolver', (
      tester,
    ) async {
      final espera = Completer<AgentRecommendation?>();
      final vm = _vm(_PuertoPausado(espera));
      await _pantallaEstrecha(tester, _app(vm));

      expect(find.byKey(const ValueKey('mejorar-con-asistente')), findsNothing);
      expect(find.text('Consultando al asistente…'), findsNothing);
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);

      espera.complete(null);
      await tester.pumpAndSettle();
      expect(find.text(mensajeDegradacionAsistente), findsOneWidget);
      expect(vm.origenEsAgente, isFalse);
    });
  });
}
