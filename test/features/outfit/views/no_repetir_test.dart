import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';

import '../support/fake_saved_outfit_service.dart';
import '../support/fakes_outfit_engine.dart';

/// Motor instrumentado: comprueba que «Otra propuesta» no recalcula.
class _EngineConConteo extends OutfitEngine {
  int llamadas = 0;

  @override
  GenerationResult generate(OutfitContext contexto, {int semilla = 1}) {
    llamadas++;
    return super.generate(contexto, semilla: semilla);
  }
}

Widget _app(OutfitResultsViewModel vm) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: OutfitResultsScreen(
    argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
    viewModel: vm,
    saveController: OutfitSaveController(
      service: FakeSavedOutfitService(),
      uid: 'u-1',
    ),
  ),
);

void main() {
  testWidgets(
    'RF-316: no repite propuesta consecutiva mientras haya alternativa',
    (tester) async {
      final engine = _EngineConConteo();
      final vm = OutfitResultsViewModel(
        contexto: OutfitContext(
          uid: 'u-1',
          fecha: DateTime(2026, 11, 22),
          ocasion: 'universidad',
          clima: 'templado',
          prendasElegibles: inventarioMotor(),
        ),
        engine: engine,
        semilla: 9,
      );
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      expect(vm.estado, EstadoResultados.listo);
      expect(vm.propuestas.length, greaterThan(1));
      final firmas = vm.propuestas
          .map((p) => OutfitEngine.firmaRolesPrincipales(p.roles))
          .toList();
      for (var i = 0; i < firmas.length - 1; i++) {
        final hayAlternativaDistinta = firmas
            .skip(i + 1)
            .any((firma) => firma != firmas[i]);
        if (hayAlternativaDistinta) {
          expect(
            firmas[i + 1],
            isNot(firmas[i]),
            reason: 'no se repite la misma firma de roles principals',
          );
        }
      }

      // Recorrido en memoria: ni recalcula ni registra uso ni guarda.
      final boton = find.byKey(const ValueKey('otra-propuesta'));
      while (!vm.agotado) {
        await tester.ensureVisible(boton);
        await tester.pumpAndSettle();
        await tester.tap(boton);
        await tester.pumpAndSettle();
      }
      expect(engine.llamadas, 1);
      expect(find.text('No hay más alternativas'), findsOneWidget);
      expect(tester.widget<OutlinedButton>(boton).onPressed, isNull);
      expect(vm.estado, EstadoResultados.listo);
      expect(
        tester
            .widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage))
            .map((w) => w.imageUrl)
            .every((url) => url.startsWith('https://fotos.stylemate.test/')),
        isTrue,
      );
    },
  );
}
