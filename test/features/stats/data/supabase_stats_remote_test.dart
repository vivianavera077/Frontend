import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/features/stats/data/supabase_stats_remote.dart';
import 'package:stylemate/features/stats/models/stats_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// SupabaseClient real con transporte simulado: sin red, sin secretos.
SupabaseClient _cliente(
  Future<http.Response> Function(http.Request request) handler,
) => SupabaseClient(
  'http://localhost:54321',
  'clave-publica-de-prueba',
  httpClient: MockClient(handler),
);

http.Response _json(Object body, http.Request request) => http.Response(
  jsonEncode(body),
  200,
  request: request,
  headers: <String, String>{'content-type': 'application/json'},
);

/// Consulta el adaptador con listas simuladas (sin red real) y devuelve la
/// respuesta cruda tal como la produce `SupabaseStatsRemote`.
Future<Object?> _cargarCrudo({
  required String desde,
  required String hasta,
  List<Map<String, dynamic>> eventos = const <Map<String, dynamic>>[],
  List<Map<String, dynamic>> planes = const <Map<String, dynamic>>[],
  bool planesFallan = false,
}) async {
  final cliente = _cliente((request) async {
    final path = request.url.path;
    if (path.endsWith('/outfit_usage_events')) {
      return _json(eventos, request);
    }
    if (path.endsWith('/outfit_plans')) {
      return planesFallan
          ? http.Response('fallo simulado', 500, request: request)
          : _json(planes, request);
    }
    return _json(<Map<String, dynamic>>[], request);
  });
  addTearDown(cliente.dispose);
  return SupabaseStatsRemote(client: cliente)
      .fetchStats(desde: desde, hasta: hasta, hoy: hasta);
}

void main() {
  test(
    'TASK-154: «Prendas actuales» solo cuenta las vigentes de Mi armario',
    () async {
      // Mezcla deliberada: vigentes, una eliminada (baja lógica) y una
      // inactiva. Todas siguen existiendo como fila y conservan sus usos.
      final prendas = <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'g-vigente-1',
          'categoria': 'blusas-tops',
          'color': 'azul',
          'color_dominante': null,
          'nombre_etiqueta': 'Blusa',
          'subcategoria': 'camisetas',
          'activa': true,
        },
        <String, dynamic>{
          'id': 'g-vigente-2',
          'categoria': 'pantalones',
          'color': 'negro',
          'color_dominante': null,
          'nombre_etiqueta': 'Pantalón',
          'subcategoria': 'largo',
          'activa': true,
        },
        <String, dynamic>{
          'id': 'g-eliminada',
          'categoria': 'vestidos',
          'color': 'rojo',
          'color_dominante': null,
          'nombre_etiqueta': 'Vestido',
          'subcategoria': 'corto',
          'activa': false,
        },
        <String, dynamic>{
          'id': 'g-inactiva',
          'categoria': 'calzado',
          'color': 'blanco',
          'color_dominante': null,
          'nombre_etiqueta': 'Zapatos',
          'subcategoria': 'deportivo',
          'activa': false,
        },
        // Activa aunque no esté disponible: Mi armario también la muestra.
        <String, dynamic>{
          'id': 'g-vigente-3',
          'categoria': 'accesorios',
          'color': 'beige',
          'color_dominante': null,
          'nombre_etiqueta': 'Cartera',
          'subcategoria': 'carteras',
          'activa': true,
        },
      ];

      final cliente = _cliente((request) async {
        final path = request.url.path;
        if (path.endsWith('/outfit_usage_events')) {
          return _json(<Map<String, dynamic>>[
            <String, dynamic>{
              'outfit_id': 'o-1',
              'garment_ids': <String>['g-vigente-1', 'g-eliminada'],
            },
          ], request);
        }
        if (path.endsWith('/garments')) {
          return _json(prendas, request);
        }
        if (path.endsWith('/saved_outfits')) {
          return _json(<Map<String, dynamic>>[], request);
        }
        if (path.endsWith('/saved_outfit_items')) {
          return _json(<Map<String, dynamic>>[], request);
        }
        return _json(<Map<String, dynamic>>[], request);
      });
      addTearDown(cliente.dispose);

      final crudo = await SupabaseStatsRemote(
        client: cliente,
      ).fetchStats(desde: '2026-11-01', hasta: '2026-11-28', hoy: '2026-11-28');
      final stats = StatsSnapshot.fromJson(crudo);

      expect(stats.totales.prendasActuales, 3);
      // La baja lógica no borra el uso histórico: la métrica sigue contándolo.
      expect(stats.totales.eventosUso, 1);
      expect(
        stats.usosPorPrenda.map((prenda) => prenda.garmentId),
        containsAll(<String>['g-vigente-1', 'g-eliminada']),
      );
      // «Menos usadas» ya excluía las prendas de baja; no se altera.
      expect(
        stats.menosUsadas.map((prenda) => prenda.garmentId),
        isNot(contains('g-eliminada')),
      );
    },
  );

  test('TASK-186: días sin datos quedan en ceros explícitos', () async {
    final crudo = await _cargarCrudo(desde: '2026-11-01', hasta: '2026-11-03');
    final stats = StatsSnapshot.fromJson(crudo);

    expect(stats.serieDiaria.map((punto) => punto.fecha), <String>[
      '2026-11-01',
      '2026-11-02',
      '2026-11-03',
    ]);
    expect(stats.serieDiaria.every((punto) => punto.usos == 0), isTrue);
    expect(stats.serieDiaria.every((punto) => punto.planificados == 0), isTrue);
    // La serie también viaja dentro del mapa `periodo` de la respuesta.
    final periodo = (crudo as Map)['periodo'] as Map;
    expect(periodo['serieDiaria'] as List, hasLength(3));
  });

  test('TASK-186: evento y plan el mismo día no se suman (RN-11)', () async {
    final stats = StatsSnapshot.fromJson(
      await _cargarCrudo(
        desde: '2026-11-01',
        hasta: '2026-11-03',
        eventos: <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'e-1',
            'outfit_id': 'o-1',
            'garment_ids': <String>['g-1'],
            'fecha_uso': '2026-11-02',
          },
        ],
        planes: <Map<String, dynamic>>[
          <String, dynamic>{'fecha': '2026-11-02'},
        ],
      ),
    );

    final dia = stats.serieDiaria[1];
    expect(dia.fecha, '2026-11-02');
    expect(dia.usos, 1);
    expect(dia.planificados, 1);
    expect(stats.serieDiaria.first.usos, 0);
    expect(stats.serieDiaria.first.planificados, 0);
  });

  test('TASK-186: un evento repetido por id cuenta una sola vez', () async {
    Map<String, dynamic> evento(String id) => <String, dynamic>{
      'id': id,
      'outfit_id': 'o-1',
      'garment_ids': <String>['g-1'],
      'fecha_uso': '2026-11-02',
    };

    final stats = StatsSnapshot.fromJson(
      await _cargarCrudo(
        desde: '2026-11-01',
        hasta: '2026-11-03',
        eventos: <Map<String, dynamic>>[
          evento('e-1'),
          evento('e-1'),
          evento('e-2'),
        ],
      ),
    );

    expect(stats.serieDiaria[1].usos, 2);
  });

  test('TASK-186: un rango largo se entrega completo, sin recorte', () async {
    final stats = StatsSnapshot.fromJson(
      await _cargarCrudo(desde: '2026-01-01', hasta: '2026-12-31'),
    );

    expect(stats.serieDiaria, hasLength(365));
    expect(stats.serieDiaria.first.fecha, '2026-01-01');
    expect(stats.serieDiaria.last.fecha, '2026-12-31');
  });

  test(
    'TASK-186: si falla la consulta de planes, planificados queda en cero',
    () async {
      final stats = StatsSnapshot.fromJson(
        await _cargarCrudo(
          desde: '2026-11-01',
          hasta: '2026-11-03',
          planesFallan: true,
          eventos: <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'e-1',
              'outfit_id': 'o-1',
              'garment_ids': <String>['g-1'],
              'fecha_uso': '2026-11-02',
            },
          ],
        ),
      );

      expect(stats.serieDiaria, hasLength(3));
      expect(stats.serieDiaria[1].usos, 1);
      expect(
        stats.serieDiaria.every((punto) => punto.planificados == 0),
        isTrue,
      );
    },
  );
}
