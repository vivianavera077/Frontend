import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Servicio sin red para probar guardado, listado y P20 con datos controlados.
class FakeSavedOutfitService implements SavedOutfitService {
  FakeSavedOutfitService({
    this.fallo,
    this.falloRemove,
    this.filas = const <SavedOutfit>[],
  });

  Object? fallo;

  /// TASK-025/Fase C: fallo exclusivo del borrado, para no romper la carga.
  Object? falloRemove;
  List<SavedOutfit> filas;

  int saveCalls = 0;
  int listCalls = 0;
  int removeCalls = 0;
  String? ultimoUid;
  String? fechaGuardada;
  Map<String, Object?>? criteriosGuardados;
  Map<String, Object?>? sugerenciasGuardadas;
  List<ItemGuardado>? itemsGuardados;
  String? idEliminado;

  @override
  Future<void> save(
    String uid, {
    required String? fechaCivil,
    required Map<String, Object?> criterios,
    required Map<String, Object?> sugerencias,
    required List<ItemGuardado> items,
  }) async {
    saveCalls++;
    ultimoUid = uid;
    fechaGuardada = fechaCivil;
    criteriosGuardados = criterios;
    sugerenciasGuardadas = sugerencias;
    itemsGuardados = items;
    if (fallo != null) {
      throw fallo!;
    }
  }

  @override
  Future<List<SavedOutfit>> listMine(String uid) async {
    listCalls++;
    ultimoUid = uid;
    if (fallo != null) {
      throw fallo!;
    }
    return filas;
  }

  @override
  Future<void> remove(String id, String uid) async {
    removeCalls++;
    ultimoUid = uid;
    idEliminado = id;
    final error = falloRemove ?? fallo;
    if (error != null) {
      throw error;
    }
  }
}

/// Propuesta controlada con IDs reales de prenda y sin fotos.
OutfitProposal propuestaDePrueba() => OutfitProposal(
  id: 'p-1',
  roles: const <RolPrenda, String>{
    RolPrenda.superior: 'g-top',
    RolPrenda.inferior: 'g-pantalon',
    RolPrenda.calzado: 'g-zapato',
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

OutfitContext contextoDePrueba() => OutfitContext(
  uid: 'u-1',
  fecha: DateTime(2026, 11, 22),
  ocasion: 'universidad',
  clima: 'templado',
  prendasElegibles: const <Garment>[],
);
