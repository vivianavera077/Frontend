import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

import '../support/fake_saved_outfit_service.dart';

OutfitProposal _propuesta({
  Map<RolPrenda, String> extras = const <RolPrenda, String>{},
}) => OutfitProposal(
  id: 'p-1',
  roles: <RolPrenda, String>{
    RolPrenda.superior: 'g-top',
    RolPrenda.inferior: 'g-pantalon',
    RolPrenda.calzado: 'g-zapato',
    ...extras,
  },
  fechaCivil: '2026-11-22',
  criterios: const CriteriosOutfit(
    ocasion: 'universidad',
    clima: 'templado',
    calzadoSolicitado: 'tenis',
    estilo: 'casual',
  ),
  versionReglas: 1,
  semilla: 1,
  puntaje: 10,
  explicacion: 'Conjunto de prueba',
  compatibilidadClima: CompatibilidadClima.compatible,
);

OutfitContext _contexto({
  bool incluirAccesorios = false,
  bool incluirCartera = false,
  String? tipoCartera,
  List<String>? ocasiones,
  List<String>? estilos,
  String? patron,
  int maxAccesorios = 1,
  bool? incluirChaqueta,
}) => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: const <Garment>[],
  incluirAccesorios: incluirAccesorios,
  incluirCartera: incluirCartera,
  tipoCartera: tipoCartera,
  ocasiones: ocasiones,
  estilos: estilos,
  patron: patron,
  maxAccesorios: maxAccesorios,
  incluirChaqueta: incluirChaqueta,
);

void main() {
  test(
    'RF-403: criterios guardados incluyen los tres campos del contrato',
    () async {
      final servicio = FakeSavedOutfitService();
      final control = OutfitSaveController(service: servicio, uid: 'u-1');

      await control.guardar(
        propuesta: _propuesta(),
        contexto: _contexto(
          incluirAccesorios: true,
          incluirCartera: true,
          tipoCartera: 'bolso',
        ),
      );

      expect(servicio.saveCalls, 1);
      expect(servicio.criteriosGuardados!['incluirAccesorios'], isTrue);
      expect(servicio.criteriosGuardados!['incluirCartera'], isTrue);
      expect(servicio.criteriosGuardados!['tipoCartera'], 'bolso');
    },
  );

  test(
    'RF-404: firma distingue propuestas que solo difieren en complementos',
    () {
      final contexto = _contexto(incluirAccesorios: true);
      final sinComplemento = OutfitSaveController.firmaDe(
        _propuesta(),
        contexto,
      );
      final conAccesorio = OutfitSaveController.firmaDe(
        _propuesta(
          extras: const <RolPrenda, String>{RolPrenda.accesorio: 'ac-1'},
        ),
        contexto,
      );
      final otroAccesorio = OutfitSaveController.firmaDe(
        _propuesta(
          extras: const <RolPrenda, String>{RolPrenda.accesorio: 'ac-2'},
        ),
        contexto,
      );
      final conCartera = OutfitSaveController.firmaDe(
        _propuesta(
          extras: const <RolPrenda, String>{RolPrenda.cartera: 'ca-1'},
        ),
        _contexto(incluirAccesorios: true, incluirCartera: true),
      );

      expect(conAccesorio, isNot(sinComplemento));
      expect(conAccesorio, isNot(otroAccesorio));
      expect(conCartera, isNot(sinComplemento));
    },
  );

  test('RF-403: banderas y tipo también distinguen la firma', () {
    final propuesta = _propuesta();
    final apagados = OutfitSaveController.firmaDe(propuesta, _contexto());
    final encendidos = OutfitSaveController.firmaDe(
      propuesta,
      _contexto(incluirAccesorios: true),
    );
    final conTipo = OutfitSaveController.firmaDe(
      propuesta,
      _contexto(incluirCartera: true, tipoCartera: 'bolso'),
    );

    expect(encendidos, isNot(apagados));
    expect(conTipo, isNot(apagados));
    expect(OutfitSaveController.firmaDe(propuesta, _contexto()), apagados);
  });

  test(
    'TASK-046: firma y criterios conservan los campos v2 sin migración',
    () async {
      final servicio = FakeSavedOutfitService();
      final control = OutfitSaveController(service: servicio, uid: 'u-1');
      final propuesta = _propuesta();
      final base = _contexto(
        estilos: const <String>['casual'],
        patron: 'floral',
        maxAccesorios: 2,
        incluirChaqueta: true,
      );
      final distinto = _contexto(
        estilos: const <String>['casual', 'formal'],
        patron: 'floral',
        maxAccesorios: 2,
        incluirChaqueta: true,
        ocasiones: const <String>['salida_casual'],
      );

      expect(
        OutfitSaveController.firmaDe(propuesta, distinto),
        isNot(OutfitSaveController.firmaDe(propuesta, base)),
      );

      await control.guardar(propuesta: propuesta, contexto: distinto);
      final guardados = servicio.criteriosGuardados!;
      expect(guardados['ocasion'], 'universidad');
      expect(guardados['estilo'], 'casual');
      expect(guardados['ocasiones'], <String>['salida_casual']);
      expect(guardados['estilos'], <String>['casual', 'formal']);
      expect(guardados['patron'], 'floral');
      expect(guardados['maxAccesorios'], 2);
      expect(guardados['incluirChaqueta'], isTrue);
    },
  );

  test('anti-doble sigue vigente con complementos iguales', () async {
    final servicio = FakeSavedOutfitService();
    final control = OutfitSaveController(service: servicio, uid: 'u-1');
    final propuesta = _propuesta(
      extras: const <RolPrenda, String>{RolPrenda.accesorio: 'ac-1'},
    );
    final contexto = _contexto(incluirAccesorios: true);

    await control.guardar(propuesta: propuesta, contexto: contexto);
    await control.guardar(propuesta: propuesta, contexto: contexto);

    expect(servicio.saveCalls, 1);
    expect(control.estado, EstadoGuardado.guardado);
  });
}
