import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/models/maquillaje.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';
import 'package:stylemate/features/outfit/view_models/saved_outfits_view_model.dart';
import 'package:stylemate/features/outfit/views/saved_outfits_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fake_saved_outfit_service.dart';
import '../support/fakes_outfit_engine.dart';

final Maquillaje _maquillaje = Maquillaje(
  look: const LookMaquillaje(
    id: 'elegante',
    nombre: 'Elegante',
    explicacion: 'Evento formal con colores sobrios del outfit.',
  ),
  labiales: const <MuestraLabial>[
    MuestraLabial(nombre: 'Vino', color: '#7B2D3A'),
  ],
  sombras: const <MuestraSombra>[
    MuestraSombra(nombre: 'Marrón', color: '#8B6B52'),
  ],
  consejo: 'Consejo guardado del evento formal.',
  general: false,
  reglasVersion: 1,
);

OutfitContext _contexto({bool incluir = true}) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  ocasion: 'evento_formal',
  clima: 'templado',
  prendasElegibles: const <Garment>[],
  incluirMaquillaje: incluir,
);

SavedOutfit _guardado(Map<String, Object?> sugerencias) => SavedOutfit(
  id: 'o-1',
  fechaSeleccionada: '2026-11-22',
  criterios: const <String, Object?>{
    'ocasion': 'evento_formal',
    'incluirMaquillaje': true,
  },
  sugerencias: sugerencias,
  createdAt: DateTime(2026),
  items: const <ItemGuardado>[
    ItemGuardado(id: 'i-1', garmentId: 'g-top', rol: 'superior'),
    ItemGuardado(id: 'i-2', garmentId: 'g-pantalon', rol: 'inferior'),
  ],
);

Widget _app(SavedOutfitsViewModel vm) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: SavedOutfitsScreen(
    uid: 'u-1',
    viewModel: vm,
    inventario: <String, Garment>{
      'g-top': prendaMotor('g-top', categoria: 'blusas-tops'),
      'g-pantalon': prendaMotor('g-pantalon', categoria: 'pantalones'),
    },
  ),
);

void main() {
  group('TASK-051 — RF-507: guardado y P20', () {
    test('guarda la instantánea y el criterio incluirMaquillaje', () async {
      final servicio = FakeSavedOutfitService();
      final control = OutfitSaveController(service: servicio, uid: 'u-1');
      final propuesta = propuestaDePrueba().copyWith(maquillaje: _maquillaje);

      await control.guardar(propuesta: propuesta, contexto: _contexto());

      expect(servicio.criteriosGuardados!['incluirMaquillaje'], isTrue);
      expect(
        servicio.sugerenciasGuardadas!['maquillaje'],
        _maquillaje.toJson(),
      );
      expect(
        servicio.sugerenciasGuardadas!['consejoMaquillaje'],
        'Consejo guardado del evento formal.',
      );
      // Sin columnas nuevas: solo claves dentro de los jsonb existentes.
      expect(servicio.sugerenciasGuardadas!.keys, contains('explicacion'));
    });

    test('sin maquillaje no escribe la clave y guarda igual', () async {
      final servicio = FakeSavedOutfitService();
      final control = OutfitSaveController(service: servicio, uid: 'u-1');
      await control.guardar(
        propuesta: propuestaDePrueba(),
        contexto: _contexto(incluir: false),
      );

      expect(servicio.saveCalls, 1);
      expect(servicio.criteriosGuardados!['incluirMaquillaje'], isFalse);
      expect(servicio.sugerenciasGuardadas!.containsKey('maquillaje'), isFalse);
      expect(servicio.sugerenciasGuardadas!['consejoMaquillaje'], isNotEmpty);
    });

    test('SavedOutfit recupera el maquillaje histórico sin recalcularlo', () {
      final guardado = _guardado(<String, Object?>{
        'maquillaje': _maquillaje.toJson(),
      });
      expect(guardado.maquillaje, _maquillaje);
      expect(guardado.incluirMaquillaje, isTrue);
      expect(
        _guardado(const <String, Object?>{}).maquillaje,
        isNull,
        reason: 'filas antiguas siguen funcionando',
      );
    });

    testWidgets('P20 muestra la instantánea guardada (snapshot)', (
      tester,
    ) async {
      final vm = SavedOutfitsViewModel(
        service: FakeSavedOutfitService(
          filas: <SavedOutfit>[
            _guardado(<String, Object?>{'maquillaje': _maquillaje.toJson()}),
          ],
        ),
        uid: 'u-1',
      );
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('seccion-maquillaje')), findsOneWidget);
      expect(find.text('Elegante'), findsWidgets);
      expect(
        find.text('Evento formal con colores sobrios del outfit.'),
        findsOneWidget,
      );
      expect(find.text('Vino'), findsOneWidget);
      expect(find.text('Marrón'), findsOneWidget);
      expect(find.text('Consejo guardado del evento formal.'), findsOneWidget);
      expect(find.text('Recomendación general'), findsNothing);
    });

    testWidgets('P20 sin maquillaje no añade la sección', (tester) async {
      final vm = SavedOutfitsViewModel(
        service: FakeSavedOutfitService(
          filas: <SavedOutfit>[_guardado(const <String, Object?>{})],
        ),
        uid: 'u-1',
      );
      await tester.pumpWidget(_app(vm));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('seccion-maquillaje')), findsNothing);
      expect(find.text('Outfit del 2026-11-22'), findsOneWidget);
    });
  });
}
