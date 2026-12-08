import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_error_state.dart';
import 'package:stylemate/core/widgets/stylemate_loading.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/views/history_detail_screen.dart';
import 'package:stylemate/features/history/views/history_list_screen.dart';
import 'package:stylemate/features/history/widgets/history_widgets.dart';
import 'package:stylemate/features/outfit/models/maquillaje.dart';
import 'package:stylemate/features/outfit/outfit_routes.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

import '../support/fake_history_service.dart';

Widget _app(
  HistorialViewModel vm, {
  void Function(ResumenOutfitHistorial)? onDetalle,
}) => MaterialApp(
  theme: StyleMateTheme.light(),
  routes: <String, WidgetBuilder>{
    OutfitRoutes.generar: (_) => const Text('pantalla generar'),
  },
  home: Scaffold(
    body: ListenableBuilder(
      listenable: vm,
      builder: (_, _) =>
          HistoryListScreen(viewModel: vm, onAbrirDetalle: onDetalle ?? (_) {}),
    ),
  ),
);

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

    testWidgets('tarjeta mínima: miniaturas reales y fecha breve, sin extras', (
      tester,
    ) async {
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
      expect(find.text('Guardado el 14 de noviembre de 2026'), findsOneWidget);
      expect(find.textContaining('Último uso'), findsNothing);
      expect(find.textContaining('Planificado:'), findsNothing);
      expect(find.textContaining('Ocasión:'), findsNothing);
      expect(find.byType(HistorialMiniatura), findsNWidgets(2));
      expect(find.text('Guardado'), findsNothing);
      expect(find.text('Ver detalle'), findsNothing);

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

    testWidgets('recién guardado no muestra uso ni cambia el estado', (
      tester,
    ) async {
      final servicio = FakeHistoryService()
        ..outfits = <ResumenOutfitHistorial>[resumenDePrueba()];
      final vm = HistorialViewModel(service: servicio);
      await vm.cargar();
      await tester.pumpWidget(_app(vm));
      expect(find.textContaining('Guardado el'), findsOneWidget);
      expect(find.text('Guardado'), findsNothing);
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
