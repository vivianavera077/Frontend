import 'package:flutter/foundation.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/outfit/models/maquillaje.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';

/// Falso SOLO de pruebas: nunca se instancia en producción.
class FakeHistoryService implements HistoryService {
  List<ResumenOutfitHistorial> outfits = <ResumenOutfitHistorial>[];
  List<PlanOutfit> planes = <PlanOutfit>[];
  DetalleHistorial? detalle;
  RepeticionInfo repeticion = const RepeticionInfo(
    avisar: false,
    umbralDias: 7,
  );

  int cargarHistorialLlamadas = 0;
  int cargarPlanesLlamadas = 0;
  int detailLlamadas = 0;
  int repeticionLlamadas = 0;
  final List<RegistroUsoLlamada> usos = <RegistroUsoLlamada>[];
  final List<String> planesCreados = <String>[];
  final List<String> planesMovidos = <String>[];
  final List<String> planesCancelados = <String>[];
  final List<String> usosCorregidos = <String>[];
  final List<String> usosDeshechos = <String>[];

  bool duplicadoAlUsar = false;
  String? fallarOperacion;

  void _fallarSi(String operacion) {
    if (fallarOperacion == operacion) {
      throw HistoryServiceException(HistoryMessages.generic);
    }
  }

  @override
  Future<List<ResumenOutfitHistorial>> cargarHistorial() async {
    cargarHistorialLlamadas++;
    _fallarSi('cargar');
    return List<ResumenOutfitHistorial>.unmodifiable(outfits);
  }

  @override
  Future<List<PlanOutfit>> cargarPlanes() async {
    cargarPlanesLlamadas++;
    _fallarSi('planes');
    return List<PlanOutfit>.unmodifiable(planes);
  }

  @override
  Future<DetalleHistorial> cargarDetalle(String outfitId) async {
    detailLlamadas++;
    _fallarSi('detalle');
    final detalleLocal = detalle;
    if (detalleLocal == null) {
      throw const HistoryServiceException(HistoryMessages.detailError);
    }
    return detalleLocal;
  }

  @override
  Future<ResultadoUso> marcarComoUsado({
    required String outfitId,
    required String fechaUso,
    required String solicitudId,
    required String hoy,
    String? firmaPrendas,
    List<String> garmentIds = const <String>[],
  }) async {
    _fallarSi('uso');
    usos.add(
      RegistroUsoLlamada(
        outfitId: outfitId,
        fechaUso: fechaUso,
        solicitudId: solicitudId,
        hoy: hoy,
      ),
    );
    return ResultadoUso(
      evento: EventoUso(
        id: 'evento-${usos.length}',
        outfitId: outfitId,
        fechaUso: fechaUso,
      ),
      duplicado: duplicadoAlUsar,
    );
  }

  @override
  Future<EventoUso> corregirFechaUso({
    required String eventoId,
    required String fechaUso,
    required String hoy,
  }) async {
    _fallarSi('corregir');
    usosCorregidos.add('$eventoId|$fechaUso');
    return EventoUso(id: eventoId, outfitId: 'o-1', fechaUso: fechaUso);
  }

  @override
  Future<void> deshacerUso(String eventoId) async {
    _fallarSi('deshacer');
    usosDeshechos.add(eventoId);
  }

  @override
  Future<RepeticionInfo> consultarRepeticion({
    required String outfitId,
    String firma = '',
  }) async {
    repeticionLlamadas++;
    _fallarSi('repeticion');
    return repeticion;
  }

  @override
  Future<PlanOutfit> crearPlan({
    required String outfitId,
    required String fecha,
    required String hoy,
  }) async {
    _fallarSi('crear-plan');
    planesCreados.add('$outfitId|$fecha');
    return PlanOutfit(id: 'plan-nuevo', outfitId: outfitId, fecha: fecha);
  }

  @override
  Future<PlanOutfit> moverPlan({
    required String planId,
    required String fecha,
    required String hoy,
  }) async {
    _fallarSi('mover-plan');
    planesMovidos.add('$planId|$fecha');
    return PlanOutfit(id: planId, outfitId: 'o-1', fecha: fecha);
  }

  @override
  Future<void> cancelarPlan(String planId) async {
    _fallarSi('cancelar-plan');
    planesCancelados.add(planId);
  }
}

@immutable
class RegistroUsoLlamada {
  const RegistroUsoLlamada({
    required this.outfitId,
    required this.fechaUso,
    required this.solicitudId,
    required this.hoy,
  });

  final String outfitId;
  final String fechaUso;
  final String solicitudId;
  final String hoy;
}

ResumenOutfitHistorial resumenDePrueba({
  String id = 'o-1',
  EstadoHistorial estado = EstadoHistorial.guardado,
  String? ultimoUso,
  List<String> planes = const <String>[],
  List<EventoUso> eventos = const <EventoUso>[],
  List<String> miniaturaIds = const <String>['g-1', 'g-2'],
}) => ResumenOutfitHistorial(
  id: id,
  fechaCreacion: '2026-11-14',
  ocasion: 'universidad',
  clima: 'templado',
  estado: estado,
  planes: planes,
  ultimoUso: ultimoUso,
  eventos: eventos,
  miniaturaIds: miniaturaIds,
  resumen: 'Conjunto guardado con prendas reales.',
);

DetalleHistorial detalleDePrueba({String id = 'o-1', Maquillaje? maquillaje}) =>
    DetalleHistorial(
      id: id,
      fechaCreacion: '2026-11-14',
      ocasion: 'universidad',
      clima: 'templado',
      calzado: 'zapatos',
      criterios: const <String, Object?>{'ocasion': 'universidad'},
      sugerencias: <String, Object?>{
        'explicacion': 'Explicación guardada, sin recalcular.',
        if (maquillaje != null) 'maquillaje': maquillaje.toJson(),
      },
      items: const <ItemGuardado>[
        ItemGuardado(id: 'i-1', garmentId: 'g-1', rol: 'superior'),
        ItemGuardado(id: 'i-2', garmentId: 'g-2', rol: 'inferior'),
        ItemGuardado(id: 'i-3', garmentId: 'g-3', rol: 'accesorio'),
        ItemGuardado(id: 'i-4', garmentId: 'g-4', rol: 'cartera'),
        ItemGuardado(id: 'i-5', garmentId: 'g-5', rol: 'chaqueta'),
      ],
      planes: const <String>['2026-11-20'],
      eventos: const <EventoUso>[
        EventoUso(id: 'e-1', outfitId: 'o-1', fechaUso: '2026-11-18'),
      ],
      explicacion: 'Explicación guardada, sin recalcular.',
    );

Map<String, Garment> inventarioDePrueba() => <String, Garment>{
  for (final id in <String>['g-1', 'g-2', 'g-3', 'g-4', 'g-5'])
    id: Garment(
      id: id,
      photoPath: 'fotos/$id.jpg',
      categoria: 'blusas-tops',
      createdAt: DateTime(2026),
      photoUrl: 'https://ejemplo.invalid/$id.jpg',
      nombreEtiqueta: 'Prenda $id',
    ),
};
