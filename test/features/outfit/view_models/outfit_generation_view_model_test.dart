import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

import '../support/fake_garment_service.dart';

Future<OutfitGenerationViewModel> _viewModel({
  String uid = 'u-1',
  FakeOutfitGarmentService? service,
}) async {
  final garmentService = service ?? FakeOutfitGarmentService(const []);
  final wardrobe = WardrobeViewModel(garmentService: garmentService, uid: uid);
  await wardrobe.load();
  return OutfitGenerationViewModel(uid: uid, wardrobe: wardrobe);
}

void main() {
  test('ocasión y clima son obligatorios; la fecha no bloquea', () async {
    final vm = await _viewModel();
    expect(vm.puedeContinuar, isFalse);

    final fecha = DateTime(2026, 11, 22, 9, 15);
    vm.setFecha(fecha);
    expect(vm.puedeContinuar, isFalse);

    vm.setOcasion('trabajo');
    expect(vm.puedeContinuar, isFalse);

    vm.setClima('frio');
    expect(vm.puedeContinuar, isTrue);
    expect(vm.contexto.fecha, same(fecha));
    expect(vm.contexto.ocasion, 'trabajo');
    expect(vm.contexto.clima, 'frio');
  });

  test('IDs fuera del catálogo se ignoran: sin texto libre', () async {
    final vm = await _viewModel();
    vm.setOcasion('mi ocasión');
    vm.setClima('frío');
    expect(vm.ocasion, isNull);
    expect(vm.clima, isNull);
    expect(vm.puedeContinuar, isFalse);
  });

  test('elegibles son solo activas y disponibles del UID de sesión', () async {
    final service = FakeOutfitGarmentService([
      prendaDePrueba('activa'),
      prendaDePrueba('lavanderia', disponibilidad: Disponibilidad.lavanderia),
      prendaDePrueba('baja', activa: false),
    ]);
    final vm = await _viewModel(service: service);

    expect(vm.prendasElegibles.map((prenda) => prenda.id).toList(), <String>[
      'activa',
    ]);
    expect(vm.contexto.prendasElegibles, hasLength(1));
  });

  test('falla cerrado si el armario inyectado es de otra cuenta', () async {
    final service = FakeOutfitGarmentService([prendaDePrueba('ajena')]);
    final wardrobe = WardrobeViewModel(garmentService: service, uid: 'otra');
    await wardrobe.load();
    final vm = OutfitGenerationViewModel(uid: 'u-1', wardrobe: wardrobe);

    expect(vm.prendasElegibles, isEmpty);
    expect(vm.contexto.prendasElegibles, isEmpty);
  });

  test('no simula: sin motor, sin red y sin resultados al buscar', () async {
    final service = FakeOutfitGarmentService([prendaDePrueba('a')]);
    final vm = await _viewModel(service: service);
    expect(service.listCalls, 1);

    expect(vm.motorNoDisponible, isTrue);
    vm.buscarOpciones();
    expect(vm.mostrarEstadoMotor, isFalse);

    vm.setOcasion('cita');
    vm.setClima('templado');
    vm.buscarOpciones();
    expect(vm.mostrarEstadoMotor, isTrue);
    expect(service.listCalls, 1);

    vm.editarSeleccion();
    expect(vm.mostrarEstadoMotor, isFalse);
    expect(vm.ocasion, 'cita');
    expect(vm.clima, 'templado');
  });
}
