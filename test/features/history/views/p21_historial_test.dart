import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_error_state.dart';
import 'package:stylemate/core/widgets/stylemate_loading.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/views/history_detail_screen.dart';
import 'package:stylemate/features/history/views/history_dialogs.dart';
import 'package:stylemate/features/history/views/history_list_screen.dart';
import 'package:stylemate/features/history/widgets/history_widgets.dart';
import 'package:stylemate/features/outfit/models/maquillaje.dart';
import 'package:stylemate/features/outfit/outfit_routes.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

import '../support/fake_history_service.dart';

Widget _app(
  HistorialViewModel vm, {
  void Function(ResumenOutfitHistorial)? onDetalle,
  FechaPicker? selectorFecha,
}) => MaterialApp(
  theme: StyleMateTheme.light(),
  routes: <String, WidgetBuilder>{
    OutfitRoutes.generar: (_) => const Text('pantalla generar'),
  },
  home: Scaffold(
    body: ListenableBuilder(
      listenable: vm,
      builder: (_, _) => HistoryListScreen(
        viewModel: vm,
        onAbrirDetalle: onDetalle ?? (_) {},
        selectorFecha: selectorFecha,
      ),
    ),
  ),
);

/// Abre el menú de 3 puntos de la única tarjeta y elige [accion].
Future<void> _abrirAccion(
  WidgetTester tester,
  String accion, {
  String outfitId = 'o-1',
}) async {
  await tester.tap(find.byKey(ValueKey<String>('menu-historial-$outfitId')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(accion));
  await tester.pumpAndSettle();
}

/// Detalle real con selector de fecha inyectable para las pruebas de TASK-209.
Widget _detalle(
  HistorialViewModel compartido,
  DetalleHistorialViewModel vm, {
  FechaPicker? selectorFecha,
  Key? clave,
}) => MaterialApp(
  theme: StyleMateTheme.light(),
  home: HistoryDetailScreen(
    key: clave,
    outfitId: 'o-1',
    viewModel: compartido,
    detailViewModel: vm,
    onVolver: () {},
    selectorFecha: selectorFecha,
  ),
);

/// Confirma el diálogo de fecha de uso; si [elegir] se indica, antes pulsa el
/// botón de fecha (que usa el selector inyectado).
Future<void> _confirmarFechaUso(
  WidgetTester tester, {
  bool elegir = false,
}) async {
  expect(
    find.byKey(const ValueKey<String>('dialogo-fecha-uso')),
    findsOneWidget,
  );
  if (elegir) {
    await tester.tap(
      find.byKey(const ValueKey<String>('dialogo-fecha-uso-elegir')),
    );
    await tester.pumpAndSettle();
  }
  await tester.tap(
    find.byKey(const ValueKey<String>('dialogo-fecha-uso-confirmar')),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('P21 — historial (RF-601/612)', () {
    testWidgets('carga con esqueletos y liveRegion', (tester) async {
      final vm = HistorialViewModel(service: FakeHistoryService());
      await tester.pumpWidget(_app(vm));
      // TASK-118: la carga se muestra con el estado compartido del tema.
      expect(find.byType(StyleMateLoading), findsOneWidget);
      expect(find.text('Estamos cargando tu historial…'), findsOneWidget);
      await vm.cargar();
      await tester.pumpAndSettle();
      expect(
        find.text('Todavía no tienes outfits en tu historial.'),
        findsOneWidget,
      );
    });

    testWidgets('error lavanda con reintento, sin rojo ni códigos', (
      tester,
    ) async {
      final servicio = FakeHistoryService()..fallarOperacion = 'cargar';
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();
      await tester.pumpWidget(_app(vm));
      expect(find.text(HistoryMessages.generic), findsOneWidget);
      expect(find.byType(StyleMateErrorState), findsOneWidget);
      servicio.fallarOperacion = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.byType(StyleMateErrorState), findsNothing);
    });

    testWidgets('tarjeta Old Money: título, miniaturas y menú', (tester) async {
      final servicio = FakeHistoryService()
        ..outfits = <ResumenOutfitHistorial>[
          resumenDePrueba(
            ultimoUso: '2026-11-18',
            planes: const <String>['2026-11-20'],
          ),
        ];
      final vm = HistorialViewModel(
        service: servicio,
        inventario: inventarioDePrueba(),
      );
      await vm.cargar();
      final abiertos = <String>[];
      await tester.pumpWidget(
        _app(vm, onDetalle: (outfit) => abiertos.add(outfit.id)),
      );

      expect(
        find.byKey(const ValueKey('tarjeta-historial-o-1')),
        findsOneWidget,
      );
      // Estado «guardado»: la fecha de la tarjeta es la de guardado.
      expect(find.text('Noviembre 14, 2026 · Guardado'), findsOneWidget);
      // TASK-205: el título ya informa el estado; no se duplica con un chip.
      expect(find.byType(HistorialEstadoChip), findsNothing);
      expect(find.textContaining('Último uso'), findsNothing);
      expect(find.textContaining('Planificado:'), findsNothing);
      expect(find.textContaining('Ocasión:'), findsNothing);
      expect(find.byType(HistorialMiniatura), findsNWidgets(2));
      expect(find.byKey(const ValueKey('menu-historial-o-1')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('tarjeta-historial-o-1')));
      await tester.pumpAndSettle();
      expect(abiertos, <String>['o-1']);
    });

    testWidgets('agrupa por mes: el mes actual arriba y el anterior debajo', (
      tester,
    ) async {
      final hoy = FechaCivil.hoy();
      final mesActual = DateTime(hoy.year, hoy.month, 3);
      final mesAnterior = DateTime(hoy.year, hoy.month - 1, 15);
      String etiqueta(DateTime fecha) {
        final nombre = FechaCivil.meses[fecha.month - 1];
        return '${nombre[0].toUpperCase()}${nombre.substring(1)} de '
            '${fecha.year}';
      }

      final servicio = FakeHistoryService()
        ..outfits = <ResumenOutfitHistorial>[
          ResumenOutfitHistorial(
            id: 'o-anterior',
            fechaCreacion: FechaCivil.aTexto(mesAnterior),
            estado: EstadoHistorial.guardado,
          ),
          ResumenOutfitHistorial(
            id: 'o-actual',
            fechaCreacion: FechaCivil.aTexto(mesActual),
            estado: EstadoHistorial.guardado,
          ),
        ];
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();
      await tester.pumpWidget(_app(vm));

      final claveActual = ValueKey<String>('mes-${etiqueta(mesActual)}');
      final claveAnterior = ValueKey<String>('mes-${etiqueta(mesAnterior)}');
      expect(find.byKey(claveActual), findsOneWidget);
      expect(find.byKey(claveAnterior), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(claveActual)).dy,
        lessThan(tester.getTopLeft(find.byKey(claveAnterior)).dy),
      );
    });

    testWidgets('tarjeta: fecha según estado (último uso, plan o guardado)', (
      tester,
    ) async {
      final servicio = FakeHistoryService()
        ..outfits = <ResumenOutfitHistorial>[
          resumenDePrueba(
            id: 'o-usado',
            estado: EstadoHistorial.usado,
            ultimoUso: '2026-12-06',
          ),
          resumenDePrueba(
            id: 'o-plan',
            estado: EstadoHistorial.planificado,
            planes: const <String>['2026-12-10'],
          ),
          resumenDePrueba(id: 'o-guardado'),
        ];
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();
      await tester.pumpWidget(_app(vm));

      expect(find.text('Diciembre 6, 2026 · Usado'), findsOneWidget);
      expect(find.text('Diciembre 10, 2026 · Planificado'), findsOneWidget);
      expect(find.text('Noviembre 14, 2026 · Guardado'), findsOneWidget);
      // TASK-205: sin chip de estado; el título ya lo informa.
      expect(find.byType(HistorialEstadoChip), findsNothing);
    });

    testWidgets('sin fecha real no se inventa: se informa el estado', (
      tester,
    ) async {
      final servicio = FakeHistoryService()
        ..outfits = <ResumenOutfitHistorial>[
          const ResumenOutfitHistorial(
            id: 'o-sin-fecha',
            estado: EstadoHistorial.usado,
          ),
        ];
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();
      await tester.pumpWidget(_app(vm));

      expect(find.text('Sin fecha · Usado'), findsOneWidget);
      expect(find.textContaining('2026'), findsNothing);
    });

    testWidgets('miniaturas: hasta 3 visibles con scroll si hay más', (
      tester,
    ) async {
      final servicio = FakeHistoryService()
        ..outfits = <ResumenOutfitHistorial>[
          resumenDePrueba(
            miniaturaIds: const <String>['g-1', 'g-2', 'g-3', 'g-4'],
          ),
        ];
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();
      await tester.pumpWidget(_app(vm));

      expect(find.byType(HistorialMiniatura), findsNWidgets(4));
      // Sin inventario no hay foto resuelta: se muestra el marcador honesto,
      // nunca una imagen inventada.
      expect(find.text('Sin foto'), findsNWidgets(4));
      final fila = tester.widget<SingleChildScrollView>(
        find.byKey(const ValueKey('miniaturas-historial-o-1')),
      );
      expect(fila.scrollDirection, Axis.horizontal);
    });

    testWidgets('menú de 3 puntos: Ver detalle abre el outfit existente', (
      tester,
    ) async {
      final servicio = FakeHistoryService()
        ..outfits = <ResumenOutfitHistorial>[resumenDePrueba()];
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();
      final abiertos = <String>[];
      await tester.pumpWidget(
        _app(vm, onDetalle: (outfit) => abiertos.add(outfit.id)),
      );

      await tester.tap(find.byKey(const ValueKey('menu-historial-o-1')));
      await tester.pumpAndSettle();
      expect(find.text('Ver detalle'), findsOneWidget);
      expect(find.text('Marcar como usado'), findsOneWidget);
      await tester.tap(find.text('Ver detalle'));
      await tester.pumpAndSettle();

      expect(abiertos, <String>['o-1']);
    });

    testWidgets('menú: Marcar como usado pide fecha y registra una sola vez', (
      tester,
    ) async {
      final servicio = FakeHistoryService()
        ..outfits = <ResumenOutfitHistorial>[resumenDePrueba()];
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();
      final hoy = FechaCivil.hoy();
      final elegida = FechaCivil.diaAnterior(hoy);
      await tester.pumpWidget(
        _app(
          vm,
          selectorFecha: ({
            required initialDate,
            required firstDate,
            required lastDate,
          }) async => elegida,
        ),
      );

      await _abrirAccion(tester, 'Marcar como usado');
      await _confirmarFechaUso(tester, elegir: true);

      expect(servicio.usos, hasLength(1));
      expect(servicio.usos.single.outfitId, 'o-1');
      expect(servicio.usos.single.fechaUso, FechaCivil.aTexto(elegida));
      expect(servicio.usos.single.solicitudId, isNotEmpty);
      expect(servicio.usos.single.hoy, FechaCivil.aTexto(hoy));
      expect(find.textContaining('Uso registrado'), findsOneWidget);
    });

    testWidgets('marcar como usado: una fecha futura no se registra', (
      tester,
    ) async {
      final servicio = FakeHistoryService()
        ..outfits = <ResumenOutfitHistorial>[resumenDePrueba()];
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();
      final hoy = FechaCivil.hoy();
      final manana = FechaCivil.siguienteDia(hoy);
      await tester.pumpWidget(
        _app(
          vm,
          selectorFecha: ({
            required initialDate,
            required firstDate,
            required lastDate,
          }) async => manana,
        ),
      );

      await _abrirAccion(tester, 'Marcar como usado');
      // El diálogo respeta `lastDate: hoy`: la fecha futura del selector no se
      // acepta y se confirma la fecha válida (hoy).
      await _confirmarFechaUso(tester, elegir: true);

      expect(servicio.usos, hasLength(1));
      expect(servicio.usos.single.fechaUso, FechaCivil.aTexto(hoy));
      expect(servicio.usos.single.fechaUso, isNot(FechaCivil.aTexto(manana)));
    });

    testWidgets('marcar como usado: si falla, aviso real y sin éxito falso', (
      tester,
    ) async {
      final servicio = FakeHistoryService()
        ..outfits = <ResumenOutfitHistorial>[resumenDePrueba()]
        ..fallarOperacion = 'uso';
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();
      await tester.pumpWidget(_app(vm));

      await _abrirAccion(tester, 'Marcar como usado');
      await _confirmarFechaUso(tester);

      expect(servicio.usos, isEmpty);
      expect(find.text(HistoryMessages.generic), findsOneWidget);
      expect(find.textContaining('Uso registrado'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('recién guardado no muestra uso ni cambia el estado', (
      tester,
    ) async {
      final servicio = FakeHistoryService()
        ..outfits = <ResumenOutfitHistorial>[resumenDePrueba()];
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();
      await tester.pumpWidget(_app(vm));
      expect(find.text('Noviembre 14, 2026 · Guardado'), findsOneWidget);
      expect(find.byType(HistorialEstadoChip), findsNothing);
      expect(find.textContaining('Último uso'), findsNothing);
      expect(find.text('Usado'), findsNothing);
      expect(servicio.usos, isEmpty);
    });

    testWidgets('a 320 dp no hay desbord lateral', (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final servicio = FakeHistoryService()
        ..outfits = <ResumenOutfitHistorial>[resumenDePrueba()];
      final vm = HistorialViewModel(
        service: servicio,
        inventario: inventarioDePrueba(),
      );
      await vm.cargar();
      await tester.pumpWidget(_app(vm));
      expect(tester.takeException(), isNull);
    });

    testWidgets('detalle a 320 dp: minicuadros en dos columnas sin desbordes', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final servicio = FakeHistoryService()..detalle = detalleDePrueba();
      final compartido = HistorialViewModel(service: servicio);
      await compartido.cargar();
      final vm = DetalleHistorialViewModel(service: servicio);
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: HistoryDetailScreen(
            outfitId: 'o-1',
            viewModel: compartido,
            detailViewModel: vm,
            onVolver: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Cinco piezas de la instantánea, cada una con su foto real resuelta.
      expect(find.byType(StyleMatePhoto), findsNWidgets(5));
    });

    testWidgets('detalle muestra la instantánea sin recalcular', (
      tester,
    ) async {
      final servicio = FakeHistoryService()
        ..detalle = detalleDePrueba(
          maquillaje: Maquillaje(
            look: const LookMaquillaje(
              id: 'elegante',
              nombre: 'Elegante',
              explicacion: 'Explicación guardada del look.',
            ),
            labiales: const <MuestraLabial>[
              MuestraLabial(nombre: 'Vino', color: '#7B2D3A'),
            ],
            sombras: const <MuestraSombra>[
              MuestraSombra(nombre: 'Marrón', color: '#8B6B52'),
            ],
            consejo: 'Consejo histórico.',
            general: false,
            reglasVersion: 1,
          ),
        );
      final compartido = HistorialViewModel(service: servicio);
      await compartido.cargar();
      final vm = DetalleHistorialViewModel(service: servicio);
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: HistoryDetailScreen(
            outfitId: 'o-1',
            viewModel: compartido,
            detailViewModel: vm,
            onVolver: () {},
            selectorFecha: ({
              required initialDate,
              required firstDate,
              required lastDate,
            }) async => DateTime(2026, 11, 20),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // TASK-205: la cabecera solo conserva el título, sin kicker ni contexto.
      expect(find.text('Detalle del outfit'), findsOneWidget);
      expect(find.text('Historial / Detalle'), findsNothing);
      expect(find.textContaining('Ocasión:'), findsNothing);
      expect(find.text('Tu conjunto'), findsOneWidget);
      expect(find.text('Accesorios'), findsOneWidget);
      expect(find.text('Cartera'), findsWidgets);
      expect(find.text('Chaqueta'), findsWidgets);
      expect(
        find.text('Explicación guardada, sin recalcular.'),
        findsOneWidget,
      );
      expect(find.text('Explicación guardada del look.'), findsOneWidget);
      expect(find.text('Consejo histórico.'), findsOneWidget);
      expect(find.text('Creado: 14 de noviembre de 2026'), findsOneWidget);
      expect(find.text('Usado: 18 de noviembre de 2026'), findsOneWidget);
      expect(find.text('Planificado: 20 de noviembre de 2026'), findsOneWidget);
      expect(find.byKey(const ValueKey('planificar-detalle')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('marcar-usado-detalle')),
        findsOneWidget,
      );
      expect(servicio.detailLlamadas, 1);
    });

    testWidgets('aviso de repetición no bloquea las acciones del detalle', (
      tester,
    ) async {
      final servicio = FakeHistoryService()
        ..detalle = detalleDePrueba()
        ..repeticion = const RepeticionInfo(
          ultimoUso: '2026-11-10',
          avisar: true,
          umbralDias: 7,
        );
      final compartido = HistorialViewModel(service: servicio);
      await compartido.cargar();
      final vm = DetalleHistorialViewModel(service: servicio);
      await tester.pumpWidget(
        MaterialApp(
          theme: StyleMateTheme.light(),
          home: HistoryDetailScreen(
            outfitId: 'o-1',
            viewModel: compartido,
            detailViewModel: vm,
            onVolver: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Usaste este outfit el 10 de noviembre de 2026'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('marcar-usado-detalle')),
        findsOneWidget,
      );
      // El botón sigue habilitado: el aviso no bloquea ni cuenta como uso.
      final boton = tester.widget<InkWell>(
        find.byKey(const ValueKey('marcar-usado-detalle')),
      );
      expect(boton.onTap, isNotNull);
    });

    testWidgets(
      'planificar: con uso previo muestra el límite real y su fecha mínima',
      (tester) async {
        final hoy = FechaCivil.hoy();
        final ultimo = FechaCivil.diaAnterior(hoy);
        const umbral = 14;
        final servicio = FakeHistoryService()
          ..detalle = detalleDePrueba()
          ..repeticion = RepeticionInfo(
            ultimoUso: FechaCivil.aTexto(ultimo),
            avisar: true,
            umbralDias: umbral,
          );
        final compartido = HistorialViewModel(service: servicio);
        await compartido.cargar();
        final vm = DetalleHistorialViewModel(service: servicio);
        DateTime? primeraCapturada;
        DateTime? inicialCapturada;
        await tester.pumpWidget(
          _detalle(
            compartido,
            vm,
            selectorFecha:
                ({
                  required initialDate,
                  required firstDate,
                  required lastDate,
                }) async {
                  inicialCapturada = initialDate;
                  primeraCapturada = firstDate;
                  return null;
                },
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey('planificar-detalle')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('planificar-detalle')));
        await tester.pumpAndSettle();

        final limite = DateTime(ultimo.year, ultimo.month, ultimo.day + umbral);
        expect(
          find.text(
            'No puedes usar este outfit hasta: '
            '${FechaCivil.legible(FechaCivil.aTexto(limite))} '
            '(aviso de repetición de $umbral días).',
          ),
          findsOneWidget,
        );
        expect(find.text('Planificar no cuenta como uso.'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('dialogo-fecha-plan-elegir')),
        );
        await tester.pumpAndSettle();
        expect(primeraCapturada, limite);
        // La selección inicial también respeta el límite.
        expect(inicialCapturada, limite);

        await tester.tap(
          find.byKey(const ValueKey('dialogo-fecha-plan-confirmar')),
        );
        await tester.pumpAndSettle();
        expect(
          servicio.planesCreados.single,
          'o-1|${FechaCivil.aTexto(limite)}',
        );
      },
    );

    testWidgets('planificar: sin uso previo no se inventa límite', (
      tester,
    ) async {
      final servicio = FakeHistoryService()..detalle = detalleDePrueba();
      final compartido = HistorialViewModel(service: servicio);
      await compartido.cargar();
      final vm = DetalleHistorialViewModel(service: servicio);
      DateTime? primeraCapturada;
      await tester.pumpWidget(
        _detalle(
          compartido,
          vm,
          selectorFecha:
              ({
                required initialDate,
                required firstDate,
                required lastDate,
              }) async {
                primeraCapturada = firstDate;
                return null;
              },
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('planificar-detalle')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('planificar-detalle')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('dialogo-fecha-plan-limite')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('dialogo-fecha-plan-elegir')));
      await tester.pumpAndSettle();
      expect(primeraCapturada, FechaCivil.siguienteDia(FechaCivil.hoy()));
    });

    testWidgets('planificar: si falla la repetición, el selector abre normal', (
      tester,
    ) async {
      final servicio = FakeHistoryService()
        ..detalle = detalleDePrueba()
        ..fallarOperacion = 'repeticion';
      final compartido = HistorialViewModel(service: servicio);
      await compartido.cargar();
      final vm = DetalleHistorialViewModel(service: servicio);
      DateTime? primeraCapturada;
      await tester.pumpWidget(
        _detalle(
          compartido,
          vm,
          selectorFecha:
              ({
                required initialDate,
                required firstDate,
                required lastDate,
              }) async {
                primeraCapturada = firstDate;
                return null;
              },
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('planificar-detalle')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('planificar-detalle')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('dialogo-fecha-plan-limite')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('dialogo-fecha-plan-elegir')));
      await tester.pumpAndSettle();
      expect(primeraCapturada, FechaCivil.siguienteDia(FechaCivil.hoy()));
    });

    testWidgets('planificar: el umbral 3/7/14/30 se refleja en el texto', (
      tester,
    ) async {
      final hoy = FechaCivil.hoy();
      final ultimo = FechaCivil.diaAnterior(hoy);
      for (final umbral in <int>[3, 7, 14, 30]) {
        final servicio = FakeHistoryService()
          ..detalle = detalleDePrueba()
          ..repeticion = RepeticionInfo(
            ultimoUso: FechaCivil.aTexto(ultimo),
            avisar: true,
            umbralDias: umbral,
          );
        final compartido = HistorialViewModel(service: servicio);
        await compartido.cargar();
        final vm = DetalleHistorialViewModel(service: servicio);
        await tester.pumpWidget(
          _detalle(compartido, vm, clave: ValueKey(umbral)),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey('planificar-detalle')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('planificar-detalle')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('aviso de repetición de $umbral días'),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('dialogo-fecha-plan-cancelar')),
        );
        await tester.pumpAndSettle();
      }
    });

    testWidgets('planificar a 320 dp: el límite no desborda el diálogo', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final hoy = FechaCivil.hoy();
      final servicio = FakeHistoryService()
        ..detalle = detalleDePrueba()
        ..repeticion = RepeticionInfo(
          ultimoUso: FechaCivil.aTexto(FechaCivil.diaAnterior(hoy)),
          avisar: true,
          umbralDias: 30,
        );
      final compartido = HistorialViewModel(service: servicio);
      await compartido.cargar();
      final vm = DetalleHistorialViewModel(service: servicio);
      await tester.pumpWidget(_detalle(compartido, vm));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('planificar-detalle')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('planificar-detalle')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'el historial vacío abre la misma ruta que el «+» del armario',
      (tester) async {
        final vm = HistorialViewModel(service: FakeHistoryService());
        await vm.cargar();
        final rutas = <RouteSettings>[];
        await tester.pumpWidget(
          MaterialApp(
            theme: StyleMateTheme.light(),
            onGenerateRoute: (settings) {
              rutas.add(settings);
              return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => const Text('destino'),
              );
            },
            home: Scaffold(
              body: ListenableBuilder(
                listenable: vm,
                builder: (_, _) =>
                    HistoryListScreen(viewModel: vm, onAbrirDetalle: (_) {}),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Generar outfit'));
        await tester.pumpAndSettle();

        // Misma ruta, argumentos y modo que `_openAddGarment` de Mi armario.
        expect(rutas, hasLength(1));
        expect(rutas.single.name, WardrobeRoutes.register);
        expect(rutas.single.arguments, isNull);
      },
    );
  });
}
