import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/models/repeticion_umbral.dart';
import 'package:stylemate/features/outfit/models/maquillaje.dart';

import '../support/fake_history_service.dart';

void main() {
  group('M6 — fecha civil local sin UTC', () {
    test('hoy usa componentes locales y nunca Z', () {
      final hoy = FechaCivil.hoy();
      final texto = FechaCivil.aTexto(hoy);
      expect(RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(texto), isTrue);
      expect(texto.contains('Z'), isFalse);
      expect(
        FechaCivil.desdeTexto(texto),
        DateTime(hoy.year, hoy.month, hoy.day),
      );
    });

    test('rechaza fechas imposibles y texto no civil', () {
      expect(FechaCivil.desdeTexto('2026-02-31'), isNull);
      expect(FechaCivil.desdeTexto('2026-11-14T00:00:00Z'), isNull);
      expect(FechaCivil.desdeTexto('14/11/2026'), isNull);
    });

    test('formato legible en español y regla de futuro', () {
      expect(FechaCivil.legible('2026-11-14'), '14 de noviembre de 2026');
      expect(
        FechaCivil.esFutura('2026-11-15', hoy: DateTime(2026, 11, 14)),
        isTrue,
      );
      expect(
        FechaCivil.esFutura('2026-11-14', hoy: DateTime(2026, 11, 14)),
        isFalse,
      );
      expect(
        FechaCivil.legibleDeCualquiera('2026-11-14T10:00:00.000Z'),
        '14 de noviembre de 2026',
      );
    });
  });

  group('M6 — modelos inmutables del historial', () {
    test('el estado literal se conserva; no se calcula uno compuesto', () {
      final resumen = ResumenOutfitHistorial.fromJson(<String, dynamic>{
        'id': 'o-1',
        'fechaCreacion': '2026-11-14',
        'estado': 'guardado',
        'planes': <String>['2026-11-20'],
        'ultimoUso': '2026-11-10',
        'miniaturaIds': <String>['g-1'],
        'resumen': 'Literal del backend',
      });
      expect(resumen.estado, EstadoHistorial.guardado);
      expect(resumen.estado.etiqueta, 'Guardado');
      expect(resumen.planes, <String>['2026-11-20']);
      expect(resumen.ultimoUso, '2026-11-10');
      expect(resumen.resumen, 'Literal del backend');
    });

    test('detalle lee la instantánea y el maquillaje histórico', () {
      final maquillaje = Maquillaje(
        look: const LookMaquillaje(
          id: 'elegante',
          nombre: 'Elegante',
          explicacion: 'Guardado',
        ),
        labiales: const <MuestraLabial>[
          MuestraLabial(nombre: 'Vino', color: '#7B2D3A'),
        ],
        sombras: const <MuestraSombra>[
          MuestraSombra(nombre: 'Marrón', color: '#8B6B52'),
        ],
        consejo: null,
        general: false,
        reglasVersion: 1,
      );
      final detalle = DetalleHistorial.fromJson(<String, dynamic>{
        'data': <String, dynamic>{
          'id': 'o-1',
          'fechaCreacion': '2026-11-14',
          'criterios': <String, dynamic>{'ocasion': 'universidad'},
          'sugerencias': <String, dynamic>{
            'explicacion': 'Explicación guardada',
            'maquillaje': maquillaje.toJson(),
          },
          'items': <dynamic>[
            <String, dynamic>{
              'garment_id': 'g-1',
              'rol': 'superior',
              'posicion': 0,
            },
          ],
          'fechas': <String, dynamic>{
            'planes': <String>['2026-11-20'],
            'usos': <dynamic>[
              <String, dynamic>{
                'id': 'e-1',
                'outfitId': 'o-1',
                'fechaUso': '2026-11-18',
              },
            ],
          },
        },
      });
      expect(detalle.explicacion, 'Explicación guardada');
      expect(detalle.items.single.garmentId, 'g-1');
      expect(detalle.items.single.etiquetaRol, 'Superior');
      expect(detalle.planes, <String>['2026-11-20']);
      expect(detalle.eventos.single.fechaLegible, '18 de noviembre de 2026');
      expect(detalle.maquillaje?.look.nombre, 'Elegante');
    });

    test('sin maquillaje no se inventa la sección', () {
      final detalle = DetalleHistorial.fromJson(<String, dynamic>{
        'id': 'o-1',
        'sugerencias': <String, dynamic>{},
      });
      expect(detalle.maquillaje, isNull);
    });

    test('umbral solo admite 3/7/14/30 y por defecto 7', () {
      expect(UmbralRepeticion.normalizar(14), 14);
      expect(UmbralRepeticion.normalizar(5), 7);
      expect(UmbralRepeticion.normalizar(null), 7);
      expect(UmbralRepeticion.valores, <int>[3, 7, 14, 30]);
    });
  });

  group('M6 — agrupación del calendario', () {
    test('planes antes que usos, sin duplicar el plan del resumen', () {
      final mapa = CalendarioHistorial.agrupar(
        outfits: <ResumenOutfitHistorial>[
          resumenDePrueba(
            planes: const <String>['2026-11-20'],
            ultimoUso: '2026-11-18',
          ),
        ],
        planes: <PlanOutfit>[
          const PlanOutfit(id: 'p-1', outfitId: 'o-1', fecha: '2026-11-20'),
          const PlanOutfit(id: 'p-2', outfitId: 'o-2', fecha: '2026-11-20'),
        ],
      );
      final entradas = mapa['2026-11-20']!;
      expect(entradas.map((e) => e.tipo).toList(), <TipoEntradaCalendario>[
        TipoEntradaCalendario.plan,
        TipoEntradaCalendario.plan,
      ]);
      // Se conserva el plan con identificador del listado, sin duplicarlo.
      expect(entradas.first.planId, 'p-1');
      expect(entradas.last.planId, 'p-2');
      expect(mapa['2026-11-18']!.single.tipo, TipoEntradaCalendario.uso);
    });

    test('fechas inválidas se omiten sin lanzar', () {
      final mapa = CalendarioHistorial.agrupar(
        outfits: <ResumenOutfitHistorial>[
          resumenDePrueba(planes: const <String>['no-fecha']),
        ],
        planes: const <PlanOutfit>[],
      );
      expect(mapa.containsKey('no-fecha'), isFalse);
    });
  });
}
