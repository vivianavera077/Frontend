import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';

import '../support/fake_garment_service.dart';

void main() {
  test('normaliza tildes, comas y guiones bajos sin reescribir metadatos', () {
    final prenda = prendaDePrueba(
      'a',
      ocasiones: const <String>['Evento Formal, Cita'],
      clima: 'Cálido, Frío',
    );
    final contexto = OutfitContext(
      uid: 'u-1',
      ocasion: 'evento_formal',
      clima: 'frio',
      prendasElegibles: [prenda],
    );

    // La normalización ocurre solo en memoria: la prenda sigue intacta.
    expect(prenda.ocasiones, <String>['Evento Formal, Cita']);
    expect(prenda.clima, 'Cálido, Frío');
    expect(MetadataMatcher.normalizar('ÉVENTO_FORMAL'), 'evento formal');
    expect(contexto.elegibilidadDe('a')!.coincideConContexto, isTrue);
  });

  test('TASK-028: lluvioso coincide con el metadato lluvia en generación', () {
    final prenda = prendaDePrueba('b', clima: 'Lluvia');
    final contexto = OutfitContext(
      uid: 'u-1',
      ocasion: 'trabajo',
      clima: 'lluvioso',
      prendasElegibles: [prenda],
    );

    expect(contexto.elegibilidadDe('b')!.clima, isTrue);
    // La equivalencia es solo de lectura: el metadato no se reescribe.
    expect(prenda.clima, 'Lluvia');
    // La normalización global sigue sin inventar equivalencias.
    expect(MetadataMatcher.normalizar('LLUVIOSO'), 'lluvioso');
    expect(MetadataMatcher.tokens('Lluvia'), <String>{'lluvia'});
  });

  test('TASK-028: las ocasiones siguen siendo estrictas, sin alias', () {
    for (final ocasionId in <String>[
      'universidad',
      'cita',
      'evento_formal',
      'salida_casual',
    ]) {
      final prenda = prendaDePrueba(
        'oc-$ocasionId',
        ocasiones: const <String>['diario'],
      );
      final contexto = OutfitContext(
        uid: 'u-1',
        ocasion: ocasionId,
        clima: 'templado',
        prendasElegibles: [prenda],
      );

      expect(
        MetadataMatcher.coincideOcasion(prenda, ocasionId),
        isFalse,
        reason: ocasionId,
      );
      expect(contexto.elegibilidadDe(prenda.id)!.ocasion, isFalse);
    }
  });

  test('TASK-028: las ocasiones con metadato equivalente sí coinciden', () {
    final prenda = prendaDePrueba(
      'oc-ok',
      ocasiones: const <String>['trabajo'],
    );
    expect(MetadataMatcher.coincideOcasion(prenda, 'trabajo'), isTrue);
  });

  test('fecha se conserva tal cual y el payload usa fecha civil local', () {
    final fecha = DateTime(2026, 11, 22, 23, 30);
    final elegible = prendaDePrueba('c');
    final contexto = OutfitContext(
      uid: 'u-1',
      fecha: fecha,
      ocasion: 'cita',
      clima: 'templado',
      prendasElegibles: [elegible],
    );

    expect(contexto.fecha, same(fecha));
    expect(contexto.fechaCivil, '2026-11-22');
    expect(
      contexto.prendasElegibles.map((prenda) => prenda.id).toList(),
      <String>['c'],
    );

    final payload = contexto.toPayload();
    // TASK-046: el UID pertenece a la sesión; no se replica en el payload.
    expect(payload.containsKey('uid'), isFalse);
    expect(payload['fecha'], '2026-11-22');
    expect(payload['ocasion'], 'cita');
    expect(payload['clima'], 'templado');
    expect(payload['prendasElegibles'], isA<List<dynamic>>());
  });
}
