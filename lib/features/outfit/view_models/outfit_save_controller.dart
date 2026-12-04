import 'package:flutter/foundation.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/engine/outfit_engine.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';

/// Estados de la acción «Guardar outfit», distintos de valorar, planificar y
/// registrar uso (RF-314). Nunca marcan una prenda como usada.
enum EstadoGuardado { listo, guardando, guardado, error }

/// Texto para el caso explícito en que la sesión desactiva el guardado de
/// varios accesorios. La migración de `saved_outfit_items.posicion` ya está
/// aplicada, así que no es un aviso de migración pendiente.
const String mensajeGuardadoMultipleDesactivado =
    'El guardado de varios accesorios está desactivado en esta sesión. '
    'No guardamos nada para no perder tu combinación.';

/// Controla el guardado explícito de la propuesta visible en P19.
///
/// Es un `ChangeNotifier` inyectable e independiente del ViewModel de
/// generación: reutiliza la firma de TASK-017 sin rehacer el motor y mantiene
/// en memoria la firma ya guardada durante esta sesión para no insertar dos
/// veces la misma propuesta con los mismos criterios.
class OutfitSaveController extends ChangeNotifier {
  OutfitSaveController({
    required this.service,
    required this.uid,
    this.permitirMultiplesAccesorios = true,
  });

  final SavedOutfitService service;
  final String uid;

  /// Con la migración aplicada, el guardado múltiple está habilitado por
  /// defecto. `false` permite desactivarlo explícitamente (por ejemplo en una
  /// prueba o si una sesión decide no persistir varios accesorios).
  final bool permitirMultiplesAccesorios;

  final Set<String> _firmasGuardadas = <String>{};
  EstadoGuardado _estado = EstadoGuardado.listo;
  String? _mensajeError;
  bool _disposed = false;

  EstadoGuardado get estado => _estado;
  String? get mensajeError => _mensajeError;

  /// Deshabilitado mientras guarda y tras el éxito. Vuelve a habilitarse solo
  /// desde el error, para ofrecer «Reintentar» sin culpar a la usuaria.
  bool get habilitado =>
      _estado == EstadoGuardado.listo || _estado == EstadoGuardado.error;

  /// Firma de roles principales + TODOS los complementos + criterios.
  /// Reutiliza [OutfitEngine.firmaRolesPrincipales] (IDs reales) y añade cada
  /// ítem con su subtipo y posición (decisión ORQ 4 de TASK-039-FASE1): dos
  /// conjuntos que solo difieren en el orden de los accesorios no colapsan.
  static String firmaDe(OutfitProposal propuesta, OutfitContext contexto) {
    final criterios = propuesta.criterios;
    final piezas = <String>[
      for (final item in propuesta.items)
        '${item.rol.name}:${item.subtipo ?? ''}:${item.garmentId}@${item.posicion}',
    ]..sort();
    return <String>[
      OutfitEngine.firmaRolesPrincipales(propuesta.roles),
      piezas.join(','),
      contexto.incluirAccesorios ? '1' : '0',
      contexto.incluirCartera ? '1' : '0',
      contexto.tipoCartera ?? '',
      '${contexto.maxAccesorios}',
      contexto.incluirChaqueta == null
          ? 'auto'
          : (contexto.incluirChaqueta! ? 'si' : 'no'),
      propuesta.fechaCivil ?? contexto.fechaCivil ?? '',
      criterios.ocasion ?? '',
      criterios.clima ?? '',
      criterios.calzadoSolicitado ?? '',
      criterios.estilo ?? '',
      // TASK-046: v2 viaja en la firma para no colapsar propuestas que solo
      // difieren en ocasiones/estilos/estampado. Sin migración: son campos del
      // contexto en memoria y del JSON `criterios`, no columnas nuevas.
      contexto.ocasiones.join(','),
      contexto.estilos.join(','),
      contexto.patron ?? '',
    ].join('||');
  }

  /// Construye los ítems desde TODAS las piezas reales de la propuesta.
  /// Solo IDs, rol, subtipo y posición: sin fotos, URLs ni marcas de uso.
  static List<ItemGuardado> itemsDe(OutfitProposal propuesta) => [
    for (final item in propuesta.items)
      ItemGuardado(
        garmentId: item.garmentId,
        rol: item.rol.name,
        posicion: item.posicion,
        subtipo: item.subtipo,
      ),
  ];

  /// `true` cuando hay más de una pieza de un mismo rol. Con el constraint
  /// `unique(outfit_id, rol, posicion)` ya aplicado, solo se usa para respetar
  /// un apagado explícito de la compuerta de la sesión.
  static bool tieneRolesRepetidos(List<ItemGuardado> items) {
    final vistos = <String>{};
    for (final item in items) {
      if (!vistos.add(item.rol)) {
        return true;
      }
    }
    return false;
  }

  Future<void> guardar({
    required OutfitProposal propuesta,
    required OutfitContext contexto,
  }) async {
    if (!habilitado) {
      return;
    }
    final firma = firmaDe(propuesta, contexto);
    if (_firmasGuardadas.contains(firma)) {
      // Misma firma y criterios ya guardados en esta sesión: no reinsertar.
      _estado = EstadoGuardado.guardado;
      _mensajeError = null;
      _emit();
      return;
    }

    final items = itemsDe(propuesta);
    if (!permitirMultiplesAccesorios && tieneRolesRepetidos(items)) {
      // Apagado explícito: no se informa de un éxito que no ocurrió.
      _estado = EstadoGuardado.error;
      _mensajeError = mensajeGuardadoMultipleDesactivado;
      _emit();
      return;
    }

    _estado = EstadoGuardado.guardando;
    _mensajeError = null;
    _emit();

    final criterios = propuesta.criterios;
    try {
      await service.save(
        uid,
        fechaCivil: propuesta.fechaCivil ?? contexto.fechaCivil,
        criterios: <String, Object?>{
          'ocasion': criterios.ocasion,
          'clima': criterios.clima,
          'calzadoSolicitado': criterios.calzadoSolicitado,
          'estilo': criterios.estilo,
          // Contrato v1 (TASK-034): decisiones de P18 conservadas en el
          // guardado, sin cambiar el esquema ni los roles de la propuesta.
          'incluirAccesorios': contexto.incluirAccesorios,
          'incluirCartera': contexto.incluirCartera,
          'tipoCartera': contexto.tipoCartera,
          // TASK-046: criterios v2 persistidos junto a los v1. La migración de
          // `posicion` ya está aplicada; aquí no se crea ni exige columna nueva.
          'ocasiones': contexto.ocasiones,
          'estilos': contexto.estilos,
          'patron': contexto.patron,
          'maxAccesorios': contexto.maxAccesorios,
          'incluirChaqueta': contexto.incluirChaqueta,
          // TASK-051/RF-507: decisión de P18 (bool, sin dato biométrico).
          'incluirMaquillaje': contexto.incluirMaquillaje,
        },
        sugerencias: <String, Object?>{
          'explicacion': propuesta.explicacion,
          // Getter de regresión: consejo del agente si existe, función pura si no.
          'consejoMaquillaje': propuesta.consejoMaquillaje,
          'compatibilidadClima': propuesta.compatibilidadClima.name,
          // Instantánea completa del contrato v3. Si se omite, la clave no se
          // escribe y el guardado sigue funcionando igual.
          if (propuesta.maquillaje != null)
            'maquillaje': propuesta.maquillaje!.toJson(),
        },
        items: items,
      );
      _firmasGuardadas.add(firma);
      _estado = EstadoGuardado.guardado;
    } on SavedOutfitServiceException catch (error) {
      _estado = EstadoGuardado.error;
      _mensajeError = error.message;
    } catch (_) {
      _estado = EstadoGuardado.error;
      _mensajeError = SavedOutfitMessages.saveError;
    }
    _emit();
  }

  void _emit() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
