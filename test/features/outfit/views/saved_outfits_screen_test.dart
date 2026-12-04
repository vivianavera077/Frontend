import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/outfit/models/saved_outfits_args.dart';
import 'package:stylemate/features/outfit/view_models/saved_outfits_view_model.dart';
import 'package:stylemate/features/outfit/views/saved_outfits_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fake_saved_outfit_service.dart';
import '../support/fakes_outfit_engine.dart';

Map<String, Garment> _inventario() => <String, Garment>{
  'g-top': prendaMotor(
    'g-top',
    categoria: 'blusas-tops',
    fotoUrl: 'https://fotos.stylemate.test/top.jpg',
  ),
  'g-pantalon': prendaMotor(
    'g-pantalon',
    categoria: 'pantalones',
    fotoUrl: 'https://fotos.stylemate.test/pantalon.jpg',
  ),
};

SavedOutfit _outfit({String id = 'o-1', bool conPrendaBaja = true}) =>
    SavedOutfit(
      id: id,
      fechaSeleccionada: '2026-11-22',
      criterios: const <String, Object?>{
        'ocasion': 'universidad',
        'clima': 'templado',
      },
      sugerencias: const <String, Object?>{},
      createdAt: DateTime(2026),
      items: <ItemGuardado>[
        const ItemGuardado(id: 'i-1', garmentId: 'g-top', rol: 'superior'),
        const ItemGuardado(id: 'i-2', garmentId: 'g-pantalon', rol: 'inferior'),
        if (conPrendaBaja)
          const ItemGuardado(id: 'i-3', garmentId: 'g-baja', rol: 'calzado'),
      ],
    );

Widget _app(
  SavedOutfitsViewModel vm, {
  VoidCallback? onVerPropuestas,
  SavedOutfitsArgs? args,
  VoidCallback? onSalirSinPila,
}) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: SavedOutfitsScreen(
    uid: 'u-1',
    viewModel: vm,
    onVerPropuestas: onVerPropuestas,
    args: args,
    onSalirSinPila: onSalirSinPila,
  ),
);

List<String> _fotos(WidgetTester tester) => tester
    .widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage))
    .map((w) => w.imageUrl)
    .toList();

void main() {
  testWidgets('P20 resuelve fotos por ID y avisa de prendas dadas de baja', (
    tester,
  ) async {
    final servicio = FakeSavedOutfitService(filas: <SavedOutfit>[_outfit()]);
    final vm = SavedOutfitsViewModel(
      service: servicio,
      uid: 'u-1',
      inventario: _inventario(),
    );
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(servicio.listCalls, 1);
    expect(servicio.ultimoUid, 'u-1');
    expect(find.text('Mis outfits guardados'), findsWidgets);
    expect(find.text('Outfit del 2026-11-22'), findsOneWidget);
    expect(find.textContaining('Ocasión: Universidad'), findsOneWidget);
    expect(find.textContaining('Clima: Templado'), findsOneWidget);
    expect(_fotos(tester), <String>[
      'https://fotos.stylemate.test/top.jpg',
      'https://fotos.stylemate.test/pantalon.jpg',
    ]);
    expect(find.byKey(const ValueKey('aviso-prendas-bajas')), findsOneWidget);
    expect(
      find.text('Algunas prendas ya no están disponibles'),
      findsOneWidget,
    );
    expect(find.text('No disponible'), findsOneWidget);
    expect(find.text('Calzado'), findsOneWidget);
    expect(find.text('Superior'), findsOneWidget);
  });

  testWidgets('P20 no duplica fotos: misma prenda, misma URL firmada', (
    tester,
  ) async {
    final servicio = FakeSavedOutfitService(
      filas: <SavedOutfit>[
        _outfit(id: 'o-1', conPrendaBaja: false),
        _outfit(id: 'o-2', conPrendaBaja: false),
      ],
    );
    final vm = SavedOutfitsViewModel(
      service: servicio,
      uid: 'u-1',
      inventario: _inventario(),
    );
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    final fotos = _fotos(tester);
    expect(fotos, hasLength(4));
    expect(fotos.where((u) => u.endsWith('top.jpg')), hasLength(2));
    expect(fotos.first, fotos[2]);
    expect(find.byKey(const ValueKey('aviso-prendas-bajas')), findsNothing);
  });

  testWidgets('P20 vacío ofrece volver a propuestas', (tester) async {
    var volvio = false;
    final vm = SavedOutfitsViewModel(
      service: FakeSavedOutfitService(),
      uid: 'u-1',
      inventario: _inventario(),
    );
    await tester.pumpWidget(_app(vm, onVerPropuestas: () => volvio = true));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('sin-guardados')), findsOneWidget);
    expect(find.text('Todavía no tienes outfits guardados.'), findsOneWidget);
    final boton = find.byKey(const ValueKey('ver-propuestas'));
    await tester.ensureVisible(boton);
    await tester.pumpAndSettle();
    await tester.tap(boton);
    await tester.pumpAndSettle();
    expect(volvio, isTrue);
  });

  testWidgets('P20 error permite reintentar sin perder el historial', (
    tester,
  ) async {
    final servicio = FakeSavedOutfitService(
      fallo: const SavedOutfitServiceException('Sin conexión'),
    );
    final vm = SavedOutfitsViewModel(
      service: servicio,
      uid: 'u-1',
      inventario: _inventario(),
    );
    await tester.pumpWidget(_app(vm));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('error-guardados')), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);

    servicio
      ..fallo = null
      ..filas = <SavedOutfit>[_outfit(conPrendaBaja: false)];
    final reintentar = find.byKey(const ValueKey('reintentar-guardados'));
    await tester.ensureVisible(reintentar);
    await tester.pumpAndSettle();
    await tester.tap(reintentar);
    await tester.pumpAndSettle();

    expect(servicio.listCalls, 2);
    expect(find.text('Outfit del 2026-11-22'), findsOneWidget);
  });

  group('TASK-018 — origen de navegación de P20', () {
    testWidgets('sin argumento conserva la flecha de propuestas', (
      tester,
    ) async {
      final vm = SavedOutfitsViewModel(
        service: FakeSavedOutfitService(),
        uid: 'u-1',
        inventario: _inventario(),
      );
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      // TASK-023/Fase A: la flecha es solo icono; la etiqueta queda en Semantics.
      expect(find.text('Volver a tus propuestas'), findsNothing);
      expect(find.bySemanticsLabel('Volver a tus propuestas'), findsWidgets);
      expect(find.byKey(const ValueKey('volver-propuestas')), findsOneWidget);
      expect(find.text('Volver al perfil'), findsNothing);
      expect(find.byKey(const ValueKey('sin-guardados')), findsOneWidget);
      expect(find.text('Todavía no tienes outfits guardados.'), findsOneWidget);
    });

    testWidgets('desde Perfil la flecha vuelve al perfil', (tester) async {
      final vm = SavedOutfitsViewModel(
        service: FakeSavedOutfitService(),
        uid: 'u-1',
        inventario: _inventario(),
      );
      await tester.pumpWidget(
        _app(vm, args: const SavedOutfitsArgs(OrigenGuardados.perfil)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Volver al perfil'), findsNothing);
      expect(find.text('Volver a tus propuestas'), findsNothing);
      expect(find.bySemanticsLabel('Volver al perfil'), findsWidgets);
      expect(find.byKey(const ValueKey('volver-propuestas')), findsOneWidget);
      // El historial persistido se consulta igual sin outfits generados.
      expect(
        (tester.widget<SavedOutfitsScreen>(find.byType(SavedOutfitsScreen)))
            .viewModel,
        same(vm),
      );
    });

    testWidgets('args de ruta llegan a P20 y la flecha hace pop al origen', (
      tester,
    ) async {
      final vm = SavedOutfitsViewModel(
        service: FakeSavedOutfitService(),
        uid: 'u-1',
        inventario: _inventario(),
      );
      var salidasSeguras = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: const Scaffold(body: Text('origen-real')),
          onGenerateRoute: (settings) {
            if (settings.name != SavedOutfitsScreen.routeName) {
              return null;
            }
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => SavedOutfitsScreen(
                uid: 'u-1',
                viewModel: vm,
                args: SavedOutfitsArgs.from(settings.arguments),
                onSalirSinPila: () => salidasSeguras++,
              ),
            );
          },
        ),
      );

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pushNamed(
        SavedOutfitsScreen.routeName,
        arguments: const SavedOutfitsArgs(OrigenGuardados.perfil),
      );
      await tester.pumpAndSettle();

      expect(find.text('Volver al perfil'), findsNothing);
      expect(find.bySemanticsLabel('Volver al perfil'), findsWidgets);
      expect(navigator.canPop(), isTrue);

      await tester.tap(find.byKey(const ValueKey('volver-propuestas')));
      await tester.pumpAndSettle();

      expect(find.text('origen-real'), findsOneWidget);
      expect(salidasSeguras, 0);
    });

    testWidgets('sin pila (deep link) usa la salida segura una sola vez', (
      tester,
    ) async {
      final vm = SavedOutfitsViewModel(
        service: FakeSavedOutfitService(),
        uid: 'u-1',
        inventario: _inventario(),
      );
      var salidas = 0;
      await tester.pumpWidget(
        _app(
          vm,
          args: const SavedOutfitsArgs(OrigenGuardados.perfil),
          onSalirSinPila: () => salidas++,
        ),
      );
      await tester.pumpAndSettle();

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      expect(navigator.canPop(), isFalse);

      final flecha = find.byKey(const ValueKey('volver-propuestas'));
      await tester.tap(flecha);
      await tester.pumpAndSettle();

      expect(salidas, 1);
      expect(find.byType(SavedOutfitsScreen), findsOneWidget);
    });
  });
}
