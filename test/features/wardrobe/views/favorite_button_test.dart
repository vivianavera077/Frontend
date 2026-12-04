import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/views/favorite_button.dart';

class _FavoriteService extends GarmentService {
  _FavoriteService({this.fail = false, this.gate});

  final bool fail;
  final Completer<void>? gate;
  int calls = 0;
  String? lastUid;
  String? lastId;
  bool? lastValor;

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
    lastValor = campos['es_favorita'] as bool?;
    if (gate != null) {
      await gate!.future;
    }
    if (fail) {
      throw const GarmentServiceException(WardrobeMessages.favoriteError);
    }
    return Garment.fromMap(<String, dynamic>{
      'id': id,
      'photo_path': 'uid-1/g.jpg',
      'categoria': 'faldas',
      'es_favorita': campos['es_favorita'] ?? false,
      'created_at': '2026-11-21T10:00:00Z',
    });
  }
}

Garment _garment({bool favorite = false}) => Garment.fromMap(<String, dynamic>{
  'id': 'g-1',
  'photo_path': 'uid-1/g.jpg',
  'categoria': 'faldas',
  'es_favorita': favorite,
  'created_at': '2026-11-21T10:00:00Z',
});

Future<void> _pumpHeart(
  WidgetTester tester,
  _FavoriteService service, {
  bool favorite = false,
  Garment Function(Garment)? onUpdated,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: Scaffold(
        body: Center(
          child: FavoriteButton(
            garmentService: service,
            uid: 'uid-sesion',
            garment: _garment(favorite: favorite),
            onUpdated: onUpdated,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Corazón de favorita (RF-212, P11/P15)', () {
    testWidgets('muestra favorite_border y al pulsar escribe con el uid', (
      tester,
    ) async {
      final service = _FavoriteService();
      await _pumpHeart(tester, service);

      expect(find.byIcon(flutter.Icons.favorite_border), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('favorite-toggle')));
      await tester.pumpAndSettle();

      expect(service.calls, 1);
      expect(service.lastUid, 'uid-sesion');
      expect(service.lastId, 'g-1');
      expect(service.lastValor, isTrue);
      expect(find.byIcon(flutter.Icons.favorite), findsOneWidget);
    });

    testWidgets('desactiva el botón durante la petición (sin doble toggle)', (
      tester,
    ) async {
      final service = _FavoriteService(gate: Completer<void>());
      await _pumpHeart(tester, service, favorite: true);

      await tester.tap(find.byKey(const ValueKey<String>('favorite-toggle')));
      await tester.pump();
      final button = tester.widget<IconButton>(
        find.byKey(const ValueKey<String>('favorite-toggle')),
      );
      expect(button.onPressed, isNull);
      expect(
        find.byWidgetPredicate((w) => w is CircularProgressIndicator),
        findsOneWidget,
      );
      service.gate!.complete();
      await tester.pumpAndSettle();
      expect(service.calls, 1);
    });

    testWidgets('fallo revierte el estado y avisa con SnackBar', (
      tester,
    ) async {
      final service = _FavoriteService(fail: true);
      await _pumpHeart(tester, service);

      await tester.tap(find.byKey(const ValueKey<String>('favorite-toggle')));
      await tester.pumpAndSettle();

      expect(find.byIcon(flutter.Icons.favorite_border), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('favorite-error')),
        findsOneWidget,
      );
      expect(find.text(WardrobeMessages.favoriteError), findsOneWidget);
    });

    testWidgets('notifica la prenda actualizada al contenedor', (tester) async {
      Garment? updated;
      final service = _FavoriteService();
      await _pumpHeart(tester, service, onUpdated: (g) => updated = g);
      await tester.tap(find.byKey(const ValueKey<String>('favorite-toggle')));
      await tester.pumpAndSettle();
      expect(updated, isNotNull);
      expect(updated!.esFavorita, isTrue);
    });
  });
}
