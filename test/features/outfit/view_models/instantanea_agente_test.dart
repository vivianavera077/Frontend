import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/data/agent_recommendation_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart'
    show CambiadorPieza, CambioPiezaResultado;
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_results_view_model.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';

/// TASK-020 (corrección de estado): la tarjeta del asistente debe conservar
/// su propia instantánea aunque el outfit principal cambie. Sin red, sin BD
/// y sin dispositivo: todas las prendas y respuestas son controladas.
class _Puerto implements AgentRecommendationPort {
  _Puerto(this._ids);

  @override
  Future<bool> undoFeedback() async => false;

  List<String> _ids;
  int llamadas = 0;
  List<String>? ultimosLocales;
  int feedback = 0;
  int resets = 0;

  void responderCon(List<String> ids) => _ids = ids;

  @override
  Future<AgentRecommendation?> recommend({
    required Map<String, dynamic> contexto,
  }) async {
    llamadas++;
    ultimosLocales = (contexto['prendasActuales'] as List?)
        ?.map((id) => id.toString())
        .toList();
    return AgentRecommendation(
      propuestas: <AgentProposal>[
        AgentProposal(
          propuestaIds: List<String>.unmodifiable(_ids),
          explicacion: 'Elegida con tus prendas.',
        ),
      ],
      explicacion: 'Sugerencias calculadas con tus prendas y tus valoraciones.',
    );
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
  String categoria,
  String etiqueta, {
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

List<Garment> _inventario() => <Garment>[
  _prenda('top-rosa', 'blusas-tops', 'Blusa rosa'),
  _prenda('top-azul', 'blusas-tops', 'Blusa azul'),
  _prenda('pantalon-1', 'pantalones', 'Pantalón beige'),
  _prenda('z-tenis', 'calzado', 'Tenis blancos', subcategoria: 'tenis'),
];

OutfitContext _contexto(List<Garment> prendas) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: prendas,
);

/// Sustitución inyectable: cambia solo el rol pedido, sin tocar el motor.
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

Future<OutfitResultsViewModel> _vm(
  _Puerto puerto, {
  WardrobeViewModel? wardrobe,
}) async {
  final vm = OutfitResultsViewModel(
    contexto: _contexto(_inventario()),
    agentService: puerto,
    wardrobe: wardrobe,
    cambiarPiezaFn: _cambioSuperior('top-azul'),
  );
  await vm.generar();
  return vm;
}

void main() {
  group('TASK-020 — instantánea inmutable de la recomendación', () {
    test('cambiar pieza conserva IDs, nombre y foto del agente', () async {
      final puerto = _Puerto(const <String>[
        'top-rosa',
        'pantalon-1',
        'z-tenis',
      ]);
      final vm = await _vm(puerto);
      addTearDown(vm.dispose);
      expect(vm.estado, EstadoResultados.listo);

      await vm.mejorarConAsistente();
      final respuesta = vm.recomendacionIA;
      final instantanea = vm.instantaneaIA;
      expect(respuesta, isNotNull);
      expect(instantanea, isNotNull);
      final rosa = instantanea!.propuestas.first.items.first;
      expect(rosa.id, 'top-rosa');
      expect(rosa.nombre, 'Blusa rosa');
      expect(rosa.fotoUrl, 'https://fotos.stylemate.test/top-rosa.jpg');
      expect(vm.fotoDe('top-rosa'), rosa.fotoUrl);

      vm.cambiarPiezaDelRol(RolPrenda.superior);

      expect(vm.propuestaActual!.roles[RolPrenda.superior], 'top-azul');
      expect(identical(vm.recomendacionIA, respuesta), isTrue);
      expect(identical(vm.instantaneaIA, instantanea), isTrue);
      final congelada = vm.instantaneaIA!.propuestas.first;
      expect(congelada.propuestaIds, contains('top-rosa'));
      expect(congelada.items.first.nombre, 'Blusa rosa');
      expect(
        congelada.items.first.fotoUrl,
        'https://fotos.stylemate.test/top-rosa.jpg',
      );
      expect(congelada.firmaLocalOriginal, isNotEmpty);
      expect(puerto.llamadas, 1);
    });

    test(
      'siguiente, reproducir, feedback y reset no tocan la instantánea',
      () async {
        final puerto = _Puerto(const <String>[
          'top-rosa',
          'pantalon-1',
          'z-tenis',
        ]);
        final vm = await _vm(puerto);
        addTearDown(vm.dispose);
        await vm.mejorarConAsistente();
        final respuesta = vm.recomendacionIA;
        final instantanea = vm.instantaneaIA;

        vm.siguiente();
        expect(identical(vm.instantaneaIA, instantanea), isTrue);
        await vm.reproducir();
        expect(identical(vm.recomendacionIA, respuesta), isTrue);
        expect(identical(vm.instantaneaIA, instantanea), isTrue);
        await vm.valorarAsistente(1);
        expect(identical(vm.instantaneaIA, instantanea), isTrue);
        await vm.restablecerPreferencias();
        expect(identical(vm.instantaneaIA, instantanea), isTrue);
        vm.cambiarPiezaDelRol(RolPrenda.superior);
        expect(identical(vm.instantaneaIA, instantanea), isTrue);
        expect(puerto.llamadas, 1);
        expect(puerto.feedback, 1);
        expect(puerto.resets, 1);
      },
    );

    test('Actualizar sugerencias sí reemplaza la instantánea', () async {
      final puerto = _Puerto(const <String>[
        'top-rosa',
        'pantalon-1',
        'z-tenis',
      ]);
      final vm = await _vm(puerto);
      addTearDown(vm.dispose);
      await vm.mejorarConAsistente();
      final antes = vm.instantaneaIA;
      expect(antes!.propuestas.first.items.first.nombre, 'Blusa rosa');

      puerto.responderCon(const <String>['top-azul', 'pantalon-1', 'z-tenis']);
      await vm.actualizarSugerencias();

      expect(puerto.llamadas, 2);
      expect(identical(vm.instantaneaIA, antes), isFalse);
      final azul = vm.instantaneaIA!.propuestas.first.items.first;
      expect(azul.nombre, 'Blusa azul');
      expect(azul.fotoUrl, 'https://fotos.stylemate.test/top-azul.jpg');
    });

    test('aviso si una prenda recomendada deja de estar disponible', () async {
      final servicio = FakeOutfitGarmentService(_inventario());
      final wardrobe = WardrobeViewModel(garmentService: servicio, uid: 'u-1');
      await wardrobe.load();
      final puerto = _Puerto(const <String>[
        'top-rosa',
        'pantalon-1',
        'z-tenis',
      ]);
      final vm = await _vm(puerto, wardrobe: wardrobe);
      addTearDown(vm.dispose);
      await vm.mejorarConAsistente();
      final antes = vm.instantaneaIA;
      expect(vm.avisoSugerencias, isNull);

      servicio.rows.removeWhere((prenda) => prenda.id == 'top-rosa');
      await wardrobe.load();

      expect(
        vm.avisoSugerencias,
        'Una prenda de tus sugerencias ya no está disponible. '
        'Actualiza para ver nuevas opciones.',
      );
      expect(identical(vm.instantaneaIA, antes), isTrue);
      expect(
        vm.instantaneaIA!.propuestas.first.items.first.nombre,
        'Blusa rosa',
      );
      expect(vm.puedeActualizar, isTrue);
    });
  });
}
