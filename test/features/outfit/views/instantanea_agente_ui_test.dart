import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart'
    show CambiadorPieza, CambioPiezaResultado;
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// TASK-020 (corrección de estado): evidencia de interfaz de que la tarjeta
/// del asistente no sigue al outfit principal al usar «Cambiar esta prenda».
class _Puerto implements AgentRecommendationPort {
  _Puerto(this.ids);

  @override
  Future<bool> undoFeedback() async => false;

  final List<String> ids;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async => AgentRecommendation(
    propuestas: <AgentProposal>[
      AgentProposal(propuestaIds: ids, explicacion: 'Elegida con tus prendas.'),
    ],
    explicacion: 'Sugerencias calculadas con tus prendas y tus valoraciones.',
  );

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async => true;

  @override
  Future<bool> resetPreferences() async => true;
}

Garment _prenda(String id, String categoria, String etiqueta) => Garment(
  id: id,
  photoPath: 'u-1/$id.jpg',
  categoria: categoria,
  nombreEtiqueta: etiqueta,
  photoUrl: 'https://fotos.stylemate.test/$id.jpg',
  createdAt: DateTime(2026),
);

OutfitContext _contexto() => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: <Garment>[
    _prenda('top-rosa', 'blusas-tops', 'Blusa rosa'),
    _prenda('top-azul', 'blusas-tops', 'Blusa azul'),
    _prenda('pantalon-1', 'pantalones', 'Pantalón beige'),
    _prenda('z-tenis', 'calzado', 'Tenis blancos'),
  ],
);

CambiadorPieza _cambioSuperior(String nuevoId) =>
    (
      OutfitProposal propuesta,
      RolPrenda rol,
      List<Garment> inventario,
      CriteriosOutfit criterios,
      String? anclaId,
    ) {
      final roles = Map<RolPrenda, String>.from(propuesta.roles);
      if (propuesta.roles.containsKey(rol)) {
        roles[rol] = nuevoId;
      }
      return CambioPiezaResultado(
        propuesta: OutfitProposal(
          id: propuesta.id,
          roles: roles,
          fechaCivil: propuesta.fechaCivil,
          criterios: propuesta.criterios,
          versionReglas: propuesta.versionReglas,
          semilla: propuesta.semilla,
          puntaje: propuesta.puntaje,
          explicacion: propuesta.explicacion,
          compatibilidadClima: propuesta.compatibilidadClima,
        ),
        sustituido: true,
        aviso: 'Prenda cambiada.',
      );
    };

/// TASK-024/Fase B: la interfaz usa la sustitución con ID forzado; se inyecta
/// el mismo resultado controlado para que la prueba siga siendo determinista.
CambioPiezaResultado _cambioSuperiorForzado(
  OutfitProposal propuesta,
  RolPrenda rol,
  List<Garment> inventario,
  CriteriosOutfit criterios,
  String? anclaId, {
  String? prendaIdForzada,
}) =>
    _cambioSuperior('top-azul')(propuesta, rol, inventario, criterios, anclaId);

Future<OutfitResultsViewModel> _abrir(
  WidgetTester tester,
  _Puerto puerto,
) async {
  final vm = OutfitResultsViewModel(
    contexto: _contexto(),
    agentService: puerto,
    cambiarPiezaFn: _cambioSuperior('top-azul'),
    cambiarPiezaForzadaFn: _cambioSuperiorForzado,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: OutfitResultsScreen(
        argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
        viewModel: vm,
      ),
    ),
  );
  await tester.pumpAndSettle();
  final boton = find.byKey(const ValueKey('toggle-por-que'));
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
  return vm;
}

List<String> _fotosDe(WidgetTester tester, Finder tarjeta) => tester
    .widgetList<CachedNetworkImage>(
      find.descendant(of: tarjeta, matching: find.byType(CachedNetworkImage)),
    )
    .map((widget) => widget.imageUrl)
    .toList();

void main() {
  testWidgets(
    'la tarjeta del agente conserva blusa rosa al cambiar la prenda del outfit',
    (tester) async {
      final vm = await _abrir(
        tester,
        _Puerto(const <String>['top-rosa', 'pantalon-1', 'z-tenis']),
      );

      final tarjeta = find.byKey(const ValueKey('sugerencia-asistente-0'));
      expect(tarjeta, findsOneWidget);
      expect(
        find.descendant(of: tarjeta, matching: find.text('Blusa rosa')),
        findsOneWidget,
      );
      final fotosAntes = _fotosDe(tester, tarjeta);
      expect(fotosAntes, contains('https://fotos.stylemate.test/top-rosa.jpg'));

      final cambiar = find.byKey(const ValueKey('cambiar-prenda-superior'));
      expect(cambiar, findsOneWidget);
      await tester.ensureVisible(cambiar);
      await tester.tap(cambiar);
      await tester.pumpAndSettle();

      // TASK-024/Fase B: se elige una alternativa del panel visual. El ID
      // forzado inyectado garantiza que la pieza final siga siendo top-azul.
      final opcion = vm.alternativasDelRol(RolPrenda.superior).first;
      await tester.tap(
        find.byKey(ValueKey<String>('selector-opcion-${opcion.id}')),
      );
      await tester.pumpAndSettle();

      // El outfit principal sí cambió, pero la tarjeta del agente no.
      expect(vm.propuestaActual!.roles[RolPrenda.superior], 'top-azul');
      expect(find.text('Blusa azul'), findsOneWidget);
      expect(
        find.descendant(of: tarjeta, matching: find.text('Blusa rosa')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tarjeta, matching: find.text('Blusa azul')),
        findsNothing,
      );
      expect(_fotosDe(tester, tarjeta), fotosAntes);
    },
  );
}
