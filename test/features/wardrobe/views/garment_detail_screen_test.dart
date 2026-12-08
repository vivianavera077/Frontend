import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/views/garment_detail_screen.dart';

void main() {
  group('P15 — Ficha de prenda propia', () {
    testWidgets(
      'muestra solo categoría, color y favorita; el resto se retira',
      (tester) async {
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
        // La categoría aparece en el título de la foto y en su fila.
        expect(
          find.byKey(const ValueKey<String>('garment-detail-categoria')),
          findsOneWidget,
        );
        expect(find.text('Calzado'), findsWidgets);
        // Se muestra el nombre exacto guardado, no la etiqueta del catálogo.
        expect(find.text('azul'), findsOneWidget);
        // El calzado no tiene estampado: la fila no se inventa.
        expect(
          find.byKey(const ValueKey<String>('garment-detail-estampado')),
          findsNothing,
        );
        // Metadatos retirados de la ficha.
        for (final texto in <String>[
          'Tenis azules',
          'Tenis',
          'Deportivo',
          'templado',
          'diario, deporte',
          'Nike',
        ]) {
          expect(find.text(texto), findsNothing, reason: texto);
        }
        // TASK-106: los mensajes informativos se retiraron de la ficha.
        expect(
          find.text('Ver el detalle no significa haber usado la prenda.'),
          findsNothing,
        );
      },
    );

    testWidgets('el estampado aparece solo cuando la prenda lo tiene', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final garment = Garment.fromMap(<String, dynamic>{
        'id': 'g-5',
        'photo_path': 'uid-1/e.jpg',
        'categoria': 'blusas-tops',
        'subcategoria': 'floral',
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
        find.byKey(const ValueKey<String>('garment-detail-estampado')),
        findsOneWidget,
      );
      expect(find.text('Estampado: '), findsOneWidget);
      expect(find.text('Floral'), findsOneWidget);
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

    testWidgets('oculta el código HEX del color guardado', (tester) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final garment = Garment.fromMap(<String, dynamic>{
        'id': 'g-6',
        'photo_path': 'uid-1/h.jpg',
        'categoria': 'blusas-tops',
        'color': 'Vino #722F37',
        'color_dominante': 'vino',
        'created_at': '2026-11-21T10:00:00Z',
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: GarmentDetailScreen(garment: garment),
        ),
      );
      await tester.pumpAndSettle();

      // TASK-128: solo el nombre legible; el HEX queda interno.
      expect(find.text('Vino'), findsOneWidget);
      expect(find.textContaining('#'), findsNothing);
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
