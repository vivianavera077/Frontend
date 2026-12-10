import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';

void main() {
  http.Response json(Object body, {int status = 200}) => http.Response(
    jsonEncode(body),
    status,
    headers: <String, String>{'content-type': 'application/json'},
  );

  test('el adaptador envía JWT y nunca un user_id del cliente', () async {
    http.Request? capturado;
    final remote = HttpHistoryRemote(
      client: MockClient((request) async {
        capturado = request;
        return json(<String, dynamic>{
          'data': <dynamic>[
            <String, dynamic>{
              'id': 'o-1',
              'estado': 'guardado',
              'fechaCreacion': '2026-11-14',
            },
          ],
        });
      }),
      baseUrl: 'http://servidor.invalid',
      accessTokenProvider: () => 'jwt-falso-de-prueba',
    );

    final outfits = await DefaultHistoryService(remote: remote)
        .cargarHistorial();

    expect(outfits, hasLength(1));
    expect(capturado!.url.path, '/api/v1/history/outfits');
    expect(capturado!.headers['Authorization'], 'Bearer jwt-falso-de-prueba');
    expect(capturado!.body, isEmpty);
    expect(jsonEncode(capturado!.body), isNot(contains('userId')));
  });

  test('marcar como usado envía solicitudId, hoy y la fecha civil', () async {
    http.Request? capturado;
    final remote = HttpHistoryRemote(
      client: MockClient((request) async {
        capturado = request;
        return json(<String, dynamic>{
          'data': <String, dynamic>{
            'evento': <String, dynamic>{
              'id': 'e-1',
              'outfitId': 'o-1',
              'fechaUso': '2026-11-12',
            },
            'duplicado': false,
          },
        });
      }),
      baseUrl: 'http://servidor.invalid',
      accessTokenProvider: () => 'jwt-falso-de-prueba',
    );
    final resultado = await DefaultHistoryService(remote: remote)
        .marcarComoUsado(
          outfitId: 'o-1',
          fechaUso: '2026-11-12',
          solicitudId: 'solicitud-unica',
          hoy: '2026-11-14',
        );

    expect(resultado.duplicado, isFalse);
    expect(resultado.evento.id, 'e-1');
    expect(capturado!.method, 'POST');
    expect(capturado!.url.path, '/api/v1/history/usage');
    final cuerpo = jsonDecode(capturado!.body) as Map<String, dynamic>;
    expect(cuerpo['solicitudId'], 'solicitud-unica');
    expect(cuerpo['hoy'], '2026-11-14');
    expect(cuerpo['fechaUso'], '2026-11-12');
    expect(cuerpo.containsKey('userId'), isFalse);
  });

  test('rechaza fecha futura antes de tocar la red', () async {
    var peticiones = 0;
    final servicio = DefaultHistoryService(
      remote: HttpHistoryRemote(
        client: MockClient((request) async {
          peticiones++;
          return json(<String, dynamic>{});
        }),
        baseUrl: 'http://servidor.invalid',
        accessTokenProvider: () => 'jwt-falso-de-prueba',
      ),
    );
    expect(
      () => servicio.marcarComoUsado(
        outfitId: 'o-1',
        fechaUso: '2026-11-16',
        solicitudId: 's-1',
        hoy: '2026-11-14',
      ),
      throwsA(
        isA<HistoryServiceException>().having(
          (e) => e.message,
          'mensaje',
          HistoryMessages.fechaFutura,
        ),
      ),
    );
    expect(peticiones, 0);
  });

  test('duplicado se anuncia sin sumar otro evento', () async {
    final servicio = DefaultHistoryService(
      remote: HttpHistoryRemote(
        client: MockClient(
          (_) async => json(<String, dynamic>{
            'evento': <String, dynamic>{
              'id': 'e-1',
              'outfitId': 'o-1',
              'fechaUso': '2026-11-12',
            },
            'duplicado': true,
          }),
        ),
        baseUrl: 'http://servidor.invalid',
        accessTokenProvider: () => 'jwt-falso-de-prueba',
      ),
    );
    final resultado = await servicio.marcarComoUsado(
      outfitId: 'o-1',
      fechaUso: '2026-11-12',
      solicitudId: 's-1',
      hoy: '2026-11-14',
    );
    expect(resultado.duplicado, isTrue);
    expect(HistoryMessages.duplicado, contains('ya tiene un uso'));
  });

  test('umbral ausente en la respuesta degrada a 7', () async {
    final info = RepeticionInfo.fromJson(<String, dynamic>{
      'data': <String, dynamic>{'avisar': true, 'ultimoUso': '2026-11-10'},
    });
    expect(info.avisar, isTrue);
    expect(info.umbralDias, 7);
    expect(info.ultimoUsoLegible, '10 de noviembre de 2026');
  });

  test(
    'un error HTTP se convierte en mensaje seguro sin código ni ruta',
    () async {
      final servicio = DefaultHistoryService(
        remote: HttpHistoryRemote(
          client: MockClient(
            (_) async => json(<String, dynamic>{}, status: 500),
          ),
          baseUrl: 'http://servidor.invalid',
          accessTokenProvider: () => 'jwt-falso-de-prueba',
        ),
      );
      try {
        await servicio.cargarHistorial();
        fail('Debía lanzar');
      } on HistoryServiceException catch (error) {
        expect(error.message, HistoryMessages.servidorNoDisponible);
        expect(error.message, isNot(contains('500')));
        expect(error.message, isNot(contains('servidor.invalid')));
      }
    },
  );

  test('PLAN_ANTES_DEL_LIMITE conserva el mensaje seguro del backend', () async {
    const mensaje =
        'No puedes planificar este outfit tan pronto: se usó recientemente. '
        'Elige una fecha igual o posterior al 2026-11-27 (plazo de repetición '
        'de 7 días).';
    final servicio = DefaultHistoryService(
      remote: HttpHistoryRemote(
        client: MockClient(
          (_) async => json(<String, dynamic>{
            'error': <String, dynamic>{
              'code': 'PLAN_ANTES_DEL_LIMITE',
              'message': mensaje,
              'detalleInterno': 'no debe mostrarse',
            },
          }, status: 409),
        ),
        baseUrl: 'http://servidor.invalid',
        accessTokenProvider: () => 'jwt-falso-de-prueba',
      ),
    );
    try {
      await servicio.crearPlan(
        outfitId: 'o-1',
        fecha: '2026-11-26',
        hoy: '2026-11-21',
      );
      fail('Debía lanzar');
    } on HistoryServiceException catch (error) {
      expect(error.code, 'PLAN_ANTES_DEL_LIMITE');
      expect(error.message, mensaje);
      expect(error.message, contains('2026-11-27'));
      expect(error.message, isNot(contains('detalleInterno')));
      expect(error.message, isNot(contains('409')));
      expect(error.message, isNot(contains('servidor.invalid')));
    }
  });

  test('otros códigos de error conservan el mensaje genérico', () async {
    final servicio = DefaultHistoryService(
      remote: HttpHistoryRemote(
        client: MockClient(
          (_) async => json(<String, dynamic>{
            'error': <String, dynamic>{
              'code': 'OTRO_CODIGO',
              'message': 'texto que no debe mostrarse',
            },
          }, status: 409),
        ),
        baseUrl: 'http://servidor.invalid',
        accessTokenProvider: () => 'jwt-falso-de-prueba',
      ),
    );
    expect(
      () => servicio.crearPlan(
        outfitId: 'o-1',
        fecha: '2026-11-26',
        hoy: '2026-11-21',
      ),
      throwsA(
        isA<HistoryServiceException>()
            .having((e) => e.message, 'mensaje', HistoryMessages.generic)
            .having((e) => e.code, 'código', isNull),
      ),
    );
  });

  test('sin token no se envía nada y se pide iniciar sesión', () async {
    var peticiones = 0;
    final servicio = DefaultHistoryService(
      remote: HttpHistoryRemote(
        client: MockClient((_) async {
          peticiones++;
          return json(<String, dynamic>{});
        }),
        baseUrl: 'http://servidor.invalid',
        accessTokenProvider: () => null,
      ),
    );
    expect(
      () => servicio.cargarHistorial(),
      throwsA(
        isA<HistoryServiceException>().having(
          (e) => e.message,
          'mensaje',
          HistoryMessages.noSession,
        ),
      ),
    );
    expect(peticiones, 0);
  });
}
