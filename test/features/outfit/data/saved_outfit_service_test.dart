import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';

/// Remote sin red: captura exactamente qué se envía a PostgREST.
class _RemoteCapturador implements SavedOutfitRemote {
  Object? fallo;
  String? uidInsert;
  Map<String, Object?>? payloadOutfit;
  String? outfitIdDeItems;
  List<Map<String, Object?>>? items;
  String? uidConsulta;
  String? idBorrado;
  String? uidBorrado;
  List<Map<String, dynamic>> filas = const <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> insertOutfit({
    required String uid,
    required String? fechaSeleccionada,
    required Map<String, Object?> criterios,
    required Map<String, Object?> sugerencias,
  }) async {
    uidInsert = uid;
    payloadOutfit = <String, Object?>{
      'user_id': uid,
      'fecha_seleccionada': fechaSeleccionada,
      'criterios': criterios,
      'sugerencias': sugerencias,
    };
    if (fallo != null) {
      throw fallo!;
    }
    return <String, dynamic>{'id': 'outfit-1'};
  }

  @override
  Future<void> insertItems({
    required String outfitId,
    required List<Map<String, Object?>> items,
  }) async {
    outfitIdDeItems = outfitId;
    this.items = items;
  }

  @override
  Future<List<Map<String, dynamic>>> selectMine(String uid) async {
    uidConsulta = uid;
    if (fallo != null) {
      throw fallo!;
    }
    return filas;
  }

  @override
  Future<void> deleteOutfit({required String id, required String uid}) async {
    idBorrado = id;
    uidBorrado = uid;
  }
}

void main() {
  final items = <ItemGuardado>[
    const ItemGuardado(garmentId: 'g-top', rol: 'superior'),
    const ItemGuardado(garmentId: 'g-pantalon', rol: 'inferior'),
    const ItemGuardado(garmentId: 'g-zapato', rol: 'calzado'),
  ];

  test(
    'save envía UID, criterios y ítems con FK real; sin fotos ni URLs',
    () async {
      final remote = _RemoteCapturador();
      final servicio = DefaultSavedOutfitService(remote: remote);

      await servicio.save(
        'u-1',
        fechaCivil: '2026-11-22',
        criterios: const <String, Object?>{'ocasion': 'universidad'},
        sugerencias: const <String, Object?>{'explicacion': 'Por clima'},
        items: items,
      );

      expect(remote.uidInsert, 'u-1');
      expect(remote.payloadOutfit!['fecha_seleccionada'], '2026-11-22');
      expect(remote.payloadOutfit!.keys, isNot(contains('photo_path')));
      expect(remote.payloadOutfit.toString(), isNot(contains('https://')));
      expect(remote.outfitIdDeItems, 'outfit-1');
      expect(remote.items, hasLength(3));
      expect(remote.items!.first.keys, <String>{
        'outfit_id',
        'garment_id',
        'rol',
        'posicion',
      });
      expect(remote.items!.first['outfit_id'], 'outfit-1');
      expect(remote.items!.first['garment_id'], 'g-top');
      expect(remote.items!.first['rol'], 'superior');
      expect(remote.items!.first['posicion'], 0);
      expect(remote.items.toString(), isNot(contains('photo')));
    },
  );

  test('save rechaza UID vacío y lista sin prendas', () async {
    final servicio = DefaultSavedOutfitService(remote: _RemoteCapturador());
    expect(
      () => servicio.save(
        '',
        fechaCivil: null,
        criterios: const <String, Object?>{},
        sugerencias: const <String, Object?>{},
        items: items,
      ),
      throwsA(
        isA<SavedOutfitServiceException>().having(
          (e) => e.message,
          'mensaje',
          contains('sesión'),
        ),
      ),
    );
    expect(
      () => servicio.save(
        'u-1',
        fechaCivil: null,
        criterios: const <String, Object?>{},
        sugerencias: const <String, Object?>{},
        items: const <ItemGuardado>[],
      ),
      throwsA(isA<SavedOutfitServiceException>()),
    );
  });

  test('listMine filtra por UID y parsea los ítems embebidos', () async {
    final remote = _RemoteCapturador()
      ..filas = <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'o-1',
          'user_id': 'u-1',
          'fecha_seleccionada': '2026-11-22',
          'criterios': <String, dynamic>{
            'ocasion': 'universidad',
            'clima': 'templado',
          },
          'sugerencias': <String, dynamic>{'explicacion': 'Texto'},
          'created_at': '2026-11-22T10:00:00Z',
          'saved_outfit_items': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'i-1',
              'garment_id': 'g-top',
              'rol': 'superior',
            },
          ],
        },
      ];
    final servicio = DefaultSavedOutfitService(remote: remote);

    final guardados = await servicio.listMine('u-1');

    expect(remote.uidConsulta, 'u-1');
    expect(guardados, hasLength(1));
    expect(guardados.single.id, 'o-1');
    expect(guardados.single.fechaSeleccionada, '2026-11-22');
    expect(guardados.single.ocasion, 'universidad');
    expect(guardados.single.items, hasLength(1));
    expect(guardados.single.items.single.garmentId, 'g-top');
    expect(guardados.single.items.single.etiquetaRol, 'Superior');
  });

  test('remove usa id y UID de sesión', () async {
    final remote = _RemoteCapturador();
    final servicio = DefaultSavedOutfitService(remote: remote);
    await servicio.remove('o-1', 'u-1');
    expect(remote.idBorrado, 'o-1');
    expect(remote.uidBorrado, 'u-1');
    expect(remote.uidBorrado, isNot('otra-cuenta'));
  });

  test('errores reales se normalizan con mensaje según la operación', () async {
    final remotoFallo = _RemoteCapturador()
      ..fallo = Exception('connection timeout');
    final servicio = DefaultSavedOutfitService(remote: remotoFallo);

    await expectLater(
      servicio.save(
        'u-1',
        fechaCivil: null,
        criterios: const <String, Object?>{},
        sugerencias: const <String, Object?>{},
        items: items,
      ),
      throwsA(
        isA<SavedOutfitServiceException>().having(
          (e) => e.message,
          'mensaje',
          contains('guardar el outfit'),
        ),
      ),
    );
    await expectLater(
      servicio.listMine('u-1'),
      throwsA(
        isA<SavedOutfitServiceException>().having(
          (e) => e.message,
          'mensaje',
          contains('cargar tus guardados'),
        ),
      ),
    );
  });
}
