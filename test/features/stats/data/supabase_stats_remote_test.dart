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
}
