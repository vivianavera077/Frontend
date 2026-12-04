import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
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

SavedOutfit _outfit(String id, String fecha) => SavedOutfit(
  id: id,
  fechaSeleccionada: fecha,
  criterios: const <String, Object?>{'ocasion': 'universidad'},
  sugerencias: const <String, Object?>{},
  createdAt: DateTime(2026),
  items: <ItemGuardado>[
    const ItemGuardado(id: 'item-1', garmentId: 'g-top', rol: 'superior'),
    const ItemGuardado(id: 'item-2', garmentId: 'g-pantalon', rol: 'inferior'),
  ],
);

Future<SavedOutfitsViewModel> _abrir(
  WidgetTester tester,
  FakeSavedOutfitService servicio, {
  bool disableAnimations = false,
}) async {
  final vm = SavedOutfitsViewModel(
    service: servicio,
    uid: 'u-1',
    inventario: _inventario(),
  );
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: MaterialApp(
        theme: StyleMateTheme.light(),
        home: SavedOutfitsScreen(uid: 'u-1', viewModel: vm),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return vm;
}

Future<void> _abrirMenu(WidgetTester tester, String id) async {
  final icono = find.byKey(ValueKey('acciones-guardado-$id'));
  await tester.ensureVisible(icono);
  await tester.pumpAndSettle();
  await tester.tap(icono);
  await tester.pumpAndSettle();
}

Future<void> _elegirEliminar(WidgetTester tester) async {
  final opcion = find.text('Eliminar outfit').last;
  await tester.tap(opcion);
  await tester.pumpAndSettle();
}

void main() {
  group('TASK-025/Fase C — P20 en la interfaz', () {
    testWidgets('icono de tres puntos de 48 px por tarjeta; sin ID visible', (
      tester,
    ) async {
      final servicio = FakeSavedOutfitService(
        filas: <SavedOutfit>[_outfit('o-abc-123', '2026-11-22')],
      );
      await _abrir(tester, servicio);

      expect(
        find.byKey(const ValueKey('acciones-guardado-o-abc-123')),
        findsOneWidget,
      );
      expect(find.text('Outfit del 2026-11-22'), findsOneWidget);
      expect(find.textContaining('o-abc-123'), findsNothing);
      expect(
        find.bySemanticsLabel('Acciones para Outfit del 2026-11-22'),
        findsWidgets,
      );
      final boton = tester.widget<SizedBox>(
        find
            .ancestor(
              of: find.byKey(const ValueKey('acciones-guardado-o-abc-123')),
              matching: find.byType(SizedBox),
            )
            .first,
      );
      expect(boton.width, 48);
      expect(boton.height, 48);
    });

    testWidgets('menú ofrece solo «Eliminar outfit» y Escape lo cierra', (
      tester,
    ) async {
      final servicio = FakeSavedOutfitService(
        filas: <SavedOutfit>[_outfit('o-1', '2026-11-22')],
      );
      await _abrir(tester, servicio);
      await _abrirMenu(tester, 'o-1');

      expect(find.text('Eliminar outfit'), findsOneWidget);
      expect(find.text('Editar'), findsNothing);
      expect(find.text('Compartir'), findsNothing);
      expect(find.text('Duplicar'), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.text('Eliminar outfit'), findsNothing);
      expect(servicio.removeCalls, 0);
      expect(find.text('Outfit del 2026-11-22'), findsOneWidget);
    });

    testWidgets('diálogo nombra fecha legible y Cancelar no borra nada', (
      tester,
    ) async {
      final servicio = FakeSavedOutfitService(
        filas: <SavedOutfit>[_outfit('o-secreto-9', '2026-11-22')],
      );
      await _abrir(tester, servicio);
      await _abrirMenu(tester, 'o-secreto-9');
      await _elegirEliminar(tester);

      expect(
        find.byKey(const ValueKey('confirmar-eliminar-guardado-dialog')),
        findsOneWidget,
      );
      expect(find.text('Eliminar outfit'), findsWidgets);
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('confirmar-eliminar-contenido')),
            )
            .data,
        '¿Eliminar «Outfit del 2026-11-22»? Se quitará este outfit de tu '
        'lista. Tus prendas y tus otros outfits no cambian.',
      );
      expect(find.textContaining('o-secreto-9'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('eliminar-guardado-cancel')));
      await tester.pumpAndSettle();

      expect(servicio.removeCalls, 0);
      expect(find.text('Outfit del 2026-11-22'), findsOneWidget);
      expect(find.byKey(const ValueKey('aviso-eliminar-exito')), findsNothing);
    });

    testWidgets('Escape en el diálogo cierra sin cambios', (tester) async {
      final servicio = FakeSavedOutfitService(
        filas: <SavedOutfit>[_outfit('o-1', '2026-11-22')],
      );
      await _abrir(tester, servicio);
      await _abrirMenu(tester, 'o-1');
      await _elegirEliminar(tester);
      expect(
        find.byKey(const ValueKey('confirmar-eliminar-guardado-dialog')),
        findsOneWidget,
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(servicio.removeCalls, 0);
      expect(find.text('Outfit del 2026-11-22'), findsOneWidget);
    });

    testWidgets('confirmar quita solo esa tarjeta y conserva fotos', (
      tester,
    ) async {
      final servicio = FakeSavedOutfitService(
        filas: <SavedOutfit>[
          _outfit('o-1', '2026-11-22'),
          _outfit('o-2', '2026-11-23'),
        ],
      );
      final vm = await _abrir(tester, servicio);
      final fotosAntes = tester
          .widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage))
          .map((w) => w.imageUrl)
          .toList();

      await _abrirMenu(tester, 'o-1');
      await _elegirEliminar(tester);
      await tester.tap(find.byKey(const ValueKey('eliminar-guardado-confirm')));
      await tester.pumpAndSettle();

      expect(servicio.removeCalls, 1);
      expect(servicio.idEliminado, 'o-1');
      expect(servicio.ultimoUid, 'u-1');
      expect(find.byKey(const ValueKey('guardado-o-1')), findsNothing);
      expect(find.byKey(const ValueKey('guardado-o-2')), findsOneWidget);
      expect(find.text('Outfit del 2026-11-22'), findsNothing);
      expect(find.text('Outfit del 2026-11-23'), findsOneWidget);
      expect(find.text('Outfit eliminado de tu lista.'), findsOneWidget);
      expect(
        tester
            .widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage))
            .map((w) => w.imageUrl)
            .toList(),
        hasLength(fotosAntes.length - 2),
      );
      expect(vm.outfits.map((o) => o.id), <String>['o-2']);
    });

    testWidgets('error conserva tarjeta y Reintentar reabre la confirmación', (
      tester,
    ) async {
      final servicio = FakeSavedOutfitService(
        filas: <SavedOutfit>[_outfit('o-1', '2026-11-22')],
        falloRemove: const SavedOutfitServiceException(
          'Sin conexión con el servicio',
        ),
      );
      await _abrir(tester, servicio);

      await _abrirMenu(tester, 'o-1');
      await _elegirEliminar(tester);
      await tester.tap(find.byKey(const ValueKey('eliminar-guardado-confirm')));
      await tester.pumpAndSettle();

      expect(servicio.removeCalls, 1);
      expect(find.text('Outfit del 2026-11-22'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('aviso-eliminar-error')),
        findsOneWidget,
      );
      expect(
        find.text(
          'No pudimos eliminar el outfit porque no hay conexión. Tu lista '
          'sigue igual.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('reintentar-eliminar')), findsOneWidget);

      servicio.falloRemove = null;
      await tester.tap(find.byKey(const ValueKey('reintentar-eliminar')));
      await tester.pumpAndSettle();
      // El reintento NO elimina sin confirmación.
      expect(servicio.removeCalls, 1);
      expect(
        find.byKey(const ValueKey('confirmar-eliminar-guardado-dialog')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('eliminar-guardado-confirm')));
      await tester.pumpAndSettle();

      expect(servicio.removeCalls, 2);
      expect(find.byKey(const ValueKey('guardado-o-1')), findsNothing);
      expect(find.text('Outfit eliminado de tu lista.'), findsOneWidget);
    });

    testWidgets('eliminar el último muestra estado vacío elegante', (
      tester,
    ) async {
      final servicio = FakeSavedOutfitService(
        filas: <SavedOutfit>[_outfit('o-1', '2026-11-22')],
      );
      final vm = await _abrir(tester, servicio);

      await _abrirMenu(tester, 'o-1');
      await _elegirEliminar(tester);
      await tester.tap(find.byKey(const ValueKey('eliminar-guardado-confirm')));
      await tester.pumpAndSettle();

      expect(vm.estado, EstadoGuardados.vacio);
      expect(find.byKey(const ValueKey('sin-guardados')), findsOneWidget);
      expect(find.text('Todavía no tienes outfits guardados.'), findsOneWidget);
      expect(find.text('Outfit eliminado de tu lista.'), findsOneWidget);
      expect(find.byType(CachedNetworkImage), findsNothing);
      expect(find.textContaining('o-1'), findsNothing);
    });

    testWidgets('con animaciones desactivadas la eliminación funciona', (
      tester,
    ) async {
      final servicio = FakeSavedOutfitService(
        filas: <SavedOutfit>[_outfit('o-1', '2026-11-22')],
      );
      await _abrir(tester, servicio, disableAnimations: true);

      await _abrirMenu(tester, 'o-1');
      await _elegirEliminar(tester);
      await tester.tap(find.byKey(const ValueKey('eliminar-guardado-confirm')));
      await tester.pumpAndSettle();

      expect(servicio.removeCalls, 1);
      expect(find.text('Outfit eliminado de tu lista.'), findsOneWidget);
    });
  });
}
