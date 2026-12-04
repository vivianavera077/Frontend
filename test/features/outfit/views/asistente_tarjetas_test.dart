import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Puerto controlado: construye la respuesta a partir de las prendas de la
/// propuesta local que el propio ViewModel envía en el contexto. Así el test
/// decide con precisión cuándo la sugerencia coincide y cuándo es distinta.
class _Puerto implements AgentRecommendationPort {
  _Puerto(this._construir);

  @override
  Future<bool> undoFeedback() async => false;

  final AgentRecommendation? Function(List<String> locales) _construir;

  List<String> locales = const <String>[];
  int feedback = 0;
  int resets = 0;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    locales =
        (contexto['prendasActuales'] as List?)
            ?.map((id) => id.toString())
            .toList() ??
        const <String>[];
    return _construir(locales);
  }

  @override
  Future<bool> sendFeedback({
    required String propuestaId,
    required int valoracion,
    Map<String, dynamic> contexto = const <String, dynamic>{},
  }) async {
    feedback++;
    return true;
  }

  @override
  Future<bool> resetPreferences() async {
    resets++;
    return true;
  }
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

OutfitContext _contexto() => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: <Garment>[
    _prenda('vestido', 'vestidos', etiqueta: 'Vestido midi floral'),
    _prenda('top', 'blusas-tops', etiqueta: 'Blusa de lino'),
    _prenda('pantalon', 'pantalones', etiqueta: 'Pantalón beige'),
    _prenda(
      'tenis',
      'calzado',
      etiqueta: 'Tenis blancos',
      subcategoria: 'tenis',
    ),
    _prenda(
      'tacones',
      'calzado',
      etiqueta: 'Tacones negros',
      subcategoria: 'tacones',
    ),
  ],
  accesoriosElegibles: <Garment>[
    _prenda('pendiente', 'accesorios', etiqueta: 'Pendientes dorados'),
  ],
  // Sin nombre: la tarjeta debe caer a la categoría legible.
  carterasElegibles: <Garment>[_prenda('cartera', 'carteras')],
);

Future<OutfitResultsViewModel> _abrir(
  WidgetTester tester,
  _Puerto puerto, {
  bool showSource = false,
}) async {
  final vm = OutfitResultsViewModel(
    contexto: _contexto(),
    agentService: puerto,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: StyleMateTheme.light(),
      home: OutfitResultsScreen(
        argumentos: OutfitResultadosArgumentos(contexto: vm.contexto),
        viewModel: vm,
        showSourceIndicator: showSource,
      ),
    ),
  );
  await tester.pumpAndSettle();
  if (vm.estado != EstadoResultados.listo) {
    fail(
      'Estado inesperado: ${vm.estado}; faltantes: ${vm.faltantes}; '
      'mensaje: ${vm.mensaje}',
    );
  }
  final boton = find.byKey(const ValueKey('toggle-por-que'));
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
  return vm;
}

AgentRecommendation _respuesta(
  List<String> ids, {
  String explicacion = 'Conjunto formado por tus prendas.',
}) => AgentRecommendation(
  propuestas: <AgentProposal>[
    AgentProposal(propuestaIds: ids, explicacion: explicacion),
  ],
  explicacion:
      'Solo puedes formar una combinación con tu armario actual. '
      'Agrega más prendas para ver alternativas.',
  modeloVersion: 'v1',
);

void main() {
  group('TASK-020 — corrección profesional del panel del asistente', () {
    testWidgets(
      'tarjeta con foto real por ID, nombre y categoría legibles; sin "Opción N"',
      (tester) async {
        final puerto = _Puerto(
          (locales) => _respuesta(<String>[...locales, 'pendiente', 'cartera']),
        );
        final vm = await _abrir(tester, puerto);

        expect(vm.estado, EstadoResultados.listo);
        expect(puerto.locales, isNotEmpty);
        final tarjeta = find.byKey(const ValueKey('sugerencia-asistente-0'));
        expect(tarjeta, findsOneWidget);

        final fotos = tester
            .widgetList<CachedNetworkImage>(
              find.descendant(
                of: tarjeta,
                matching: find.byType(CachedNetworkImage),
              ),
            )
            .map((widget) => widget.imageUrl)
            .toSet();
        expect(
          fotos.contains('https://fotos.stylemate.test/vestido.jpg'),
          isTrue,
          reason: 'foto real resuelta por ID desde el inventario',
        );
        for (final id in <String>[...puerto.locales, 'pendiente', 'cartera']) {
          expect(
            fotos.contains('https://fotos.stylemate.test/$id.jpg'),
            isTrue,
            reason: 'toda prenda propuesta resuelve su foto real por ID',
          );
        }

        expect(
          find.descendant(
            of: tarjeta,
            matching: find.text('Vestido midi floral'),
          ),
          findsOneWidget,
          reason: 'nombreEtiqueta real, no la categoría genérica',
        );
        expect(
          find.descendant(
            of: tarjeta,
            matching: find.text('Pendientes dorados'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: tarjeta, matching: find.text('Carteras')),
          findsWidgets,
          reason: 'sin nombre se cae a la categoría legible',
        );
        expect(find.textContaining('Opción'), findsNothing);
      },
    );

    testWidgets('misma firma que la propuesta local no dibuja otra tarjeta', (
      tester,
    ) async {
      final puerto = _Puerto((locales) => _respuesta(locales));
      await _abrir(tester, puerto);

      expect(puerto.locales, isNotEmpty);
      // Misma firma que la propuesta local: no se dibuja una tarjeta idéntica.
      expect(
        find.byKey(const ValueKey('sugerencia-asistente-0')),
        findsNothing,
      );
      expect(
        find.text(
          'Recomendación local: el asistente no está disponible ahora.',
        ),
        findsNothing,
        reason: 'el agente respondió: no hay aviso de fallback',
      );
      expect(find.byKey(const ValueKey('indicador-origen')), findsNothing);
    });

    testWidgets('explicación honesta del backend, sin IDs ni versión', (
      tester,
    ) async {
      final puerto = _Puerto(
        (locales) => _respuesta(<String>[...locales, 'pendiente']),
      );
      await _abrir(tester, puerto, showSource: true);

      final explicacion = find.byKey(
        const ValueKey('explicacion-asistente-ia'),
      );
      expect(explicacion, findsOneWidget);
      expect(
        tester.widget<Text>(explicacion).data,
        contains('Solo puedes formar una combinación'),
      );
      expect(find.text('v1'), findsNothing);
      expect(find.textContaining('modeloVersion'), findsNothing);
      expect(find.byKey(const ValueKey('indicador-origen')), findsOneWidget);
      expect(find.text('Asistente inteligente'), findsOneWidget);
    });

    testWidgets('un ID ausente del inventario no inventa foto', (tester) async {
      final puerto = _Puerto(
        (locales) => _respuesta(<String>[...locales, 'id-fantasma']),
      );
      await _abrir(tester, puerto);

      final tarjeta = find.byKey(const ValueKey('sugerencia-asistente-0'));
      expect(tarjeta, findsOneWidget);
      expect(
        find.text(
          'Recomendación local: el asistente no está disponible ahora.',
        ),
        findsNothing,
        reason: 'el agente respondió con una propuesta real',
      );
      final urls = tester
          .widgetList<CachedNetworkImage>(
            find.descendant(
              of: tarjeta,
              matching: find.byType(CachedNetworkImage),
            ),
          )
          .map((widget) => widget.imageUrl);
      expect(urls.any((url) => url.contains('id-fantasma')), isFalse);
    });

    testWidgets('feedback y reset siguen intactos', (tester) async {
      final puerto = _Puerto(
        (locales) => _respuesta(<String>[...locales, 'pendiente']),
      );
      await _abrir(tester, puerto);

      final gusta = find.byKey(const ValueKey('valorar-asistente-positivo'));
      await tester.ensureVisible(gusta);
      await tester.tap(gusta);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirmar-valoracion')));
      await tester.pumpAndSettle();
      expect(puerto.feedback, 1);
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);

      final reset = find.byKey(const ValueKey('restablecer-preferencias'));
      await tester.ensureVisible(reset);
      await tester.tap(reset);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('confirmar-reset-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('confirmar-reset-confirm')));
      await tester.pumpAndSettle();
      expect(puerto.resets, 1);
      expect(
        find.byKey(const ValueKey('estado-reset-asistente')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('toggle-por-que')), findsOneWidget);
    });
  });
}
