import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart'
    show mensajeAnclaNoDisponible;
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/generate_outfit_screen.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';
import '../support/fakes_outfit_engine.dart';

Future<OutfitGenerationViewModel> _asistente({required bool disponible}) async {
  final ancla = prendaMotor(
    'ancla-1',
    categoria: 'blusas-tops',
    disponibilidad: disponible
        ? Disponibilidad.disponible
        : Disponibilidad.lavanderia,
  ).copyWith(nombreEtiqueta: 'Mi blusa');
  final wardrobe = WardrobeViewModel(
    garmentService: FakeOutfitGarmentService([ancla]),
    uid: 'u-1',
  );
  await wardrobe.load();
  final vm = OutfitGenerationViewModel(uid: 'u-1', wardrobe: wardrobe);
  vm.setAncla(ancla);
  vm.setOcasion('universidad');
  vm.setClima('templado');
  return vm;
}

void main() {
  testWidgets('P18 muestra la franja del ancla y su foto resuelta', (
    tester,
  ) async {
    final vm = await _asistente(disponible: true);
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: GenerateOutfitScreen(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('franja-ancla')), findsOneWidget);
    expect(find.text('Combinando con: Mi blusa'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('aviso-ancla-no-disponible')),
      findsNothing,
    );
    expect(vm.contexto.anclaId, 'ancla-1');
  });

  testWidgets(
    'P18 con ancla no disponible muestra aviso y acción, sin generar',
    (tester) async {
      final vm = await _asistente(disponible: false);
      var vioEstado = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: GenerateOutfitScreen(
            viewModel: vm,
            onVerEstadoPrenda: () => vioEstado = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(mensajeAnclaNoDisponible), findsOneWidget);
      final accion = find.byKey(const ValueKey('ver-estado-prenda'));
      expect(accion, findsOneWidget);
      expect(find.text('Buscar opciones'), findsNothing);
      await tester.ensureVisible(accion);
      await tester.tap(accion);
      await tester.pumpAndSettle();
      expect(vioEstado, isTrue);
      expect(vm.mostrarEstadoMotor, isFalse);
    },
  );

  testWidgets('P19 cambia solo una pieza, conserva el ancla y avisa', (
    tester,
  ) async {
    final inventario = <Garment>[
      prendaMotor('ancla-1', categoria: 'blusas-tops'),
      ...inventarioMotor(),
    ];
    final contexto = OutfitContext(
      uid: 'u-1',
      ocasion: 'universidad',
      clima: 'templado',
      prendasElegibles: inventario,
      anclaId: 'ancla-1',
    );
    final vm = OutfitResultsViewModel(contexto: contexto);
    await tester.pumpWidget(
      MaterialApp(
        theme: StyleMateTheme.light(),
        home: OutfitResultsScreen(
          argumentos: OutfitResultadosArgumentos(
            contexto: contexto,
            ancla: inventario.first,
          ),
          viewModel: vm,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('franja-ancla')), findsOneWidget);
    final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);
    expect(antes[RolPrenda.superior], 'ancla-1');
    expect(find.byKey(const ValueKey('cambiar-prenda-superior')), findsNothing);

    final botonCalzado = find.byKey(const ValueKey('cambiar-prenda-calzado'));
    expect(botonCalzado, findsOneWidget);
    await tester.ensureVisible(botonCalzado);
    await tester.tap(botonCalzado);
    await tester.pumpAndSettle();

    // TASK-024/Fase B: el cambio ya no es secuencial; se elige en el sheet.
    final elegida = vm.alternativasDelRol(RolPrenda.calzado).first;
    await tester.tap(
      find.byKey(ValueKey<String>('selector-opcion-${elegida.id}')),
    );
    await tester.pumpAndSettle();

    final despues = vm.propuestaActual!.roles;
    expect(despues[RolPrenda.calzado], isNot(antes[RolPrenda.calzado]));
    for (final entrada in antes.entries) {
      if (entrada.key == RolPrenda.calzado) {
        continue;
      }
      expect(despues[entrada.key], entrada.value);
    }
    expect(despues[RolPrenda.superior], 'ancla-1');
    expect(find.byKey(const ValueKey<String>('aviso-cambio')), findsOneWidget);
  });
}
