import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';
import '../support/fakes_outfit_engine.dart';

List<Garment> _inventario() => <Garment>[
  prendaMotor(
    'top',
    categoria: 'blusas-tops',
    clima: 'templado',
    color: 'blanco',
    ocasiones: const <String>['universidad'],
  ),
  prendaMotor(
    'pantalon',
    categoria: 'pantalones',
    clima: 'templado',
    color: 'azul',
    ocasiones: const <String>['universidad'],
  ),
  // Repuestos: al dar de baja una prenda usada aún existe outfit completo.
  prendaMotor(
    'top-repuesto',
    categoria: 'blusas-tops',
    clima: 'templado',
    color: 'blanco',
    ocasiones: const <String>['universidad'],
  ),
  prendaMotor(
    'pantalon-repuesto',
    categoria: 'pantalones',
    clima: 'templado',
    color: 'azul',
    ocasiones: const <String>['universidad'],
  ),
  prendaMotor(
    'z-tenis',
    categoria: 'calzado',
    subcategoria: 'tenis',
    clima: 'templado',
    color: 'gris',
    ocasiones: const <String>['universidad'],
  ),
  prendaMotor(
    'z-botas',
    categoria: 'calzado',
    subcategoria: 'botas',
    clima: 'templado',
    color: 'cafe',
    ocasiones: const <String>['universidad'],
  ),
];

void main() {
  testWidgets(
    'aviso de inventario cambiado permite regenerar sin borrar la selección',
    (tester) async {
      final service = FakeOutfitGarmentService(_inventario());
      final wardrobe = WardrobeViewModel(garmentService: service, uid: 'u-1');
      await wardrobe.load();
      final contexto = OutfitContext(
        uid: 'u-1',
        fecha: DateTime(2026, 11, 22),
        ocasion: 'universidad',
        clima: 'templado',
        prendasElegibles: wardrobe.garments,
      );
      final vm = OutfitResultsViewModel(contexto: contexto, wardrobe: wardrobe);

      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: OutfitResultsScreen(
            argumentos: OutfitResultadosArgumentos(contexto: contexto),
            viewModel: vm,
            wardrobeViewModel: wardrobe,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(vm.estado, EstadoResultados.listo);
      expect(
        find.byKey(const ValueKey('aviso-inventario-cambio')),
        findsNothing,
      );

      final victima = vm.propuestas.first.roles.values.first;
      service.rows.removeWhere((prenda) => prenda.id == victima);
      await wardrobe.load();
      await tester.pumpAndSettle();

      expect(
        find.text('El inventario cambió. Genera nuevas opciones.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('regenerar-opciones')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('aviso-inventario-cambio')),
        findsNothing,
      );
      expect(vm.estado, EstadoResultados.listo);
      expect(vm.contexto.ocasion, 'universidad');
      expect(vm.contexto.clima, 'templado');
      expect(vm.contexto.fecha, DateTime(2026, 11, 22));
      expect(tester.takeException(), isNull);
    },
  );
}
