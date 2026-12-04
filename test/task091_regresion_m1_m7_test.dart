import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/auth/validation/auth_validators.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/outfit/models/maquillaje.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/stats/models/stats_models.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_product.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Comprobación rápida de que el lote TASK-091 no alteró las invariantes de
/// M1–M7. La regresión completa se ejecuta con la batería `flutter test`.
void main() {
  group('TASK-091 — regresión M1–M7', () {
    test('M1: correo inválido rechazado sin sesión simulada', () {
      expect(AuthValidators.validateEmail('correo-invalido'), isNotNull);
      expect(
        AuthValidators.normalizeEmail('  USUARIO@EJEMPLO.COM '),
        'USUARIO@ejemplo.com',
      );
    });

    test('M2: prenda en lavandería no se considera disponible', () {
      final prenda = Garment(
        id: 'g-1',
        photoPath: 'u/f.jpg',
        categoria: 'blusas-tops',
        createdAt: DateTime(2026, 11, 30),
        disponibilidad: Disponibilidad.lavanderia,
      );
      expect(prenda.estaDisponible, isFalse);
      expect(
        Disponibilidad.normalizar('lavandería'),
        Disponibilidad.lavanderia,
      );
    });

    test('M3/M4: ancla y maquillaje v3 siguen intactos', () {
      final contexto = OutfitContext(
        uid: 'u-1',
        prendasElegibles: const <Garment>[],
        anclaId: 'g-ancla',
      );
      expect(contexto.anclaId, 'g-ancla');
      expect(contexto.usarMaquillajePropio, isFalse);
      expect(
        Maquillaje.fromJson(<String, Object?>{
          'look': <String, Object?>{
            'id': 'natural',
            'nombre': 'Natural',
            'explicacion': 'Look simple.',
          },
          'labiales': <Object?>[
            <String, Object?>{'nombre': 'Nude', 'color': '#D9A38B'},
          ],
          'sombras': <Object?>[
            <String, Object?>{'nombre': 'Beige', 'color': '#D7C4A3'},
          ],
        }),
        isNotNull,
      );
    });

    test('M5/M6: categoría cerrada de maquillaje y fecha civil local', () {
      expect(
        MakeupProduct.categorias,
        containsAll(<String>['labial', 'sombras', 'base', 'otro']),
      );
      final planes = CalendarioHistorial.agrupar(
        outfits: <ResumenOutfitHistorial>[
          ResumenOutfitHistorial(id: 'o-1', estado: EstadoHistorial.guardado),
        ],
        planes: <PlanOutfit>[
          const PlanOutfit(id: 'p-1', outfitId: 'o-1', fecha: '2026-12-01'),
        ],
      );
      expect(planes['2026-12-01'], hasLength(1));
      expect(planes['2026-12-01']!.single.tipo, TipoEntradaCalendario.plan);
    });

    test('M7: agregados sin detalle individual siguen parseando', () {
      final snapshot = StatsSnapshot.fromJson(<String, Object?>{
        'totales': <String, Object?>{},
      });
      expect(snapshot.totales, isNotNull);
      expect(snapshot.inventarioIndependienteDelPeriodo, isA<bool>());
    });
  });
}
