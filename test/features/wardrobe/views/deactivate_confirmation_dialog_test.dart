import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/deactivate_view_model.dart';
import 'package:stylemate/features/wardrobe/views/deactivate_confirmation_dialog.dart';

class _DeactivateService extends GarmentService {
  _DeactivateService({this.fail = false});

  final bool fail;
  int calls = 0;
  String? lastUid;
  String? lastId;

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
    calls++;
    lastUid = uid;
    lastId = id;
    if (fail) {
      throw const GarmentServiceException(WardrobeMessages.deactivateError);
    }
    return Garment.fromMap(<String, dynamic>{
      'id': id,
      'photo_path': 'uid-1/g.jpg',
      'categoria': 'faldas',
      'activa': campos['activa'] ?? true,
      'created_at': '2026-11-21T10:00:00Z',
    });
  }
}

Garment _garment() => Garment.fromMap(<String, dynamic>{
  'id': 'g-1',
  'photo_path': 'uid-1/g.jpg',
  'categoria': 'faldas',
  'created_at': '2026-11-21T10:00:00Z',
});

Future<Completer<bool?>> _pumpDialog(
  WidgetTester tester,
  DeactivateViewModel vm,
) async {
  final result = Completer<bool?>();
  tester.view.physicalSize = const Size(1200, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: Scaffold(
        body: Center(
          child: Builder(
            builder: (context) => TextButton(
              key: const ValueKey<String>('open'),
              onPressed: () async {
                final value = await showDialog<bool>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => DeactivateConfirmationDialog(viewModel: vm),
                );
                if (!result.isCompleted) {
                  result.complete(value);
                }
              },
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey<String>('open')));
  await tester.pumpAndSettle();
  return result;
}

void main() {
  group('P17 — Confirmar baja (RF-211)', () {
    testWidgets('muestra consecuencias y el foco inicial está en Cancelar', (
      tester,
    ) async {
      final vm = DeactivateViewModel(
        garmentService: _DeactivateService(),
        uid: 'uid-sesion',
        garment: _garment(),
      );
      await _pumpDialog(tester, vm);

      expect(
        find.byKey(const ValueKey<String>('deactivate-dialog')),
        findsOneWidget,
      );
      expect(find.text('¿Dar de baja esta prenda?'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('deactivate-consequences')),
        findsOneWidget,
      );
      expect(find.textContaining('referencias históricas'), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(
              find.byKey(const ValueKey<String>('deactivate-cancel')),
            )
            .autofocus,
        isTrue,
      );
    });

    testWidgets('Cancelar no escribe y devuelve false', (tester) async {
      final service = _DeactivateService();
      final vm = DeactivateViewModel(
        garmentService: service,
        uid: 'uid-sesion',
        garment: _garment(),
      );
      final result = await _pumpDialog(tester, vm);
      await tester.tap(find.byKey(const ValueKey<String>('deactivate-cancel')));
      await tester.pumpAndSettle();

      expect(await result.future, isFalse);
      expect(service.calls, 0);
    });

    testWidgets('Confirmar baja con uid de sesión y muestra éxito', (
      tester,
    ) async {
      final service = _DeactivateService();
      final vm = DeactivateViewModel(
        garmentService: service,
        uid: 'uid-sesion',
        garment: _garment(),
      );
      final result = await _pumpDialog(tester, vm);
      await tester.tap(
        find.byKey(const ValueKey<String>('deactivate-confirm')),
      );
      await tester.pumpAndSettle();

      expect(service.calls, 1);
      expect(service.lastUid, 'uid-sesion');
      expect(service.lastId, 'g-1');
      expect(
        find.byKey(const ValueKey<String>('deactivate-success')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('deactivate-return')));
      await tester.pumpAndSettle();
      expect(await result.future, isTrue);
    });

    testWidgets('fallo ofrece reintentar sin cerrar el diálogo', (
      tester,
    ) async {
      final vm = DeactivateViewModel(
        garmentService: _DeactivateService(fail: true),
        uid: 'uid-sesion',
        garment: _garment(),
      );
      await _pumpDialog(tester, vm);
      await tester.tap(
        find.byKey(const ValueKey<String>('deactivate-confirm')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('deactivate-error')),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextButton, 'Reintentar'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('deactivate-dialog')),
        findsOneWidget,
      );
    });
  });
}
