import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fake_saved_outfit_service.dart';
import '../support/fakes_outfit_engine.dart';

const String _textoVacioUno = 'No hay otra prenda que encaje aquí.';
const String _textoVacioDos =
    'Las demás prendas de tu armario no cumplen una condición de este '
    'conjunto: disponibilidad, clima, ocasión, estilo, calzado o color. Tu '
    'prenda principal se mantiene fija y tu conjunto sigue igual.';

OutfitContext _contextoConAccesorio() => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 26),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: inventarioMotor(),
  incluirAccesorios: true,
  accesoriosElegibles: <Garment>[
    prendaMotor('ac-unico', categoria: 'accesorios'),
  ],
);

OutfitContext _contextoSinAccesorio() => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 26),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: inventarioMotor(),
);

/// Una sola cartera real en el armario: el rol existe en la propuesta, pero no
/// hay ninguna otra compatible que pueda ofrecerse como alternativa.
OutfitContext _contextoSinCarteraAlternativa() => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 26),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: inventarioMotor(),
  incluirCartera: true,
  carterasElegibles: <Garment>[
    prendaMotor('car-unica', categoria: 'carteras', subcategoria: 'tote'),
  ],
);

Future<OutfitResultsViewModel> _abrir(
  WidgetTester tester, {
  required OutfitContext contexto,
  Future<void> Function()? onRegistrarAccesorio,
  SavedOutfitService? servicio,
}) async {
  final vm = OutfitResultsViewModel(contexto: contexto);
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: OutfitResultsScreen(
        argumentos: OutfitResultadosArgumentos(contexto: contexto),
        viewModel: vm,
        onRegistrarAccesorio: onRegistrarAccesorio,
        savedOutfitService: servicio,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return vm;
}

Future<void> _abrirSelector(WidgetTester tester, String rol) async {
  final boton = find.byKey(ValueKey<String>('cambiar-prenda-$rol'));
  expect(boton, findsOneWidget);
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'RF-406: vacío de accesorio usa los textos exactos y dos acciones',
    (tester) async {
      final vm = await _abrir(tester, contexto: _contextoConAccesorio());
      expect(vm.propuestaActual!.roles[RolPrenda.accesorio], 'ac-unico');

      await _abrirSelector(tester, 'accesorio');

      expect(find.text(_textoVacioUno), findsOneWidget);
      expect(find.text(_textoVacioDos), findsOneWidget);
      // Frase provisional de TASK-034 retirada: podía ser falsa.
      expect(
        find.textContaining('todos los accesorios posibles'),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('selector-continuar-sin-accesorios')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('selector-registrar-accesorio')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('selector-cuadricula')), findsNothing);
      expect(find.byKey(const ValueKey('selector-vacio-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('selector-vacio-2')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'RF-406: «Continuar sin accesorios» cierra sin cambios y deja guardar',
    (tester) async {
      final vm = await _abrir(tester, contexto: _contextoConAccesorio());
      final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);

      await _abrirSelector(tester, 'accesorio');
      await tester.tap(
        find.byKey(const ValueKey('selector-continuar-sin-accesorios')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('selector-panel')), findsNothing);
      expect(vm.propuestaActual!.roles, antes);
      expect(vm.avisoCambio, isNull);
      final guardar = find.byKey(const ValueKey('guardar-outfit'));
      expect(guardar, findsOneWidget);
      expect(tester.widget<FilledButton>(guardar).onPressed, isNotNull);
    },
  );

  testWidgets(
    'RF-406: «Registrar un accesorio» llama al flujo M2 sin regenerar',
    (tester) async {
      var llamadas = 0;
      final vm = await _abrir(
        tester,
        contexto: _contextoConAccesorio(),
        onRegistrarAccesorio: () async => llamadas++,
      );
      final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);
      final version = vm.propuestaActual!.versionReglas;
      final semilla = vm.propuestaActual!.semilla;

      await _abrirSelector(tester, 'accesorio');
      await tester.tap(
        find.byKey(const ValueKey('selector-registrar-accesorio')),
      );
      await tester.pumpAndSettle();

      expect(llamadas, 1);
      expect(find.byKey(const ValueKey('selector-panel')), findsNothing);
      expect(vm.propuestaActual!.roles, antes);
      expect(vm.propuestaActual!.versionReglas, version);
      expect(vm.propuestaActual!.semilla, semilla);
      expect(vm.avisoCambio, isNull);
    },
  );

  testWidgets(
    'RF-406: los roles principales no añaden las acciones del vacío',
    (tester) async {
      await _abrir(tester, contexto: _contextoSinAccesorio());
      await _abrirSelector(tester, 'superior');

      expect(find.text(_textoVacioUno), findsOneWidget);
      expect(
        find.byKey(const ValueKey('selector-continuar-sin-accesorios')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('selector-registrar-accesorio')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'TASK-037 (#20): vacío de cartera ofrece las dos acciones y no cambia el conjunto',
    (tester) async {
      final vm = await _abrir(
        tester,
        contexto: _contextoSinCarteraAlternativa(),
      );
      expect(vm.propuestaActual!.roles[RolPrenda.cartera], 'car-unica');
      final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);

      await _abrirSelector(tester, 'cartera');

      expect(find.text(_textoVacioUno), findsOneWidget);
      expect(find.text(_textoVacioDos), findsOneWidget);
      expect(
        find.byKey(const ValueKey('selector-continuar-sin-accesorios')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('selector-registrar-accesorio')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('selector-cuadricula')), findsNothing);
      expect(vm.propuestaActual!.roles, antes);
      expect(vm.avisoCambio, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'TASK-037 (#20): tras «Continuar sin accesorios», guardar persiste la propuesta base',
    (tester) async {
      final servicio = FakeSavedOutfitService();
      final vm = await _abrir(
        tester,
        contexto: _contextoConAccesorio(),
        servicio: servicio,
      );
      final propuesta = vm.propuestaActual!;
      final antes = Map<RolPrenda, String>.from(propuesta.roles);
      final esperados = OutfitSaveController.itemsDe(propuesta);

      await _abrirSelector(tester, 'accesorio');
      await tester.tap(
        find.byKey(const ValueKey('selector-continuar-sin-accesorios')),
      );
      await tester.pumpAndSettle();

      expect(vm.propuestaActual!.roles, antes);
      final guardar = find.byKey(const ValueKey('guardar-outfit'));
      expect(tester.widget<FilledButton>(guardar).onPressed, isNotNull);
      await tester.ensureVisible(guardar);
      await tester.pumpAndSettle();
      await tester.tap(guardar);
      await tester.pumpAndSettle();

      expect(servicio.saveCalls, 1);
      expect(servicio.ultimoUid, 'u-1');
      // Se guarda exactamente lo visible: sin prendas inventadas ni cambios
      // de accesorio; «Continuar» no registra uso ni muestra aviso nuevo.
      expect(servicio.itemsGuardados, esperados);
      expect(
        servicio.itemsGuardados!.every((item) => item.garmentId.isNotEmpty),
        isTrue,
      );
      expect(find.text('Look guardado.'), findsOneWidget);
      expect(vm.avisoCambio, isNull);
      expect(tester.takeException(), isNull);
    },
  );
}
