import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/data/services/profile_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Decodificación de `text[]` y payload del servicio (TASK-005, Fase 5).
/// No se inicializa Supabase: se prueban las funciones puras y el puerto
/// inyectable con un falso, sin red ni secretos.
class _FakeProfileService implements ProfileService {
  _FakeProfileService(this.row);

  final ProfileRow row;
  final List<String> updatedIds = <String>[];

  @override
  Future<ProfileRow> fetchOwn(String userId) async => row;

  @override
  Future<void> updatePreferences(
    String userId, {
    required String? nombre,
    required List<String> estilos,
    required List<String> colores,
    required String? tono,
    int? repeticionUmbralDias,
  }) async {
    updatedIds.add(userId);
  }

  @override
  Future<int> fetchRepeticionUmbral(String userId) async => 7;
  @override
  Future<int?> fetchRepeticionUmbralPersistido(String userId) async =>
      await fetchRepeticionUmbral(userId);

  @override
  Future<bool> updateRepeticionUmbral(String userId, int dias) async => false;
}

/// SupabaseClient real con transporte simulado: sin red, sin secretos.
SupabaseClient _buildClient(
  Future<http.Response> Function(http.Request request) handler,
) {
  return SupabaseClient(
    'http://localhost:54321',
    'clave-publica-de-prueba',
    httpClient: MockClient(handler),
  );
}

void main() {
  group('ProfileRow: decodificación de preferencias', () {
    test('text[] como lista JSON se normaliza sin inventar valores', () {
      final value = ProfileRow.decodeTextArray(<dynamic>[
        'casual',
        'formal',
        '  ',
        42,
      ]);

      expect(value, <String>['casual', 'formal']);
    });

    test('literal text[] de Postgres también se decodifica', () {
      expect(
        ProfileRow.decodeTextArray('{negro,"medio-claro", azul}'),
        <String>['negro', 'medio-claro', 'azul'],
      );
    });

    test('nulo, vacío o tipo inesperado dan lista vacía', () {
      expect(ProfileRow.decodeTextArray(null), isEmpty);
      expect(ProfileRow.decodeTextArray('{}'), isEmpty);
      expect(ProfileRow.decodeTextArray(7), isEmpty);
    });

    test('fromMap lee las cuatro columnas y recorta texto', () {
      final row = ProfileRow.fromMap(<String, dynamic>{
        'nombre': '  Ana  ',
        'estilos_favoritos': <dynamic>['casual'],
        'colores_favoritos': <dynamic>['azul', 'negro'],
        'tono_piel': ' medio ',
      });

      expect(row.nombre, 'Ana');
      expect(row.estilos, <String>['casual']);
      expect(row.colores, <String>['azul', 'negro']);
      expect(row.tono, 'medio');
    });

    test('nombre y tono en blanco se convierten en nulo', () {
      final row = ProfileRow.fromMap(<String, dynamic>{
        'nombre': '   ',
        'tono_piel': '',
      });

      expect(row.nombre, isNull);
      expect(row.tono, isNull);
    });
  });

  group('ProfileRow.toUpdateMap: seguridad de columnas', () {
    test('envía solo nombre, estilos, colores y tono', () {
      final payload = ProfileRow.toUpdateMap(
        nombre: 'Ana',
        estilos: const <String>['casual'],
        colores: const <String>['azul'],
        tono: 'claro',
      );

      expect(payload.keys.toSet(), <String>{
        'nombre',
        'estilos_favoritos',
        'colores_favoritos',
        'tono_piel',
      });
      expect(payload.containsKey('estado'), isFalse);
      expect(payload.containsKey('id'), isFalse);
    });
  });

  group('SupabaseProfileService.updatePreferences: postgrest 2.x', () {
    test('UPDATE con 204 y cuerpo vacío NO lanza error falso', () async {
      late http.Request captured;
      final client = _buildClient((request) async {
        captured = request;
        return http.Response('', 204, request: request);
      });
      addTearDown(client.dispose);
      final service = SupabaseProfileService(client: client);

      await service.updatePreferences(
        'uid-propio',
        nombre: 'Ana',
        estilos: const <String>['casual'],
        colores: const <String>['azul'],
        tono: null,
      );

      expect(captured.method, 'PATCH');
      expect(captured.url.path, '/rest/v1/profiles');
      expect(captured.url.queryParameters['id'], 'eq.uid-propio');
    });

    test('PostgrestException se normaliza a ProfileServiceException', () async {
      final client = _buildClient((request) async {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': 'RLS violation',
            'code': '42501',
          }),
          400,
          request: request,
        );
      });
      addTearDown(client.dispose);
      final service = SupabaseProfileService(client: client);

      expect(
        service.updatePreferences(
          'uid-propio',
          nombre: 'Ana',
          estilos: const <String>[],
          colores: const <String>[],
          tono: null,
        ),
        throwsA(
          isA<ProfileServiceException>().having(
            (e) => e.message,
            'message',
            SupabaseProfileService.saveErrorMessage,
          ),
        ),
      );
    });
  });

  group('ProfileService: puerto inyectable', () {
    test('un falso puede servir y actualizar sin Supabase', () async {
      final service = _FakeProfileService(const ProfileRow(nombre: 'Ana'));

      final row = await service.fetchOwn('uid-propio');
      await service.updatePreferences(
        'uid-propio',
        nombre: 'Ana',
        estilos: const <String>[],
        colores: const <String>[],
        tono: null,
      );

      expect(row.nombre, 'Ana');
      expect(service.updatedIds, <String>['uid-propio']);
    });
  });
}
