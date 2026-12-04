import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

void main() {
  group('TASK-044 — estilos[] y patron en el payload del agente', () {
    test(
      'los campos nuevos son aditivos y no alteran el ancla ni la fecha',
      () {
        final fecha = DateTime(2026, 11, 27, 23, 30);
        final contexto = OutfitContext(
          uid: 'u-1',
          fecha: fecha,
          ocasion: 'trabajo',
          clima: 'templado',
          prendasElegibles: const <Garment>[],
          anclaId: 'g-1',
          estilos: <String>['casual', 'formal'],
          patron: 'rayas',
        );
        final payload = contexto.toPayload();
        expect(payload['estilos'], <String>['casual', 'formal']);
        expect(payload['patron'], 'rayas');
        expect(payload['anclaId'], 'g-1');
        expect(payload['fecha'], '2026-11-27');
      },
    );

    test('copyWith preserva estilos y patron al cambiar el ancla', () {
      final contexto = OutfitContext(
        uid: 'u-1',
        prendasElegibles: const <Garment>[],
        estilos: <String>['deportivo'],
        patron: 'liso',
      );
      final otro = contexto.copyWith(anclaId: 'g-2');
      expect(otro.anclaId, 'g-2');
      expect(otro.estilos, <String>['deportivo']);
      expect(otro.patron, 'liso');
    });
  });
}
