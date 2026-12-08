// TASK-125-FE — El selector de ocasiones se retiró del formulario de prenda
// (el registro es una sola pantalla con foto, categoría y color). Esta prueba
// se ajusta para verificar lo que sigue importando: editar categoría/color no
// borra las ocasiones, el estilo ni el clima ya guardados de la prenda.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';
import 'package:stylemate/features/wardrobe/views/register_screen.dart';

const PreparedPhoto _foto = PreparedPhoto(
  localPath: '/tmp/f.jpg',
  storagePath: 'u/f.jpg',
  signedUrl: 'https://firma.invalid/f.jpg',
);

class _Service extends GarmentService {
  Map<String, dynamic>? campos;

  @override
  Future<List<Garment>> listMine(String uid) async => const <Garment>[];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();

  @override
  Future<Garment> updateGarment({
    required String uid,
    required String id,
    required Map<String, dynamic> campos,
  }) async {
    this.campos = campos;
    return Garment.fromMap(<String, dynamic>{
      'id': id,
      'photo_path': 'u/g.jpg',
      'categoria': campos['categoria'],
      'created_at': '2026-11-21T10:00:00Z',
    });
  }
}

Future<void> _pump(WidgetTester tester, RegisterViewModel vm) async {
  tester.view.physicalSize = const Size(1200, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    vm.dispose();
  });
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: RegisterScreen(viewModel: vm),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('TASK-125 — ocasiones fuera del formulario, datos conservados', () {
    testWidgets('el SELECTOR de ocasiones ya no se muestra', (tester) async {
      final vm = RegisterViewModel(
        garmentService: _Service(),
        uid: 'u',
        photo: _foto,
      );
      await _pump(tester, vm);

      expect(
        find.byKey(const ValueKey<String>('register-ocasiones')),
        findsNothing,
      );
      expect(find.text('Ocasiones compatibles'), findsNothing);
      // La categoría sigue siendo una elección manual con chips.
      expect(
        find.byKey(const ValueKey<String>('register-categoria')),
        findsOneWidget,
      );
    });

    testWidgets(
      'editar categoría y color conserva estilo, clima y ocasiones',
      (tester) async {
        final original = Garment.fromMap(<String, dynamic>{
          'id': 'g-1',
          'photo_path': 'u/g.jpg',
          'categoria': 'blusas-tops',
          'estilo': 'casual',
          'clima': 'templado',
          'ocasiones': <String>['diario'],
          'created_at': '2026-11-21T10:00:00Z',
        });
        final service = _Service();
        final vm = RegisterViewModel.forEdit(
          garmentService: service,
          uid: 'u',
          garment: original,
        );
        await _pump(tester, vm);

        final chip = find.text('Vestidos');
        await tester.ensureVisible(chip);
        await tester.tap(chip);
        await tester.pumpAndSettle();

        final guardar = find.byKey(const ValueKey<String>('register-guardar'));
        await tester.ensureVisible(guardar);
        await tester.pumpAndSettle();
        await tester.tap(guardar);
        await tester.pumpAndSettle();

        expect(service.campos?['categoria'], 'vestidos');
        expect(service.campos?['estilo'], 'casual');
        expect(service.campos?['clima'], 'templado');
        expect(service.campos?['ocasiones'], <String>['diario']);
        // La prenda original no se muta en memoria.
        expect(original.ocasiones, <String>['diario']);
      },
    );
  });
}
