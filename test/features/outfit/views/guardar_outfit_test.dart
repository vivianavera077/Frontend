import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fake_saved_outfit_service.dart';
import '../support/fakes_outfit_engine.dart';

List<Garment> _inventario() => <Garment>[
  prendaMotor(
    'top',
    categoria: 'blusas-tops',
    clima: 'templado',
    color: 'blanco',
  ),
  prendaMotor(
    'pantalon',
    categoria: 'pantalones',
    clima: 'templado',
    color: 'azul',
  ),
  prendaMotor(
    'z-tenis',
    categoria: 'calzado',
    subcategoria: 'tenis',
    clima: 'templado',
    color: 'gris',
  ),
  prendaMotor(
    'z-botas',
    categoria: 'calzado',
    subcategoria: 'botas',
    clima: 'templado',
    color: 'cafe',
  ),
];

OutfitContext _contexto() => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: _inventario(),
);

Widget _app(
  OutfitResultsViewModel vm,
  OutfitSaveController control, {
  VoidCallback? onVerGuardados,
}) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: OutfitResultsScreen(
    argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
    viewModel: vm,
    saveController: control,
    onVerGuardados: onVerGuardados,
  ),
);

void main() {
  testWidgets('RF-314: P19 guarda la propuesta visible con IDs reales', (
    tester,
  ) async {
    final servicio = FakeSavedOutfitService();
    final vm = OutfitResultsViewModel(contexto: _contexto(), semilla: 9);
    final control = OutfitSaveController(service: servicio, uid: 'u-1');
    await tester.pumpWidget(_app(vm, control, onVerGuardados: () {}));
    await tester.pumpAndSettle();

    expect(vm.estado, EstadoResultados.listo);
    final propuesta = vm.propuestaActual!;
    final itemsEsperados = OutfitSaveController.itemsDe(propuesta);

    final boton = find.byKey(const ValueKey('guardar-outfit'));
    expect(boton, findsOneWidget);
    expect(find.text('Guardar look'), findsOneWidget);
    expect(tester.widget<FilledButton>(boton).onPressed, isNotNull);
    expect(find.byKey(const ValueKey('otra-propuesta')), findsOneWidget);
    // «Restablecer» solo aparece cuando la propuesta fue modificada.
    expect(find.byKey(const ValueKey('restablecer-look')), findsNothing);

    await tester.ensureVisible(boton);
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();

    expect(servicio.saveCalls, 1);
    expect(servicio.ultimoUid, 'u-1');
    expect(servicio.itemsGuardados, itemsEsperados);
    expect(
      servicio.itemsGuardados!.every((i) => i.garmentId.isNotEmpty),
      isTrue,
    );
    expect(servicio.itemsGuardados.toString(), isNot(contains('http')));
    // TASK-029/v2: una sola confirmación con los textos acordados por DIS.
    expect(find.text('Look guardado.'), findsOneWidget);
    expect(find.text('Look guardado.'), findsOneWidget);
    expect(find.text('Tu outfit ya está guardado.'), findsNothing);
    expect(find.text('Seguir explorando'), findsNothing);
    expect(find.byKey(const ValueKey('ver-guardados')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('snackbar-look-guardado')),
      findsOneWidget,
    );
    expect(tester.widget<FilledButton>(boton).onPressed, isNull);

    // Segundo tap: no reinserta ni siquiera por doble pulsación.
    await tester.tap(boton, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(servicio.saveCalls, 1);
    expect(vm.estado, EstadoResultados.listo);
  });

  testWidgets('RF-314: error muestra reintento y vuelve a habilitar', (
    tester,
  ) async {
    final servicio = FakeSavedOutfitService(
      fallo: const SavedOutfitServiceException('Sin conexión'),
    );
    final vm = OutfitResultsViewModel(contexto: _contexto(), semilla: 9);
    final control = OutfitSaveController(service: servicio, uid: 'u-1');
    await tester.pumpWidget(_app(vm, control));
    await tester.pumpAndSettle();

    final boton = find.byKey(const ValueKey('guardar-outfit'));
    await tester.ensureVisible(boton);
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('error-guardado')), findsOneWidget);
    expect(find.textContaining('No pudimos guardar el outfit'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(tester.widget<FilledButton>(boton).onPressed, isNotNull);

    servicio.fallo = null;
    await tester.tap(boton);
    await tester.pumpAndSettle();
    expect(servicio.saveCalls, 2);
    expect(find.text('Look guardado.'), findsOneWidget);
  });

  testWidgets('RF-314: enlace a P20 se ofrece tras guardar', (tester) async {
    var abrio = false;
    final servicio = FakeSavedOutfitService();
    final vm = OutfitResultsViewModel(contexto: _contexto(), semilla: 9);
    final control = OutfitSaveController(service: servicio, uid: 'u-1');
    await tester.pumpWidget(
      _app(vm, control, onVerGuardados: () => abrio = true),
    );
    await tester.pumpAndSettle();

    final boton = find.byKey(const ValueKey('guardar-outfit'));
    await tester.ensureVisible(boton);
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();

    final enlace = find.byKey(const ValueKey('ver-guardados'));
    await tester.ensureVisible(enlace);
    await tester.pumpAndSettle();
    await tester.tap(enlace);
    await tester.pumpAndSettle();
    expect(abrio, isTrue);
  });

  testWidgets('P19 conserva fotos reales y sus acciones al guardar', (
    tester,
  ) async {
    final vm = OutfitResultsViewModel(contexto: _contexto(), semilla: 9);
    final control = OutfitSaveController(
      service: FakeSavedOutfitService(),
      uid: 'u-1',
    );
    await tester.pumpWidget(_app(vm, control));
    await tester.pumpAndSettle();

    expect(
      tester
          .widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage))
          .map((w) => w.imageUrl)
          .every((url) => url.startsWith('https://fotos.stylemate.test/')),
      isTrue,
    );
    expect(find.byKey(const ValueKey('sin-alternativas')), findsNothing);
  });
}
