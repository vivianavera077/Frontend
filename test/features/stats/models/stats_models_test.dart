import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/stats/models/stats_models.dart';

import '../support/fake_stats_service.dart';

void main() {
  group('modelos inmutables del M7', () {
    test(
      'parsea todos los bloques del contrato v4 y respeta el envoltorio data',
      () {
        final crudo = estadisticasDePrueba();
        final normal = StatsSnapshot.fromJson(crudo);
        final envuelto = StatsSnapshot.fromJson(<String, dynamic>{
          'data': crudo,
        });

        expect(normal.totales.prendasActuales, 12);
        expect(normal.totales.outfitsGuardados, 4);
        expect(normal.totales.outfitsUsadosDistintos, 3);
        expect(normal.totales.eventosUso, 5);
        expect(normal.totales.rotacionLegible, '75 %');
        expect(normal.usosPorPrenda.first.nombre, 'Blusa azul');
        expect(normal.menosUsadas.first.usos, 0);
        expect(normal.categorias.first.nombre, 'Pantalón');
        expect(normal.coloresRegistrados.first.hex, '#1A237E');
        expect(normal.coloresUsados.single.color, 'Azul');
        expect(normal.estilos.first.nombre, 'Casual');
        expect(normal.ocasiones.first.nombre, 'Universidad');
        expect(normal.periodo.desde, '2026-11-01');
        expect(normal.inventarioIndependienteDelPeriodo, isTrue);
        expect(normal.actualizadoEn, '2026-11-28T10:30:00.000Z');
        expect(envuelto.totales.eventosUso, normal.totales.eventosUso);
      },
    );

    test(
      'un cero confirmado por el backend no se convierte en dato de ejemplo',
      () {
        final vacio = snapshotDePrueba(
          prendas: 2,
          guardados: 0,
          usados: 0,
          eventos: 0,
          rotacion: 0,
          estado: 'vacio',
          coloresUsados: <Map<String, dynamic>>[],
        );
        expect(vacio.sinUsos, isTrue);
        expect(vacio.totales.prendasActuales, 2);
        expect(vacio.totales.rotacionLegible, '0 %');
        expect(vacio.coloresUsados, isEmpty);
      },
    );

    test('detecta rotación incoherente sin recortarla ni inventarla', () {
      expect(
        snapshotDePrueba(rotacion: 140).totales.rotacionIncoherente,
        isTrue,
      );
      expect(snapshotDePrueba(usados: 9).totales.rotacionIncoherente, isTrue);
      expect(snapshotDePrueba().totales.rotacionIncoherente, isFalse);
    });

    test('colores registrados sin usos se anuncian, no se dibujan a cero', () {
      final datos = snapshotDePrueba();
      expect(datos.coloresSinUsos, <String>['Negro']);
    });

    test('un payload sin totales se rechaza en vez de pintar cifras', () {
      expect(
        () => StatsSnapshot.fromJson(<String, dynamic>{'estado': 'vacio'}),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('ventana civil y validación', () {
    test('últimos N días son inclusivos y usan componentes locales', () {
      final siete = PeriodoStats.preset(
        TipoPeriodoStats.siete,
        hoy: '2026-11-28',
      );
      expect(siete.desde, '2026-11-22');
      expect(siete.hasta, '2026-11-28');
      expect(siete.etiquetaVisible, 'Últimos 7 días');
      expect(siete.consulta, <String, String>{
        'desde': '2026-11-22',
        'hasta': '2026-11-28',
      });

      final treinta = PeriodoStats.preset(
        TipoPeriodoStats.treinta,
        hoy: '2026-03-01',
      );
      expect(treinta.desde, '2026-01-31');
      expect(treinta.hasta, '2026-03-01');
    });

    test('el rango personalizado se muestra en español y fecha civil', () {
      final periodo = PeriodoStats.personalizado(
        desde: '2026-11-02',
        hasta: '2026-11-20',
      );
      expect(periodo.etiquetaVisible, 'Del 02/11/2026 al 20/11/2026');
    });

    test('valida orden, fecha futura y campos vacíos con textos concretos', () {
      bool validar(String desde, String hasta) =>
          ValidadorPeriodoStats.personalizado(
            desde: desde,
            hasta: hasta,
            hoy: '2026-11-28',
          ) ==
          null;

      expect(
        ValidadorPeriodoStats.personalizado(
          desde: '',
          hasta: '',
          hoy: '2026-11-28',
        ),
        'Escribe las dos fechas para aplicar el rango.',
      );
      expect(
        ValidadorPeriodoStats.personalizado(
          desde: '2026-11-20',
          hasta: '2026-11-02',
          hoy: '2026-11-28',
        ),
        'La fecha de inicio no puede ser posterior a la fecha de fin.',
      );
      expect(
        ValidadorPeriodoStats.personalizado(
          desde: '2026-11-20',
          hasta: '2026-11-30',
          hoy: '2026-11-28',
        ),
        'La fecha de fin no puede ser futura.',
      );
      expect(validar('2026-11-20', '2026-11-28'), isTrue);
    });
  });

  group('tope de barras', () {
    test('seis barras y «Otros (N)» con la suma del resto y orden estable', () {
      final series = <SerieConteo>[
        for (var i = 1; i <= 9; i++)
          SerieConteo(nombre: 'Cat $i', usos: i == 1 ? 9 : 10 - i),
      ];
      final resumen = ResumenBarras.deConteos(series);
      expect(resumen, hasLength(7));
      expect(resumen.first.etiqueta, 'Cat 1');
      expect(resumen.last.etiqueta, 'Otros (6)');
      expect(
        resumen.fold<int>(0, (suma, barra) => suma + barra.valor),
        series.fold<int>(0, (suma, serie) => suma + serie.usos),
      );
    });

    test('empates se ordenan alfabéticamente y no se pinta un cero', () {
      final resumen = ResumenBarras.deConteos(<SerieConteo>[
        const SerieConteo(nombre: 'Zeta', usos: 2),
        const SerieConteo(nombre: 'Alfa', usos: 2),
        const SerieConteo(nombre: 'Cero', usos: 0),
      ]);
      expect(resumen.map((barra) => barra.etiqueta).toList(), <String>[
        'Alfa',
        'Zeta',
      ]);
    });

    test('las series de color conservan su hex real', () {
      final resumen = ResumenBarras.deColores(
        snapshotDePrueba().coloresRegistrados,
      );
      expect(resumen.first.etiqueta, 'Azul');
      expect(resumen.first.detalle, '#1A237E');
      expect(resumen.first.valor, 5);
    });
  });

  group('serie diaria (TASK-184)', () {
    test('parsea {fecha, usos, planificados} sin mezclar planes y usos', () {
      final snapshot = StatsSnapshot.fromJson(<String, dynamic>{
        'totales': <String, dynamic>{'prendasActuales': 1},
        'periodo': <String, dynamic>{
          'desde': '2026-12-01',
          'hasta': '2026-12-02',
          'dias': 2,
        },
        'serieDiaria': <Map<String, dynamic>>[
          <String, dynamic>{
            'fecha': '2026-12-01',
            'usos': 0,
            'planificados': 1,
          },
          <String, dynamic>{
            'fecha': '2026-12-02',
            'usos': 2,
            'planificados': 0,
          },
        ],
      });

      expect(snapshot.serieDiaria, hasLength(2));
      expect(snapshot.serieDiaria.first.fecha, '2026-12-01');
      expect(snapshot.serieDiaria.first.usos, 0);
      expect(snapshot.serieDiaria.first.planificados, 1);
      expect(snapshot.serieDiaria.last.usos, 2);
      expect(snapshot.periodo.serieDiaria, snapshot.serieDiaria);
    });

    test('ausente o inválida no rompe: conserva solo lo válido', () {
      final ausente = StatsSnapshot.fromJson(estadisticasDePrueba());
      expect(ausente.serieDiaria, isEmpty);

      final noEsLista = StatsSnapshot.fromJson(<String, dynamic>{
        ...estadisticasDePrueba(),
        'serieDiaria': 'no-es-lista',
      });
      expect(noEsLista.serieDiaria, isEmpty);

      final mixta = StatsSnapshot.fromJson(<String, dynamic>{
        ...estadisticasDePrueba(),
        'serieDiaria': <Object?>[
          <String, dynamic>{'fecha': '2026-12-01', 'usos': 1},
          <String, dynamic>{'usos': 5},
          'texto',
          <String, dynamic>{'fecha': '2026-13-40', 'usos': 2},
          <String, dynamic>{
            'fecha': '2026-12-02',
            'usos': -3,
            'planificados': -1,
          },
        ],
      });
      expect(mixta.serieDiaria, hasLength(2));
      expect(mixta.serieDiaria.last.usos, 0);
      expect(mixta.serieDiaria.last.planificados, 0);
    });

    test('acepta el envoltorio data y ceros explícitos', () {
      final envuelto = StatsSnapshot.fromJson(<String, dynamic>{
        'data': <String, dynamic>{
          ...estadisticasDePrueba(),
          'serieDiaria': <Map<String, dynamic>>[
            <String, dynamic>{
              'fecha': '2026-12-01',
              'usos': 0,
              'planificados': 0,
            },
          ],
        },
      });
      expect(envuelto.serieDiaria, hasLength(1));
      expect(envuelto.serieDiaria.single.sinActividad, isTrue);
    });
  });
}
