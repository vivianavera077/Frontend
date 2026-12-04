import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/views/garment_detail_screen.dart';

void main() {
  group('P15 — Ficha de prenda propia', () {
    testWidgets('recupera y muestra todos los metadatos guardados', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final garment = Garment.fromMap(<String, dynamic>{
        'id': 'g-1',
        'photo_path': 'uid-1/g.jpg',
        'categoria': 'calzado',
        'nombre_etiqueta': 'Tenis azules',
        'subcategoria': 'tenis',
        'estilo': 'deportivo',
        'clima': 'templado',
        'ocasiones': <String>['diario', 'deporte'],
        'color_dominante': 'azul',
        'color': 'azul',
        'es_favorita': true,
        'created_at': '2026-11-21T10:00:00Z',
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: GarmentDetailScreen(garment: garment),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('garment-detail-metadata')),
        findsOneWidget,
      );
      expect(find.text('Tenis azules'), findsOneWidget);
      expect(find.text('Calzado'), findsOneWidget);
      expect(find.text('Tenis'), findsOneWidget);
      expect(find.text('Deportivo'), findsOneWidget);
      expect(find.text('templado'), findsOneWidget);
      expect(find.text('diario, deporte'), findsOneWidget);
      // Se muestra el nombre exacto guardado, no la etiqueta del catálogo.
      expect(find.text('azul'), findsOneWidget);
      expect(
        find.text('Ver el detalle no significa haber usado la prenda.'),
        findsOneWidget,
      );
    });

    testWidgets('campos sin dato no se inventan', (tester) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final garment = Garment.fromMap(<String, dynamic>{
        'id': 'g-2',
        'photo_path': 'uid-1/x.jpg',
        'categoria': 'faldas',
        'created_at': '2026-11-21T10:00:00Z',
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: GarmentDetailScreen(garment: garment),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sin dato'), findsWidgets);
      expect(
        find.byKey(const ValueKey<String>('garment-detail-color')),
        findsOneWidget,
      );
    });

    testWidgets('muestra el nombre exacto del color personalizado', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final garment = Garment.fromMap(<String, dynamic>{
        'id': 'g-3',
        'photo_path': 'uid-1/c.jpg',
        'categoria': 'blusas-tops',
        'color': 'Rosa pastel',
        'color_dominante': 'rosa-pastel',
        'created_at': '2026-11-21T10:00:00Z',
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: GarmentDetailScreen(garment: garment),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rosa pastel'), findsOneWidget);
      expect(find.text('rosa-pastel'), findsNothing);
    });

    testWidgets('sin color exacto usa el dominante como respaldo', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final garment = Garment.fromMap(<String, dynamic>{
        'id': 'g-4',
        'photo_path': 'uid-1/d.jpg',
        'categoria': 'faldas',
        'color_dominante': 'azul',
        'created_at': '2026-11-21T10:00:00Z',
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: GarmentDetailScreen(garment: garment),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Azul'), findsOneWidget);
    });
  });
}
