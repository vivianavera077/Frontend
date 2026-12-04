import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// TASK-025/Fase C: interfaz de P19 con agente y fotos totalmente falsos.
class _Puerto implements AgentRecommendationPort {
  _Puerto(this._construir);

  final List<AgentProposal> Function(List<String> locales) _construir;
  List<String> locales = const <String>[];

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    locales =
        (contexto['prendasActuales'] as List?)
            ?.map((id) => id.toString())
            .toList() ??
        const <String>[];
    return AgentRecommendation(
      propuestas: _construir(locales),
      explicacion: 'Sugerencias calculadas con tus prendas.',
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

Garment _prenda(
  String id,
  String categoria, {
  String? etiqueta,
  String? subcategoria,
}) => Garment(
  id: id,
  photoPath: 'u-1/$id.jpg',
  categoria: categoria,
  subcategoria: subcategoria,
  nombreEtiqueta: etiqueta,
  photoUrl: 'https://fotos.stylemate.test/$id.jpg',
  createdAt: DateTime(2026),
);

String _otroCalzado(List<String> locales) =>
    locales.contains('z-tenis') ? 'z-tenis-2' : 'z-tenis';

OutfitContext _contexto() => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  ocasion: 'universidad',
  clima: 'templado',
  anclaId: 'top',
  prendasElegibles: <Garment>[
    _prenda('top', 'blusas-tops', etiqueta: 'Blusa ancla'),
    _prenda('pantalon', 'pantalones', etiqueta: 'Pantalón beige'),
    _prenda(
      'z-tenis',
      'calzado',
      etiqueta: 'Tenis blancos',
      subcategoria: 'tenis',
    ),
    _prenda(
      'z-tenis-2',
      'calzado',
      etiqueta: 'Tenis de repuesto',
      subcategoria: 'tenis',
    ),
    _prenda('top-2', 'blusas-tops', etiqueta: 'Otra blusa'),
  ],
);

Future<OutfitResultsViewModel> _abrir(
  WidgetTester tester,
  _Puerto puerto, {
  bool disableAnimations = false,
}) async {
  final vm = OutfitResultsViewModel(
    contexto: _contexto(),
    agentService: puerto,
  );
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: MaterialApp(
        theme: StyleMateTheme.light(),
        home: OutfitResultsScreen(
          argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
          viewModel: vm,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(vm.estado, EstadoResultados.listo);
  final boton = find.byKey(const ValueKey('toggle-por-que'));
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
  expect(vm.instantaneaIA, isNotNull);
  return vm;
}

Future<void> _pulsarUsar(WidgetTester tester, int indice) async {
  final boton = find.byKey(ValueKey('usar-outfit-$indice'));
  await tester.ensureVisible(boton);
  await tester.pumpAndSettle();
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

void main() {
  group('TASK-025/Fase C — P19 «Usar este outfit» en la interfaz', () {
    testWidgets('un único botón por tarjeta, sin duplicar acciones previas', (
      tester,
    ) async {
      final puerto = _Puerto(
        (locales) => <AgentProposal>[
          AgentProposal(
            propuestaIds: <String>[
              ...locales.where((id) => !id.startsWith('z-')),
              _otroCalzado(locales),
            ],
            explicacion: 'Sugerencia de prueba.',
          ),
        ],
      );
      final vm = await _abrir(tester, puerto);

      expect(
        find.byKey(const ValueKey('explicacion-asistente-ia')),
        findsOneWidget,
      );
      expect(find.text('¿Por qué este look?'), findsOneWidget);
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
      expect(find.text('Cambiar esta prenda'), findsWidgets);
      expect(find.text('Restablecer'), findsOneWidget);
      expect(find.text('Guardar look'), findsOneWidget);
      expect(find.text('Deshacer'), findsOneWidget);
      // Objetivo táctil ≥48 px y etiqueta accesible exacta.
      expect(
        tester.getSize(find.byKey(const ValueKey('toggle-por-que'))).height,
        greaterThanOrEqualTo(48),
      );
      expect(
        find.bySemanticsLabel(RegExp('¿Por qué este look\\?')),
        findsWidgets,
      );
      // Contrato v6: la generación aplica la propuesta del agente, por lo que
      // el estado ya es «aplicado» al abrir P19.
      expect(
        vm.estadoUsarOutfit,
        anyOf(EstadoUsarOutfit.aplicado, EstadoUsarOutfit.yaAplicado),
      );
    });

    testWidgets('aplica la propuesta, muestra el aviso y conserva la tarjeta', (
      tester,
    ) async {
      final puerto = _Puerto(
        (locales) => <AgentProposal>[
          AgentProposal(
            propuestaIds: <String>[
              ...locales.where((id) => !id.startsWith('z-')),
              _otroCalzado(locales),
            ],
            explicacion: 'Sugerencia de prueba.',
          ),
        ],
      );
      final vm = await _abrir(tester, puerto);
      final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);
      final tarjetaAgente = find.byKey(
        const ValueKey('explicacion-asistente-ia'),
      );
      Finder fotosDeLaTarjeta() => find.descendant(
        of: tarjetaAgente,
        matching: find.byType(CachedNetworkImage),
      );
      final fotosAntes = tester
          .widgetList<CachedNetworkImage>(fotosDeLaTarjeta())
          .map((w) => w.imageUrl)
          .toList();

      await _pulsarUsar(tester, 0);

      // Contrato v6: la generación ya aplicó la propuesta del agente; volver
      // a pulsarla es una reafirmación, no un doble cambio.
      expect(
        vm.estadoUsarOutfit,
        anyOf(EstadoUsarOutfit.aplicado, EstadoUsarOutfit.yaAplicado),
      );
      expect(
        find.text('Este outfit ya está en uso. No hicimos ningún cambio.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('aviso-usar-outfit-0')), findsOneWidget);
      expect(vm.propuestaActual!.roles[RolPrenda.superior], 'top');
      expect(
        vm.propuestaActual!.roles[RolPrenda.calzado],
        _otroCalzado(puerto.locales),
      );
      expect(
        vm.propuestaActual!.roles[RolPrenda.inferior],
        antes[RolPrenda.inferior],
      );
      // La tarjeta del agente no se recarga: mismas fotos y nombres congelados.
      expect(
        tester
            .widgetList<CachedNetworkImage>(fotosDeLaTarjeta())
            .map((w) => w.imageUrl)
            .toList(),
        fotosAntes,
      );
      expect(
        find.byKey(const ValueKey('explicacion-asistente-ia')),
        findsOneWidget,
      );
      expect(find.text('¿Por qué este look?'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('reintentar-usar-outfit-0')),
        findsNothing,
      );
    });

    testWidgets('aviso de ancla incompatible se muestra solo en su tarjeta', (
      tester,
    ) async {
      final puerto = _Puerto(
        (locales) => <AgentProposal>[
          AgentProposal(
            propuestaIds: <String>[
              ...locales.where((id) => id != 'top'),
              'top-2',
              'z-tenis-2',
            ],
            explicacion: 'Sugerencia con otra prenda principal.',
          ),
          AgentProposal(
            propuestaIds: <String>[
              ...locales.where((id) => !id.startsWith('z-')),
              _otroCalzado(locales),
            ],
            explicacion: 'Sugerencia válida.',
          ),
        ],
      );
      final vm = await _abrir(tester, puerto);
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
      final antes = Map<RolPrenda, String>.from(vm.propuestaActual!.roles);

      await _pulsarUsar(tester, 0);

      expect(
        find.text(
          'La prenda principal que elegiste no coincide con esta sugerencia. '
          'No aplicamos nada y tu outfit sigue igual.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('aviso-usar-outfit-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('aviso-usar-outfit-1')), findsNothing);
      expect(vm.propuestaActual!.roles, antes);
      expect(
        find.byKey(const ValueKey('reintentar-usar-outfit-0')),
        findsNothing,
      );
    });

    testWidgets('el botón no aparece dentro del selector de Fase B', (
      tester,
    ) async {
      final puerto = _Puerto(
        (locales) => <AgentProposal>[
          AgentProposal(
            propuestaIds: <String>[
              ...locales.where((id) => !id.startsWith('z-')),
              _otroCalzado(locales),
            ],
            explicacion: 'Sugerencia de prueba.',
          ),
        ],
      );
      await _abrir(tester, puerto);

      final cambiar = find.byKey(const ValueKey('cambiar-prenda-calzado'));
      await tester.ensureVisible(cambiar);
      await tester.tap(cambiar);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('selector-titulo')), findsOneWidget);
      expect(find.byKey(const ValueKey('selector-cuadricula')), findsOneWidget);
      expect(find.text('¿Por qué este look?'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('selector-titulo')),
          matching: find.text('¿Por qué este look?'),
        ),
        findsNothing,
      );
      // Escape cierra el selector sin cambios (mismo contrato que Fase B).
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('selector-cuadricula')), findsNothing);
    });

    testWidgets('con animaciones desactivadas el flujo sigue disponible', (
      tester,
    ) async {
      final puerto = _Puerto(
        (locales) => <AgentProposal>[
          AgentProposal(
            propuestaIds: <String>[
              ...locales.where((id) => !id.startsWith('z-')),
              _otroCalzado(locales),
            ],
            explicacion: 'Sugerencia de prueba.',
          ),
        ],
      );
      final vm = await _abrir(tester, puerto, disableAnimations: true);

      await _pulsarUsar(tester, 0);

      // Contrato v6: la generación ya aplicó la propuesta del agente; volver
      // a pulsarla es una reafirmación, no un doble cambio.
      expect(
        vm.estadoUsarOutfit,
        anyOf(EstadoUsarOutfit.aplicado, EstadoUsarOutfit.yaAplicado),
      );
      expect(
        find.text('Este outfit ya está en uso. No hicimos ningún cambio.'),
        findsOneWidget,
      );
    });
  });
}
