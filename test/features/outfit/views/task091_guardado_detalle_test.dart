import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/outfit/models/maquillaje.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';
import 'package:stylemate/features/outfit/views/maquillaje_detalle.dart';

import '../support/fake_saved_outfit_service.dart';

Maquillaje _v7() => Maquillaje(
  look: const LookMaquillaje(
    id: 'natural',
    nombre: 'Natural',
    explicacion: 'Look acorde al outfit.',
  ),
  labiales: const <MuestraLabial>[
    MuestraLabial(nombre: 'Nude', color: '#D9A38B'),
  ],
  sombras: const <MuestraSombra>[
    MuestraSombra(nombre: 'Beige', color: '#D7C4A3'),
  ],
  origen: 'propios',
  productos: const <ProductoMaquillajeRecomendado>[
    ProductoMaquillajeRecomendado(
      id: 'prod-1',
      nombre: 'Labial cereza',
      categoria: 'labial',
      colorHex: '#B23A48',
      tonos: <String>['Cereza'],
      fotoPath: 'u-1/foto.jpg',
      fotoUrl: 'https://firmado.local/foto',
    ),
  ],
);

void main() {
  group('TASK-091 — guardado y detalle histórico', () {
    test('guardar conserva la instantánea completa sin URL firmada', () async {
      final servicio = FakeSavedOutfitService();
      final control = OutfitSaveController(service: servicio, uid: 'u-1');
      final propuesta = propuestaDePrueba().copyWith(maquillaje: _v7());

      await control.guardar(
        propuesta: propuesta,
        contexto: contextoDePrueba().copyWith(incluirMaquillaje: true),
      );

      final guardado = servicio.sugerenciasGuardadas!['maquillaje'];
      expect(guardado, isA<Map<String, Object?>>());
      final mapa = guardado as Map<String, Object?>;
      expect(mapa['origen'], 'propios');
      expect(mapa.toString(), isNot(contains('fotoUrl')));
      expect(mapa.toString(), isNot(contains('https://')));
      expect(mapa.toString(), contains('fotoPath'));
      control.dispose();
    });

    test('el detalle lee la instantánea sin volver a consultar nada', () {
      final instantanea = _v7().toJson();
      final detalle = DetalleHistorial.fromJson(<String, Object?>{
        'id': 'outfit-1',
        'criterios': <String, Object?>{'ocasion': 'universidad'},
        'sugerencias': <String, Object?>{'maquillaje': instantanea},
        'items': <Object?>[],
      });

      expect(detalle.maquillaje, isNotNull);
      expect(detalle.maquillaje!.esPropios, isTrue);
      expect(detalle.maquillaje!.productos.single.nombre, 'Labial cereza');
      expect(
        SavedOutfit(
          id: 'outfit-1',
          fechaSeleccionada: '2026-11-30',
          criterios: const <String, Object?>{},
          sugerencias: <String, Object?>{'maquillaje': instantanea},
          createdAt: DateTime(2026, 11, 30),
          items: const <ItemGuardado>[],
        ).maquillaje!.productos,
        hasLength(1),
      );
    });

    testWidgets('detalle histórico muestra producto propio con su foto', (
      tester,
    ) async {
      final detalle = DetalleHistorial.fromJson(<String, Object?>{
        'id': 'outfit-1',
        'sugerencias': <String, Object?>{'maquillaje': _v7().toJson()},
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: Scaffold(
            body: MaquillajeDetalle(
              maquillaje: detalle.maquillaje!,
              fotoUrls: const <String, String>{
                'u-1/foto.jpg': 'https://firmado.local/foto',
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('maquillaje-productos-propios')),
        findsOneWidget,
      );
      expect(find.text('Labial cereza'), findsOneWidget);
      expect(find.text('Cereza'), findsWidgets);
    });
  });
}
