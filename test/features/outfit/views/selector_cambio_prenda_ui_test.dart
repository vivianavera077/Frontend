import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart'
    show alternativasCompatibles, mensajeCambioCorrecto;
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fakes_outfit_engine.dart';

const String ayudaSelector =
    'Elige otra prenda compatible de tu armario. Tu prenda principal y las '
    'demás piezas siguen igual.';

OutfitContext _contexto(
  List<Garment> inventario, {
  String? anclaId,
  String? tipoCalzado,
}) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 24),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: inventario,
  anclaId: anclaId,
  tipoCalzado: tipoCalzado,
);

List<Garment> _inventario({bool conAlternativas = true}) => <Garment>[
  prendaMotor(
    'top',
    categoria: 'blusas-tops',
  ).copyWith(nombreEtiqueta: 'Blusa ancla'),
  prendaMotor(
    'pantalon',
    categoria: 'pantalones',
  ).copyWith(nombreEtiqueta: 'Pantalón'),
  prendaMotor(
    'z-tenis',
    categoria: 'calzado',
    subcategoria: 'tenis',
  ).copyWith(nombreEtiqueta: 'Tenis blancos'),
  if (conAlternativas) ...<Garment>[
    prendaMotor(
      'z-azules',
      categoria: 'calzado',
      subcategoria: 'tenis',
    ).copyWith(
      nombreEtiqueta: 'Tenis azules',
      photoUrl: 'https://fotos.stylemate.test/z-azules.jpg',
    ),
    prendaMotor(
      'z-grises',
      categoria: 'calzado',
      subcategoria: 'tenis',
    ).copyWith(
      nombreEtiqueta: 'Tenis grises',
      photoUrl: 'https://fotos.stylemate.test/z-grises.jpg',
    ),
  ],
];

Future<OutfitResultsViewModel> _pantalla(
  WidgetTester tester, {
  required OutfitContext contexto,
  OutfitResultsViewModel? viewModel,
}) async {
  final vm = viewModel ?? OutfitResultsViewModel(contexto: contexto);
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: OutfitResultsScreen(
        argumentos: OutfitResultadosArgumentos(contexto: contexto),
        viewModel: vm,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return vm;
}

Future<void> _abrirCalzado(WidgetTester tester) async {
  final boton = find.byKey(const ValueKey('cambiar-prenda-calzado'));
  expect(boton, findsOneWidget);
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
  expect(
    find.byKey(const ValueKey('selector-cuadricula')).evaluate().isNotEmpty ||
        find.byKey(const ValueKey('selector-vacio-1')).evaluate().isNotEmpty ||
        find.byKey(const ValueKey('selector-error')).evaluate().isNotEmpty,
    isTrue,
  );
}

int _crossAxisCount(WidgetTester tester) {
  final grid = find.byKey(const ValueKey('selector-cuadricula'));
  final delegate =
      tester.widget<GridView>(grid).gridDelegate
          as SliverGridDelegateWithFixedCrossAxisCount;
  return delegate.crossAxisCount;
}

void _tamano(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
  });
}

void main() {
  testWidgets(
    'abre el panel, identifica la prenda en uso y muestra fotos y nombres reales',
    (tester) async {
      final contexto = _contexto(_inventario(), anclaId: 'top');
      final vm = await _pantalla(tester, contexto: contexto);
      final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);

      await _abrirCalzado(tester);

      expect(find.text('Cambiar calzado'), findsOneWidget);
      expect(find.text(ayudaSelector), findsOneWidget);
      expect(
        find.byKey(const ValueKey('selector-badge-en-uso')),
        findsOneWidget,
      );
      expect(find.text('En uso'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('selector-foto-actual')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<CachedNetworkImage>(
              find.byKey(const ValueKey('selector-foto-actual')),
            )
            .imageUrl,
        vm.fotoDe(antes[RolPrenda.calzado]!),
      );
      final cancelar = find.byKey(const ValueKey('selector-cancelar'));
      expect(cancelar, findsOneWidget);
      final semanticaCancelar = tester.widget<Semantics>(
        find.ancestor(of: cancelar, matching: find.byType(Semantics)).first,
      );
      expect(semanticaCancelar.properties.button, isTrue);
      expect(semanticaCancelar.properties.label, 'Cancelar sin cambios');

      final opciones = vm.alternativasDelRol(RolPrenda.calzado);
      expect(opciones, hasLength(2));
      for (final opcion in opciones) {
        final nombre = vm.etiquetaDe(opcion.id);
        final celda = find.byKey(
          ValueKey<String>('selector-opcion-${opcion.id}'),
        );
        expect(celda, findsOneWidget);
        final semanticaCelda = tester.widget<Semantics>(
          find.ancestor(of: celda, matching: find.byType(Semantics)).first,
        );
        expect(semanticaCelda.properties.button, isTrue);
        expect(semanticaCelda.properties.label, 'Elegir $nombre');
        expect(
          tester
              .widget<CachedNetworkImage>(
                find.byKey(ValueKey<String>('selector-foto-${opcion.id}')),
              )
              .imageUrl,
          vm.fotoDe(opcion.id),
        );
      }
      // Sin IDs, puntuaciones ni texto técnico en la interfaz.
      expect(find.text('z-azules'), findsNothing);
      expect(find.text('z-grises'), findsNothing);
    },
  );

  testWidgets(
    'elegir una opción cambia foto y nombre, conserva ancla y demás piezas',
    (tester) async {
      final contexto = _contexto(_inventario(), anclaId: 'top');
      final vm = await _pantalla(tester, contexto: contexto);
      final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);

      await _abrirCalzado(tester);
      final elegida = vm.alternativasDelRol(RolPrenda.calzado).first;
      final fotoElegida = vm.fotoDe(elegida.id);
      expect(fotoElegida, isNot(vm.fotoDe(antes[RolPrenda.calzado]!)));

      await tester.tap(
        find.byKey(ValueKey<String>('selector-opcion-${elegida.id}')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('selector-cuadricula')), findsNothing);
      final despues = vm.propuestaActual!.roles;
      expect(despues[RolPrenda.calzado], elegida.id);
      expect(vm.fotoDe(despues[RolPrenda.calzado]!), fotoElegida);
      expect(find.text(vm.etiquetaDe(elegida.id)), findsWidgets);
      for (final entrada in antes.entries) {
        if (entrada.key == RolPrenda.calzado) {
          continue;
        }
        expect(despues[entrada.key], entrada.value);
      }
      expect(despues[RolPrenda.superior], 'top');
      expect(find.byKey(const ValueKey('aviso-cambio')), findsOneWidget);
      expect(find.text(mensajeCambioCorrecto), findsOneWidget);
    },
  );

  testWidgets('Cancelar, tocar fuera y Escape cierran sin cambios', (
    tester,
  ) async {
    final contexto = _contexto(_inventario(), anclaId: 'top');
    final vm = await _pantalla(tester, contexto: contexto);
    final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);

    await _abrirCalzado(tester);
    await tester.tap(find.byKey(const ValueKey('selector-cancelar')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selector-cuadricula')), findsNothing);
    expect(vm.propuestaActual!.roles, antes);
    expect(vm.avisoCambio, isNull);

    await _abrirCalzado(tester);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selector-cuadricula')), findsNothing);
    expect(vm.propuestaActual!.roles, antes);

    await _abrirCalzado(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selector-cuadricula')), findsNothing);
    expect(vm.propuestaActual!.roles, antes);
    expect(find.byKey(const ValueKey('aviso-cambio')), findsNothing);
  });

  testWidgets('sin alternativas muestra los dos textos del estado vacío', (
    tester,
  ) async {
    await _pantalla(
      tester,
      contexto: _contexto(_inventario(conAlternativas: false)),
    );
    await _abrirCalzado(tester);

    expect(find.byKey(const ValueKey('selector-vacio-1')), findsOneWidget);
    expect(find.text('No hay otra prenda que encaje aquí.'), findsOneWidget);
    expect(find.byKey(const ValueKey('selector-vacio-2')), findsOneWidget);
    expect(
      find.text(
        'Las demás prendas de tu armario no cumplen una condición de este '
        'conjunto: disponibilidad, clima, ocasión, estilo, calzado o color. '
        'Tu prenda principal se mantiene fija y tu conjunto sigue igual.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('selector-cuadricula')), findsNothing);
    expect(find.byKey(const ValueKey('selector-cancelar')), findsOneWidget);
    // El panel es compacto: no ocupa el 85 % de la pantalla con texto corto.
    final panel = tester.getSize(find.byKey(const ValueKey('selector-panel')));
    final altoPantalla =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(panel.height, lessThan(altoPantalla * 0.5));
  });

  testWidgets(
    'inventario grande: una sola consulta y desplazamiento sin recalcular',
    (tester) async {
      var consultas = 0;
      final base = _inventario();
      final ampliado = <Garment>[
        ...base,
        for (var i = 0; i < 80; i++)
          prendaMotor(
            'z-extra-$i',
            categoria: 'calzado',
            subcategoria: 'tenis',
          ).copyWith(nombreEtiqueta: 'Tenis extra $i'),
      ];
      final contexto = _contexto(ampliado, anclaId: 'top');
      final vm = OutfitResultsViewModel(
        contexto: contexto,
        consultarAlternativasFn:
            (propuesta, rol, inventario, criterios, ancla) {
              consultas++;
              return alternativasCompatibles(
                propuesta,
                rol,
                inventario,
                criterios,
                ancla,
              );
            },
      );
      await _pantalla(tester, contexto: contexto, viewModel: vm);
      await _abrirCalzado(tester);

      expect(consultas, 1);
      final cuadricula = find.byKey(const ValueKey('selector-cuadricula'));
      for (var i = 0; i < 5; i++) {
        await tester.pump();
      }
      final areaDesplazable = find.ancestor(
        of: cuadricula,
        matching: find.byType(SingleChildScrollView),
      );
      await tester.drag(areaDesplazable, const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(consultas, 1);
      expect(find.byKey(const ValueKey('selector-cancelar')), findsOneWidget);
    },
  );

  testWidgets('móvil estrecho: tres columnas sin cambiar el orden', (
    tester,
  ) async {
    _tamano(tester, const Size(390, 900));
    await _pantalla(tester, contexto: _contexto(_inventario(), anclaId: 'top'));
    await _abrirCalzado(tester);
    expect(_crossAxisCount(tester), 3);
  });

  testWidgets('ventana ancha: cuatro columnas sin cambiar el orden', (
    tester,
  ) async {
    _tamano(tester, const Size(900, 900));
    await _pantalla(tester, contexto: _contexto(_inventario(), anclaId: 'top'));
    await _abrirCalzado(tester);
    expect(_crossAxisCount(tester), 4);
  });

  testWidgets(
    'el error solo aparece ante una excepción real y permite reintentar',
    (tester) async {
      var fallar = true;
      final contexto = _contexto(_inventario(), anclaId: 'top');
      final vm = OutfitResultsViewModel(
        contexto: contexto,
        consultarAlternativasFn:
            (propuesta, rol, inventario, criterios, ancla) {
              if (fallar) {
                throw StateError('fallo controlado de prueba');
              }
              return alternativasCompatibles(
                propuesta,
                rol,
                inventario,
                criterios,
                ancla,
              );
            },
      );
      await _pantalla(tester, contexto: contexto, viewModel: vm);
      await _abrirCalzado(tester);

      expect(find.byKey(const ValueKey('selector-error')), findsOneWidget);
      expect(
        find.text('No pudimos cargar las opciones. Tu conjunto no cambió.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('selector-cuadricula')), findsNothing);

      fallar = false;
      await tester.tap(find.byKey(const ValueKey('selector-reintentar')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('selector-cuadricula')), findsOneWidget);
      expect(find.byKey(const ValueKey('selector-error')), findsNothing);
    },
  );

  testWidgets('el foco vuelve al botón de origen al cerrar el panel', (
    tester,
  ) async {
    final contexto = _contexto(_inventario(), anclaId: 'top');
    await _pantalla(tester, contexto: contexto);
    await _abrirCalzado(tester);
    expect(find.byKey(const ValueKey('selector-cancelar')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('selector-cancelar')));
    await tester.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      contains('cambiar-calzado'),
    );
  });
}
