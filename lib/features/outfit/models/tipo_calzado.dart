import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';

/// Selector cerrado de calzado de P18B (RF-307).
///
/// Seis tipos estables del catálogo de M2 más «Cualquiera», que se representa
/// con `null` en el contexto. No hay texto libre ni sinónimos: la comparación
/// en el motor es de igualdad exacta normalizada.
abstract final class TipoCalzadoOptions {
  static const String cualquieraId = 'cualquiera';

  static const GenerationOption cualquiera = GenerationOption(
    id: cualquieraId,
    etiqueta: 'Cualquiera',
  );

  /// Los IDs son exactamente `subcategoriasCalzado` de M2; las etiquetas son
  /// las aprobadas en ese mismo catálogo, no una traducción nueva.
  static const List<GenerationOption> opciones = <GenerationOption>[
    cualquiera,
    GenerationOption(id: 'tenis', etiqueta: 'Tenis'),
    GenerationOption(id: 'tacones', etiqueta: 'Tacones'),
    GenerationOption(id: 'sandalias', etiqueta: 'Sandalias'),
    GenerationOption(id: 'botas', etiqueta: 'Botas'),
    GenerationOption(id: 'mocasines', etiqueta: 'Mocasines'),
    GenerationOption(id: 'otros', etiqueta: 'Otros'),
  ];

  static bool esValido(String id) =>
      id == cualquieraId || GarmentFormState.subcategoriasCalzado.contains(id);

  static String etiqueta(String id) {
    for (final opcion in opciones) {
      if (opcion.id == id) {
        return opcion.etiqueta;
      }
    }
    return '';
  }

  /// Convierte la elección del selector en la preferencia del contexto.
  static String? preferencia(String id) => id == cualquieraId ? null : id;
}
