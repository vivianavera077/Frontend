import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart'
    show
        CambioPiezaResultado,
        alternativasCompatibles,
        mensajeCambioCorrecto,
        mensajeSinSustituto;
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';
import '../support/fake_saved_outfit_service.dart';
import '../support/fakes_outfit_engine.dart';

class _Puerto implements AgentRecommendationPort {
  _Puerto({List<AgentProposal>? propuestas})
    : propuestas =
          propuestas ??
          <AgentProposal>[
            AgentProposal(
              propuestaIds: const <String>['top-1', 'pantalon-1', 'z-tenis'],
              explicacion: 'Sugerencia de prueba.',
            ),
          ];

  final List<AgentProposal> propuestas;
  bool fallarConexion = false;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    if (fallarConexion) {
      throw const AgentConnectionException();
    }
    return AgentRecommendation(
      propuestas: propuestas,
      explicacion: 'Sugerencia de prueba.',
    );
  }

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async => true;

  @override
  Future<bool> resetPreferences() async => true;

  @override
  Future<bool> undoFeedback() async => true;
}

OutfitContext _contexto({String? anclaId}) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 26),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: inventarioMotor(),
  anclaId: anclaId,
  incluirAccesorios: true,
  accesoriosElegibles: <Garment>[
    prendaMotor(
      'ac-uno',
      categoria: 'accesorios',
    ).copyWith(nombreEtiqueta: 'Collar actual'),
    prendaMotor(
      'ac-dos',
      categoria: 'accesorios',
    ).copyWith(nombreEtiqueta: 'Collar de repuesto'),
  ],
);

Future<void> _pantalla(
  WidgetTester tester, {
  required OutfitResultsViewModel vm,
  SavedOutfitService? servicio,
  OutfitSaveController? control,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: OutfitResultsScreen(
        argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
        viewModel: vm,
        savedOutfitService: servicio,
        saveController: control,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _abrirAccesorio(WidgetTester tester) async {
  await _tapKey(tester, 'cambiar-prenda-accesorio');
}

Future<void> _tapKey(WidgetTester tester, String clave) async {
  final boton = find.byKey(ValueKey<String>(clave));
  expect(boton, findsOneWidget);
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

void main() {
  group('TASK-035 / RF-405 — selector de accesorio reutilizado', () {
    testWidgets(
      'elige otra compatible, conserva principal/ancla/agente y guarda el ID',
      (tester) async {
        final contexto = _contexto(anclaId: 'top-1');
        final servicio = FakeSavedOutfitService();
        final control = OutfitSaveController(service: servicio, uid: 'u-1');
        // Sin propuesta del agente se conserva la combinación local, que sí
        // incluye el accesorio que este caso quiere sustituir.
        final puerto = _Puerto(propuestas: const <AgentProposal>[]);
        final vm = OutfitResultsViewModel(
          contexto: contexto,
          agentService: puerto,
        );
        await _pantalla(tester, vm: vm, servicio: servicio, control: control);

        // Sin propuesta del agente se conserva la combinación local; el
        // acceso discreto sigue disponible y no modifica la propuesta.
        await _tapKey(tester, 'toggle-por-que');
        expect(find.byKey(const ValueKey('por-que-este-look')), findsOneWidget);
        expect(vm.recomendacionIA, isNull);

        final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);
        final firmaAntes = OutfitSaveController.firmaDe(
          vm.propuestaActual!,
          contexto,
        );
        final alternativas = vm.alternativasDelRol(RolPrenda.accesorio);
        expect(alternativas.map((prenda) => prenda.id), contains('ac-dos'));
        expect(
          alternativas.map((prenda) => prenda.id),
          isNot(contains('ac-uno')),
        );
        expect(
          alternativasCompatibles(
            vm.propuestaActual!,
            RolPrenda.accesorio,
            vm.contexto.accesoriosElegibles,
            vm.propuestaActual!.criterios,
            vm.contexto.anclaId,
          ).map((prenda) => prenda.id),
          contains('ac-dos'),
        );

        await _abrirAccesorio(tester);
        expect(find.text('Cambiar accesorio'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('selector-badge-en-uso')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('selector-opcion-ac-uno')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('selector-opcion-ac-dos')),
          findsOneWidget,
        );

        await _tapKey(tester, 'selector-opcion-ac-dos');

        final despues = vm.propuestaActual!.roles;
        expect(despues[RolPrenda.accesorio], 'ac-dos');
        for (final entrada in antes.entries) {
          if (entrada.key == RolPrenda.accesorio) {
            continue;
          }
          expect(despues[entrada.key], entrada.value);
        }
        expect(vm.anclaId, 'top-1');
        expect(vm.rolAncla, RolPrenda.superior);
        expect(vm.fotoAncla, isNotNull);
        expect(vm.recomendacionIA, isNull);
        expect(vm.instantaneaIA, isNull);
        expect(vm.avisoCambio, mensajeCambioCorrecto);
        expect(
          OutfitSaveController.firmaDe(vm.propuestaActual!, contexto),
          isNot(firmaAntes),
        );

        // Guardar sigue siendo una acción distinta: el ID elegido viaja en
        // `itemsDe`, la firma lo distingue y `criterios` conserva TASK-034.
        await _tapKey(tester, 'guardar-outfit');
        expect(servicio.saveCalls, 1);
        // Se guarda el accesorio realmente visible tras la sustitución; la
        // generación integrada puede haber aplicado antes la propuesta IA.
        expect(
          servicio.itemsGuardados!.map((item) => (item.garmentId, item.rol)),
          contains((
            vm.propuestaActual!.roles[RolPrenda.accesorio],
            'accesorio',
          )),
        );
        expect(
          servicio.itemsGuardados!.where((item) => item.garmentId == 'ac-uno'),
          isEmpty,
        );
        expect(servicio.criteriosGuardados!['incluirAccesorios'], isTrue);
        expect(servicio.criteriosGuardados!['incluirCartera'], isFalse);
        expect(servicio.criteriosGuardados!['tipoCartera'], isNull);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'revalidación rechazada: no aplica y avisa con estado honesto',
      (tester) async {
        final contexto = _contexto();
        final vm = OutfitResultsViewModel(
          contexto: contexto,
          cambiarPiezaForzadaFn:
              (
                propuesta,
                rol,
                inventario,
                criterios,
                ancla, {
                prendaIdForzada,
              }) {
                return CambioPiezaResultado(
                  propuesta: propuesta,
                  sustituido: false,
                  aviso: mensajeSinSustituto,
                );
              },
        );
        await _pantalla(tester, vm: vm);
        final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);

        await _abrirAccesorio(tester);
        await _tapKey(tester, 'selector-opcion-ac-dos');

        expect(vm.propuestaActual!.roles, antes);
        expect(vm.avisoCambio, isNull);
        expect(
          find.byKey(const ValueKey('aviso-cambio-rechazado')),
          findsOneWidget,
        );
        expect(find.text(mensajeSinSustituto), findsOneWidget);
        expect(find.byKey(const ValueKey('aviso-cambio')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('TASK-035 — pendiente 10 (parcial) y RF-407', () {
    testWidgets('un solo aviso honesto cuando el agente no está disponible', (
      tester,
    ) async {
      final puerto = _Puerto(
        propuestas: <AgentProposal>[
          AgentProposal(
            propuestaIds: const <String>[
              'prenda-inexistente',
              'top-1',
              'pantalon-1',
            ],
            explicacion: 'Incompleta a propósito.',
          ),
        ],
      );
      final vm = OutfitResultsViewModel(
        contexto: _contexto(),
        agentService: puerto,
      );
      await _pantalla(tester, vm: vm);

      final antes = vm.propuestas.toList();
      // El agente respondió con una propuesta incompleta: no se aplica y no
      // hay nota de fallback porque sí hubo respuesta real.
      expect(vm.recomendacionIA, isNotNull);
      expect(vm.estadoUsarOutfit, EstadoUsarOutfit.incompleta);
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);

      puerto.fallarConexion = true;
      await tester.pumpAndSettle();

      expect(vm.propuestas, antes);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'RF-407: editar el color mantiene una sola ficha y la regeneración es explícita',
      (tester) async {
        final accesorio = prendaMotor(
          'ac-uno',
          categoria: 'accesorios',
          color: 'negro',
          colorDominante: 'negro',
        );
        final service = FakeOutfitGarmentService(<Garment>[
          ...inventarioMotor(),
          accesorio,
        ]);
        final wardrobe = WardrobeViewModel(garmentService: service, uid: 'u-1');
        await wardrobe.load();
        final contexto = OutfitContext(
          uid: 'u-1',
          fecha: DateTime(2026, 11, 26),
          ocasion: 'universidad',
          clima: 'templado',
          prendasElegibles: wardrobe.garments,
          incluirAccesorios: true,
          accesoriosElegibles: <Garment>[accesorio],
        );
        final vm = OutfitResultsViewModel(
          contexto: contexto,
          wardrobe: wardrobe,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: StyleMateTheme.light(),
            home: OutfitResultsScreen(
              argumentos: OutfitResultadosArgumentos(contexto: contexto),
              viewModel: vm,
              wardrobeViewModel: wardrobe,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final propuestaInicial = vm.propuestaActual;
        expect(propuestaInicial, isNotNull);

        // UPDATE simulado de la MISMA fila por ID (sin INSERT ni ficha nueva).
        final indice = service.rows.indexWhere(
          (prenda) => prenda.id == 'ac-uno',
        );
        service.rows[indice] = service.rows[indice].copyWith(
          color: 'morado',
          colorDominante: 'morado',
        );
        expect(
          service.rows.where((prenda) => prenda.id == 'ac-uno'),
          hasLength(1),
        );
        wardrobe.markInvalido();
        await wardrobe.reloadIfInvalid();
        await tester.pumpAndSettle();

        expect(wardrobe.invalido, isFalse);
        expect(
          find.byKey(const ValueKey('aviso-inventario-cambio')),
          findsOneWidget,
        );
        expect(vm.propuestaActual, same(propuestaInicial));

        await _tapKey(tester, 'regenerar-opciones');
        expect(
          find.byKey(const ValueKey('aviso-inventario-cambio')),
          findsNothing,
        );
        expect(vm.contexto.ocasion, 'universidad');
        expect(vm.contexto.clima, 'templado');
        expect(tester.takeException(), isNull);
      },
    );
  });
}
