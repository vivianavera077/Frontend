import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/models/saved_outfits_args.dart';

void main() {
  group('TASK-018 — argumento de la ruta /outfits/guardados', () {
    test('Perfil declara su origen al abrir P20', () {
      const args = SavedOutfitsArgs(OrigenGuardados.perfil);

      expect(args.origen, OrigenGuardados.perfil);
      expect(SavedOutfitsArgs.from(args).origen, OrigenGuardados.perfil);
    });

    test('acceso histórico desde P19 sin argumento conserva propuestas', () {
      expect(SavedOutfitsArgs.from(null).origen, OrigenGuardados.propuestas);
    });

    test('argumento inesperado degrada a propuestas sin fallar', () {
      expect(
        SavedOutfitsArgs.from('origen-desconocido').origen,
        OrigenGuardados.propuestas,
      );
    });
  });
}
