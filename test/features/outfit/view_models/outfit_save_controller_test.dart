import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/view_models/outfit_save_controller.dart';

import '../support/fake_saved_outfit_service.dart';

void main() {
  test('items se construyen con IDs reales y rol; sin fotos', () {
    final propuesta = propuestaDePrueba();
    final items = OutfitSaveController.itemsDe(propuesta);

    expect(items.map((e) => e.garmentId), <String>[
      'g-top',
      'g-pantalon',
      'g-zapato',
    ]);
    expect(items.map((e) => e.rol), <String>[
      'superior',
      'inferior',
      'calzado',
    ]);
    expect(items.toString(), isNot(contains('http')));
  });

  test('guardar una vez deja estado guardado y deshabilita el botón', () async {
    final servicio = FakeSavedOutfitService();
    final control = OutfitSaveController(service: servicio, uid: 'u-1');
    final propuesta = propuestaDePrueba();
    final contexto = contextoDePrueba();

    expect(control.habilitado, isTrue);
    await control.guardar(propuesta: propuesta, contexto: contexto);

    expect(control.estado, EstadoGuardado.guardado);
    expect(control.habilitado, isFalse);
    expect(servicio.saveCalls, 1);
    expect(servicio.ultimoUid, 'u-1');
    expect(servicio.fechaGuardada, '2026-11-22');
    expect(servicio.criteriosGuardados!['ocasion'], 'universidad');
    expect(servicio.sugerenciasGuardadas!['explicacion'], 'Conjunto de prueba');
    expect(servicio.itemsGuardados, OutfitSaveController.itemsDe(propuesta));
  });

  test('anti-doble guardado: misma firma + criterios no reinserta', () async {
    final servicio = FakeSavedOutfitService();
    final control = OutfitSaveController(service: servicio, uid: 'u-1');
    final propuesta = propuestaDePrueba();
    final contexto = contextoDePrueba();

    await control.guardar(propuesta: propuesta, contexto: contexto);
    await control.guardar(propuesta: propuesta, contexto: contexto);
    await control.guardar(propuesta: propuesta, contexto: contexto);

    expect(servicio.saveCalls, 1);
    expect(control.estado, EstadoGuardado.guardado);
  });

  test('error permite reintentar y el reintento sí guarda', () async {
    final servicio = FakeSavedOutfitService(
      fallo: const SavedOutfitServiceException('Sin conexión'),
    );
    final control = OutfitSaveController(service: servicio, uid: 'u-1');
    final propuesta = propuestaDePrueba();
    final contexto = contextoDePrueba();

    await control.guardar(propuesta: propuesta, contexto: contexto);
    expect(control.estado, EstadoGuardado.error);
    expect(control.mensajeError, 'Sin conexión');
    expect(control.habilitado, isTrue);

    servicio.fallo = null;
    await control.guardar(propuesta: propuesta, contexto: contexto);
    expect(control.estado, EstadoGuardado.guardado);
    expect(servicio.saveCalls, 2);
  });

  test('firma cambia con criterios distintos', () {
    final propuesta = propuestaDePrueba();
    final contexto = contextoDePrueba();
    final firma = OutfitSaveController.firmaDe(propuesta, contexto);
    final otra = OutfitProposal(
      id: 'p-2',
      roles: propuesta.roles,
      fechaCivil: propuesta.fechaCivil,
      criterios: const CriteriosOutfit(
        ocasion: 'universidad',
        clima: 'frio',
        calzadoSolicitado: 'tenis',
        estilo: 'casual',
      ),
      versionReglas: 1,
      semilla: 1,
      puntaje: 10,
      explicacion: 'Conjunto de prueba',
      compatibilidadClima: CompatibilidadClima.compatible,
    );
    expect(OutfitSaveController.firmaDe(otra, contexto), isNot(firma));
  });
}
