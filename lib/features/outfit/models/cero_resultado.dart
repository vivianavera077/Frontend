import 'package:flutter/foundation.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/outfit/models/tipo_calzado.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

/// Tres causas honestas y diferenciadas de «cero resultados» (RF-315).
enum MotivoCeroResultado { esenciales, clima, calzado }

/// Explicación lista para la interfaz. No contiene conjuntos de relleno, IDs
/// ni mensajes de depuración, y nunca modifica clima, ocasión ni calzado.
@immutable
class CeroResultado {
  const CeroResultado({
    required this.motivo,
    required this.faltantes,
    required this.contextoVisible,
    required this.clima,
    required this.ocasion,
    required this.calzado,
  });

  final MotivoCeroResultado motivo;
  final List<String> faltantes;
  final String contextoVisible;
  final String clima;
  final String ocasion;
  final String calzado;

  String get titulo => switch (motivo) {
    MotivoCeroResultado.esenciales =>
      'Te faltan prendas esenciales para formar un outfit',
    MotivoCeroResultado.clima =>
      'Ninguna prenda es compatible con el clima elegido',
    MotivoCeroResultado.calzado => 'No encontramos calzado de ese tipo',
  };

  String get explicacion => switch (motivo) {
    MotivoCeroResultado.esenciales =>
      'Para armar una propuesta necesitas al menos una prenda disponible de '
          'la parte superior, inferior o vestido, y calzado. Agrega las que '
          'faltan en tu armario y vuelve a intentarlo.'
          '${faltantes.isEmpty ? '' : ' Faltan en tu armario: ${faltantes.join(', ')}.'}',
    MotivoCeroResultado.clima =>
      'Con $clima no encontramos prendas disponibles que cumplan las reglas '
          'para $ocasion. Elegir otro clima o editar tu selección puede '
          'ayudarte.',
    MotivoCeroResultado.calzado =>
      'No hay calzado de $calzado entre tus prendas disponibles, así que no '
          'mostramos una propuesta con otro calzado en su lugar.',
  };

  String get nota => switch (motivo) {
    MotivoCeroResultado.esenciales => 'No mostramos conjuntos incompletos ni cambiamos el estado de tus prendas.',
    MotivoCeroResultado.clima =>
      'No mostramos conjuntos que no correspondan al clima que elegiste.',
    MotivoCeroResultado.calzado =>
      'Puedes editar la selección o relajar preferencias opcionales. Tu tipo '
          'de calzado elegido permanece igual.',
  };
}

/// Clasifica el cero resultados reutilizando las reglas ya aprobadas:
/// `calcularEsencialesFaltantes`, `EstadoGeneracion` y la normalización de
/// metadatos. No vuelve a consultar red, BD ni Storage.
CeroResultado clasificarCeroResultado(
  OutfitContext contexto,
  EstadoGeneracion estado,
) {
  final faltantes = calcularEsencialesFaltantes(contexto.prendasElegibles);
  final motivo = estado == EstadoGeneracion.insuficiente || faltantes.isNotEmpty
      ? MotivoCeroResultado.esenciales
      : _faltaTipoCalzado(contexto)
      ? MotivoCeroResultado.calzado
      : MotivoCeroResultado.clima;

  final climaId = contexto.clima ?? '';
  final ocasionId = contexto.ocasion ?? '';
  final calzadoId = contexto.tipoCalzado ?? TipoCalzadoOptions.cualquieraId;
  final clima = GenerationOptions.etiquetaClima(climaId);
  final ocasion = GenerationOptions.etiquetaOcasion(ocasionId);
  final calzado = TipoCalzadoOptions.etiqueta(calzadoId);
  final contextoVisible =
      'clima ${clima.isEmpty ? climaId : clima} · '
      'ocasión ${ocasion.isEmpty ? ocasionId : ocasion} · '
      'calzado ${calzado.isEmpty ? calzadoId : calzado}';

  return CeroResultado(
    motivo: motivo,
    faltantes: faltantes,
    contextoVisible: contextoVisible,
    clima: clima.isEmpty ? climaId : clima,
    ocasion: ocasion.isEmpty ? ocasionId : ocasion,
    calzado: calzado.isEmpty ? calzadoId : calzado,
  );
}

/// Igualdad exacta normalizada, la misma del motor: nunca se sustituye un tipo
/// de calzado por otro (botas ≠ tacones) sin decisión de la usuaria.
bool _faltaTipoCalzado(OutfitContext contexto) {
  final preferencia = contexto.tipoCalzado;
  if (preferencia == null || preferencia.isEmpty) {
    return false;
  }
  const idCualquiera = TipoCalzadoOptions.cualquieraId;
  if (MetadataMatcher.normalizar(preferencia) ==
      MetadataMatcher.normalizar(idCualquiera)) {
    return false;
  }
  final buscado = MetadataMatcher.normalizar(preferencia);
  final hay = contexto.prendasElegibles.any(
    (prenda) =>
        prenda.activa &&
        prenda.estaDisponible &&
        prenda.categoria.trim().toLowerCase() ==
            GarmentFormState.categoriaCalzado &&
        MetadataMatcher.normalizar(prenda.subcategoria ?? '') == buscado,
  );
  return !hay;
}
