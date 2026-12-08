// TASK-128-FE: presentación del color de una prenda sin código HEX visible.
//
// El HEX nunca se pinta: solo se usa internamente para calcular la muestra.
// La interfaz muestra siempre bolita de color + nombre legible, y la paleta
// ofrece los colores del catálogo con su nombre, sin campo de código.

import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';

/// Minúsculas, sin tildes y con espacios colapsados. Sirve para comparar
/// nombres de color escritos de formas distintas («Café» == «cafe»).
String normalizarNombreColor(String texto) {
  const conTilde = 'áéíóúüàèìòùäëïöüâêîôûãõçýñ';
  const sinTilde = 'aeiouuaeiouaeiouaeiouaocyn';
  final buffer = StringBuffer();
  for (final rune in texto.trim().toLowerCase().runes) {
    final caracter = String.fromCharCode(rune);
    final indice = conTilde.indexOf(caracter);
    buffer.write(indice >= 0 ? sinTilde[indice] : caracter);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Nombre legible sin el código HEX: «Vino #722F37» → «Vino».
///
/// Si el texto era solo un código, devuelve cadena vacía para que la interfaz
/// use la etiqueta de respaldo sin mostrar nunca el código.
String nombreColorVisible(String? texto) {
  final valor = (texto ?? '').trim();
  if (valor.isEmpty) {
    return '';
  }
  final sinCodigo = valor
      .replaceAll(RegExp(r'#\s*[0-9a-fA-F]{3,8}\b'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return sinCodigo;
}

/// Nombres comunes en español con su muestra. Nunca se exponen como HEX.
const Map<String, Color> _muestrasPorNombre = <String, Color>{
  'negro': Color(0xFF212121),
  'blanco': Color(0xFFFFFFFF),
  'gris': Color(0xFF9E9E9E),
  'plateado': Color(0xFFC0C0C0),
  'azul marino': Color(0xFF0D47A1),
  'azul': Color(0xFF1976D2),
  'celeste': Color(0xFF4FC3F7),
  'turquesa': Color(0xFF26A69A),
  'verde agua': Color(0xFF7FD8C4),
  'verde lima': Color(0xFFAEEA00),
  'verde': Color(0xFF2E7D32),
  'oliva': Color(0xFF808000),
  'menta': Color(0xFF98FF98),
  'amarillo': Color(0xFFF9A825),
  'dorado': Color(0xFFD4AF37),
  'naranja': Color(0xFFEF6C00),
  'coral': Color(0xFFFF7F50),
  'rojo': Color(0xFFC62828),
  'rosa pastel': Color(0xFFF8BBD0),
  'rosado': Color(0xFFEC407A),
  'rosa': Color(0xFFEC407A),
  'fucsia': Color(0xFFD81B60),
  'morado': Color(0xFF8B5CF6),
  'lila': Color(0xFFB39DDB),
  'lavanda': Color(0xFFB39DDB),
  'vino': Color(0xFF722F37),
  'burdeos': Color(0xFF722F37),
  'beige': Color(0xFFD7C4A3),
  'crema': Color(0xFFFFF3E0),
  'cafe': Color(0xFF6D4C41),
  'marron': Color(0xFF6D4C41),
};

/// Muestra cromática estable para el color guardado de una prenda.
///
/// Prioriza el ID de catálogo, luego un HEX interno si el dato antiguo lo
/// incluía, luego el nombre común y, si nada coincide, un tono pastel
/// determinista derivado del propio texto. Nunca devuelve texto con HEX.
Color muestraColorPrenda(String? nombre, [String? colorId]) {
  final id = normalizarNombreColor(colorId ?? '');
  final delCatalogo = ProfilePreferenceCatalog.colorSwatches[id];
  if (delCatalogo != null) {
    return delCatalogo;
  }
  final texto = nombreColorVisible(nombre);
  if (texto.isEmpty) {
    return StyleMateTheme.muted;
  }
  // HEX antiguo guardado junto al nombre: solo se usa como dato interno.
  final hex = RegExp(r'#\s*([0-9a-fA-F]{6}|[0-9a-fA-F]{3})\b')
      .firstMatch(nombre ?? '');
  if (hex != null) {
    var digitos = hex.group(1)!;
    if (digitos.length == 3) {
      digitos = digitos.split('').map((c) => '$c$c').join();
    }
    final valor = int.tryParse(digitos, radix: 16);
    if (valor != null) {
      return Color(0xFF000000 | valor);
    }
  }
  final normalizado = normalizarNombreColor(texto);
  String? mejorClave;
  for (final clave in _muestrasPorNombre.keys) {
    final coincide = normalizado == clave || normalizado.contains(clave);
    if (coincide && (mejorClave == null || clave.length > mejorClave.length)) {
      mejorClave = clave;
    }
  }
  if (mejorClave != null) {
    return _muestrasPorNombre[mejorClave]!;
  }
  // Desconocido: tono pastel determinista, estable entre pantallas.
  final hash = normalizado.codeUnits.fold<int>(
    0,
    (acumulado, unidad) => (acumulado * 31 + unidad) & 0x7fffffff,
  );
  return HSVColor.fromAHSV(1, (hash % 360).toDouble(), 0.42, 0.82).toColor();
}

/// Nombre legible aproximado por matiz, saturación y brillo (amarillo, dorado,
/// plateado, vino, etc.). Es solo una etiqueta: el color exacto vive en la
/// muestra y nunca se expone como código HEX.
String nombreColorAproximado(Color color) {
  final hsv = HSVColor.fromColor(color);
  if (hsv.saturation < 0.12) {
    if (hsv.value < 0.25) {
      return 'Negro';
    }
    if (hsv.value > 0.9) {
      return 'Blanco';
    }
    return hsv.value > 0.65 ? 'Plateado' : 'Gris';
  }
  if (hsv.value < 0.28) {
    return 'Vino';
  }
  final h = hsv.hue;
  if (h < 15 || h >= 345) {
    return 'Rojo';
  }
  if (h < 40) {
    return 'Naranja';
  }
  if (h < 65) {
    return hsv.saturation < 0.85 && hsv.value < 0.88 ? 'Dorado' : 'Amarillo';
  }
  if (h < 90) {
    return 'Verde lima';
  }
  if (h < 160) {
    return 'Verde';
  }
  if (h < 195) {
    return 'Turquesa';
  }
  if (h < 250) {
    return 'Azul';
  }
  if (h < 290) {
    return 'Morado';
  }
  if (h < 330) {
    return 'Rosa';
  }
  return 'Fucsia';
}

/// Bolita de color + nombre legible. Nunca imprime el código HEX.
class GarmentColorIndicator extends StatelessWidget {
  const GarmentColorIndicator({
    super.key,
    this.nombre,
    this.colorId,
    this.tamano = 18,
    this.style,
  });

  final String? nombre;
  final String? colorId;
  final double tamano;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final visible = nombreColorVisible(nombre);
    final etiqueta = visible.isEmpty ? 'Color no indicado' : visible;
    final muestra = muestraColorPrenda(nombre, colorId);
    return Semantics(
      label: 'Color de la prenda: $etiqueta',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _BolitaColor(color: muestra, tamano: tamano),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                etiqueta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    style ??
                    const TextStyle(
                      fontFamily: StyleMateTheme.kFontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.contrast,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Paleta de color accesible sin HEX: bolitas con nombre del catálogo.
///
/// Devuelve el ID elegido o `null` al cancelar. Tocar una opción confirma.
Future<String?> showGarmentColorPalette(
  BuildContext context, {
  String? seleccionado,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: StyleMateTheme.complementary,
    builder: (sheetContext) {
      final alto = MediaQuery.sizeOf(sheetContext).height * 0.72;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: alto),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Paleta de color',
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: StyleMateTheme.contrast,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final id in ProfilePreferenceCatalog.colorIds)
                          _OpcionPaleta(
                            id: id,
                            seleccionado: id == seleccionado,
                            onTap: () => Navigator.of(sheetContext).pop(id),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                TextButton(
                  key: const ValueKey<String>('register-color-palette-cancel'),
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('Cancelar'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _OpcionPaleta extends StatelessWidget {
  const _OpcionPaleta({
    required this.id,
    required this.seleccionado,
    required this.onTap,
  });

  final String id;
  final bool seleccionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final etiqueta = ProfilePreferenceCatalog.colorLabels[id] ?? id;
    final muestra =
        ProfilePreferenceCatalog.colorSwatches[id] ?? StyleMateTheme.muted;
    return Semantics(
      button: true,
      selected: seleccionado,
      label: 'Elegir color $etiqueta',
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey<String>('register-color-palette-$id'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: seleccionado
                ? StyleMateTheme.secondary
                : StyleMateTheme.complementary,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: seleccionado
                  ? StyleMateTheme.primary
                  : StyleMateTheme.line,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _BolitaColor(color: muestra, tamano: 16),
              const SizedBox(width: 8),
              Text(
                etiqueta,
                style: const TextStyle(
                  fontFamily: StyleMateTheme.kFontFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: StyleMateTheme.contrast,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BolitaColor extends StatelessWidget {
  const _BolitaColor({required this.color, required this.tamano});

  final Color color;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: color.computeLuminance() > 0.82
              ? StyleMateTheme.line
              : Colors.transparent,
          width: 1,
        ),
      ),
    );
  }
}
