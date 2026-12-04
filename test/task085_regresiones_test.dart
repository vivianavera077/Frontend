import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/history/data/supabase_history_remote.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/subcategoria_catalog.dart';

/// Puerto mínimo para comprobar el TTL y la renovación sin Supabase ni red.
class _RemoteSoloFirmas extends GarmentRemote {
  final List<int> ttls = <int>[];
  bool fallarFirma = false;

  @override
  Future<List<Map<String, dynamic>>> selectMine(String uid) async =>
      const <Map<String, dynamic>>[];

  @override
  Future<String> uploadFile({
    required String path,
    required String filePath,
    required String contentType,
  }) async => path;

  @override
  Future<String> signedUrl(String path, int expiresInSeconds) async {
    ttls.add(expiresInSeconds);
    if (fallarFirma) {
      throw StateError('Storage sin objeto');
    }
    return 'https://firmado.test/$path?expires=$expiresInSeconds';
  }
}

void main() {
  group('TASK-085 — RF-204/210: columnas reales de garments', () {
    test(
      'el INSERT conserva estilo con IDs separados por coma, nunca estilos',
      () {
        final payload = buildGarmentInsertPayload(
          uid: 'u-1',
          photoPath: 'u-1/foto.jpg',
          categoria: 'blusas-tops',
          estilo: 'casual, formal',
        );

        expect(payload['estilo'], 'casual, formal');
        expect(payload.containsKey('estilos'), isFalse);
        expect(payload['user_id'], 'u-1');
        expect(payload['photo_path'], 'u-1/foto.jpg');
      },
    );

    test('un UPDATE de metadatos tampoco introduce la columna inexistente', () {
      final campos = <String, dynamic>{'estilo': 'casual, formal'};
      final payload = buildGarmentUpdatePayload(campos);
      expect(payload.containsKey('estilos'), isFalse);
      expect(payload['estilo'], 'casual, formal');
      expect(payload.containsKey('updated_at'), isTrue);
    });
  });

  group('TASK-085 — RF-202: URLs firmadas', () {
    test(
      'el TTL por defecto es una hora y refrescarFotos lo regenera',
      () async {
        final remote = _RemoteSoloFirmas();
        final servicio = DefaultGarmentService(remote: remote);
        final prenda = Garment(
          id: 'g-1',
          photoPath: 'u-1/g-1.jpg',
          categoria: 'blusas-tops',
          createdAt: DateTime(2026, 11, 30),
          photoUrl: 'https://caducada.test/g-1',
        );

        final frescas = await servicio.refreshPhotoUrls(
          uid: 'u-1',
          garments: <Garment>[prenda],
        );

        expect(remote.ttls, <int>[3600]);
        expect(frescas.single.photoUrl, contains('expires=3600'));
        // La prenda original no se muta: la vista recibe una copia inmutable.
        expect(prenda.photoUrl, 'https://caducada.test/g-1');
      },
    );

    test(
      'una firma fallida conserva la URL previa sin perder la prenda',
      () async {
        final remote = _RemoteSoloFirmas()..fallarFirma = true;
        final servicio = DefaultGarmentService(remote: remote);
        final prenda = Garment(
          id: 'g-2',
          photoPath: 'u-1/g-2.jpg',
          categoria: 'pantalones',
          createdAt: DateTime(2026, 11, 30),
          photoUrl: 'https://vigente.test/g-2',
        );

        final frescas = await servicio.refreshPhotoUrls(
          uid: 'u-1',
          garments: <Garment>[prenda],
        );

        expect(remote.ttls, <int>[3600]);
        expect(frescas.single.id, 'g-2');
        expect(frescas.single.photoUrl, 'https://vigente.test/g-2');
      },
    );
  });

  group('TASK-085 — RF-601: fecha real y texto natural', () {
    test('created_at se reconoce como fechaCreacion', () {
      expect(
        fechaCreacionDeFila(<String, dynamic>{
          'created_at': '2026-11-30T10:00:00.000Z',
        }),
        '2026-11-30T10:00:00.000Z',
      );
      expect(
        fechaCreacionDeFila(<String, dynamic>{'createdAt': '2026-11-29'}),
        '2026-11-29',
      );
      expect(fechaCreacionDeFila(<String, dynamic>{}), isEmpty);
    });

    test('la fecha legible es natural; sin fecha se marca como ausente', () {
      final conFecha = ResumenOutfitHistorial.fromJson(<String, dynamic>{
        'id': 'o-1',
        'fechaCreacion': '2026-11-30',
      });
      expect(conFecha.tieneFechaCreacion, isTrue);
      expect(conFecha.fechaCreacionLegible, '30 de noviembre de 2026');

      final sinFecha = ResumenOutfitHistorial.fromJson(<String, dynamic>{
        'id': 'o-2',
      });
      expect(sinFecha.tieneFechaCreacion, isFalse);
      expect(sinFecha.fechaCreacionLegible, 'fecha no disponible');
    });
  });

  group('TASK-085 — etiquetas legibles', () {
    test('otro_patron se muestra como «Otro estampado»', () {
      expect(
        SubcategoriaCatalog.etiqueta(SubcategoriaCatalog.otroPatron),
        'Otro estampado',
      );
    });
  });
}
