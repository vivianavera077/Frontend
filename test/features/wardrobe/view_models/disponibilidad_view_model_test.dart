import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/disponibilidad_view_model.dart';

class _Service extends GarmentService {
  _Service({this.error});

  final Object? error;
  Completer<void>? gate;
  int calls = 0;
  String? lastValor;
  String? lastUid;
  String? lastId;

  @override
  Future<List<Garment>> listMine(String uid) async => const <Garment>[];

  @override
  Future<PreparedPhoto> storePhoto({
    required String uid,
    required String localPath,
    required String extension,
  }) => throw UnimplementedError();

  @override
  Future<Garment> setDisponibilidad({
    required String uid,
    required String id,
    required String valor,
  }) async {
    calls++;
    lastUid = uid;
    lastId = id;
    lastValor = valor;
    if (gate != null) {
      await gate!.future;
    }
    if (error != null) {
      throw error!;
    }
    // La UPDATE real no devuelve URL firmada: el fake la omite a propósito.
    return Garment(
      id: id,
      photoPath: 'uid/g.jpg',
      categoria: 'faldas',
      createdAt: DateTime(2026),
      disponibilidad: valor,
    );
  }
}

Garment _garment({
  String? photoUrl,
  String estado = Disponibilidad.disponible,
}) => Garment(
  id: 'g-1',
  photoPath: 'uid/g.jpg',
  categoria: 'faldas',
  createdAt: DateTime(2026),
  photoUrl: photoUrl,
  disponibilidad: estado,
);

void main() {
  test('cambiar normaliza, conserva la URL firmada y notifica', () async {
    final service = _Service();
    Garment? updated;
    final vm = DisponibilidadViewModel(
      garmentService: service,
      uid: 'uid-sesion',
      initialGarment: _garment(photoUrl: 'https://firmado'),
      onUpdated: (g) => updated = g,
    );

    expect(await vm.cambiar('En lavandería'), isTrue);
    expect(service.lastUid, 'uid-sesion');
    expect(service.lastId, 'g-1');
    expect(service.lastValor, 'lavanderia');
    expect(vm.valor, Disponibilidad.lavanderia);
    expect(vm.etiqueta, 'En lavandería');
    expect(vm.garment.photoUrl, 'https://firmado');
    expect(updated, isNotNull);
  });

  test('el mismo estado y un valor inválido no escriben', () async {
    final service = _Service();
    final vm = DisponibilidadViewModel(
      garmentService: service,
      uid: 'u',
      initialGarment: _garment(),
    );
    expect(await vm.cambiar('disponible'), isTrue);
    expect(service.calls, 0);

    expect(await vm.cambiar('otro'), isFalse);
    expect(service.calls, 0);
    expect(vm.hasError, isTrue);
    expect(vm.errorMessage, WardrobeMessages.disponibilidadInvalida);
    expect(vm.valor, Disponibilidad.disponible);
  });

  test('doble envío durante la carga se ignora', () async {
    final service = _Service()..gate = Completer<void>();
    final vm = DisponibilidadViewModel(
      garmentService: service,
      uid: 'u',
      initialGarment: _garment(),
    );
    final first = vm.cambiar('prestada');
    expect(vm.isLoading, isTrue);
    expect(await vm.cambiar('lavanderia'), isFalse);
    service.gate!.complete();
    await first;
    expect(service.calls, 1);
    expect(vm.valor, Disponibilidad.prestada);
  });

  test('fallo conserva el estado anterior y expone el mensaje', () async {
    final vm = DisponibilidadViewModel(
      garmentService: _Service(error: Exception('sin red')),
      uid: 'u',
      initialGarment: _garment(estado: Disponibilidad.prestada),
    );
    expect(await vm.cambiar('lavanderia'), isFalse);
    expect(vm.valor, Disponibilidad.prestada);
    expect(vm.hasError, isTrue);
    expect(vm.errorMessage, WardrobeMessages.disponibilidadError);
  });
}
