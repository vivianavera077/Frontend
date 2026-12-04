// Fotos reales mediante StyleMatePhoto con URLs firmadas.
// TASK-009/TASK-067: `flutter.Icons` evita el glifo incorrecto de material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/outfit/models/maquillaje.dart';

/// Sección premium de maquillaje de P19 y del detalle de P20 (RF-501–507).
///
/// TASK-065 §1: cabecera con icono y etiqueta única «Opcional», chip de look
/// (display), explicación literal, bloques separados «Labiales» y «Sombras»
/// con círculos de 24 px, nombre y hex visibles, y consejo en franja lavanda.
/// Sin cámara, biometría ni reescritura de la instantánea recibida.
class MaquillajeDetalle extends StatelessWidget {
  const MaquillajeDetalle({
    super.key,
    required this.maquillaje,
    this.titulo = 'Maquillaje',
    this.fotoUrls = const <String, String>{},
  });

  final Maquillaje maquillaje;
  final String titulo;

  /// URLs firmadas ya resueltas en memoria, indexadas por `fotoPath`.
  /// Nunca se guarda una ruta de Storage en la instantánea mostrada.
  final Map<String, String> fotoUrls;

  static const TextStyle _cuerpo = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.3,
    color: StyleMateTheme.contrast,
  );

  /// TASK-070 §3: unificar a 13 w800 el look y los títulos de bloque.
  static const TextStyle _tituloSeccion = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: StyleMateTheme.contrast,
    height: 1.3,
  );
  static const TextStyle _ayuda = TextStyle(
    fontSize: 11,
    color: StyleMateTheme.muted,
    height: 1.4,
  );

  @override
  Widget build(BuildContext context) {
    final datos = maquillaje;
    final nombreLook = _primeraMayuscula(datos.look.nombre);
    return Semantics(
      container: true,
      label: 'Maquillaje. Look: $nombreLook. ${datos.look.explicacion}',
      child: ConstrainedBox(
        key: const ValueKey<String>('seccion-maquillaje'),
        constraints: BoxConstraints(
          maxWidth: StyleMateConstants.appMaxWidth.toDouble(),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  children: [
                    const Icon(
                      flutter.Icons.brush,
                      size: 20,
                      color: StyleMateTheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        titulo,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: StyleMateTheme.contrast,
                        ),
                      ),
                    ),
                  ],
                ),
                Semantics(
                  container: true,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: StyleMateTheme.complementary,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: StyleMateTheme.primary),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'Opcional',
                        key: ValueKey<String>('maquillaje-opcional'),
                        style: _ayuda,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Semantics(
              container: true,
              label: 'Look: $nombreLook',
              child: Container(
                key: const ValueKey<String>('maquillaje-look'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: StyleMateTheme.secondary,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: StyleMateTheme.primary, width: 2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      flutter.Icons.check,
                      size: 16,
                      color: StyleMateTheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        nombreLook,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: StyleMateTheme.contrast,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Semantics(
              container: true,
              label: 'Explicación: ${datos.look.explicacion}',
              child: Text(datos.look.explicacion, style: _cuerpo),
            ),
            if (datos.esGeneral) ...[
              const SizedBox(height: 8),
              Semantics(
                container: true,
                label: 'Guía cromática general, no productos de tu armario',
                child: Container(
                  key: const ValueKey<String>('maquillaje-origen-general'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: StyleMateTheme.secondary,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: StyleMateTheme.line),
                  ),
                  child: const Text(
                    'Guía cromática general',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                ),
              ),
            ],
            if (datos.esPropios) ...[
              const SizedBox(height: 12),
              _productosPropios(datos.productos),
            ],
            const Divider(color: StyleMateTheme.line, height: 1),
            const SizedBox(height: 8),
            _muestras(
              titulo: 'Labiales',
              prefijo: 'Labial',
              muestras: [
                for (final labial in datos.labiales)
                  (
                    nombre: labial.nombre,
                    color: labial.color,
                    explicacion: labial.explicacion,
                  ),
              ],
            ),
            const Divider(color: StyleMateTheme.line, height: 1),
            const SizedBox(height: 8),
            _muestras(
              titulo: 'Sombras',
              prefijo: 'Sombra',
              muestras: [
                for (final sombra in datos.sombras)
                  (
                    nombre: sombra.nombre,
                    color: sombra.color,
                    explicacion: null,
                  ),
              ],
            ),
            if (datos.consejo != null && datos.consejo!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              _franjaConsejo(datos.consejo!),
            ],
          ],
        ),
      ),
    );
  }

  /// TASK-091/contrato v7: productos REALES de la usuaria con foto firmada,
  /// nombre y tono. No se inventa ninguno y no se abre cámara facial.
  Widget _productosPropios(List<ProductoMaquillajeRecomendado> productos) {
    return Semantics(
      container: true,
      label:
          'Productos de tu maquillaje recomendados: '
          '${productos.map((producto) => producto.nombre).join(', ')}',
      child: Column(
        key: const ValueKey<String>('maquillaje-productos-propios'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Tus productos', style: _tituloSeccion),
          const SizedBox(height: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final producto in productos)
                Semantics(
                  container: true,
                  label:
                      '${producto.categoria} ${producto.nombre}'
                      '${producto.tonoPrincipal == null ? '' : ', tono ${producto.tonoPrincipal}'}',
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: StyleMatePhoto(
                              imageUrl: fotoUrls[producto.fotoPath],
                              semanticLabel: 'Foto de ${producto.nombre}',
                              cacheWidth: 96,
                              fallback: _swatch(producto),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                producto.nombre,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: StyleMateTheme.contrast,
                                  height: 1.3,
                                ),
                              ),
                              Text(
                                producto.tonoPrincipal ??
                                    producto.color ??
                                    producto.categoria,
                                style: _ayuda,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _swatch(ProductoMaquillajeRecomendado producto) {
    Color color = StyleMateTheme.secondary;
    if (producto.colorHex != null) {
      try {
        color = Color(
          int.parse('FF${producto.colorHex!.substring(1)}', radix: 16),
        );
      } catch (_) {
        color = StyleMateTheme.secondary;
      }
    }
    return Container(
      color: color,
      alignment: Alignment.center,
      child: const Icon(
        flutter.Icons.brush,
        size: 18,
        color: StyleMateTheme.primary,
      ),
    );
  }

  Widget _franjaConsejo(String consejo) {
    return Semantics(
      container: true,
      label: 'Consejo de maquillaje: $consejo',
      child: Container(
        key: const ValueKey<String>('consejo-maquillaje-premium'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
          border: const Border(
            left: BorderSide(color: StyleMateTheme.primary, width: 4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  flutter.Icons.lightbulb_outline,
                  size: 18,
                  color: StyleMateTheme.primary,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Consejo de maquillaje',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(consejo, style: _cuerpo),
          ],
        ),
      ),
    );
  }

  Widget _muestras({
    required String titulo,
    required String prefijo,
    required List<({String nombre, String color, String? explicacion})>
    muestras,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(container: true, child: Text(titulo, style: _tituloSeccion)),
        const SizedBox(height: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final muestra in muestras)
              Semantics(
                container: true,
                label:
                    '$prefijo ${muestra.nombre}, color ${muestra.color}'
                    '${muestra.explicacion == null ? '' : '. ${muestra.explicacion}'}',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: _colorDe(muestra.color),
                              shape: BoxShape.circle,
                              border: Border.all(color: StyleMateTheme.primary),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  muestra.nombre,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: StyleMateTheme.contrast,
                                    height: 1.3,
                                  ),
                                ),
                                Text(muestra.color, style: _ayuda),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (muestra.explicacion != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(muestra.explicacion!, style: _ayuda),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  static String _primeraMayuscula(String texto) {
    final limpio = texto.trim();
    if (limpio.isEmpty) {
      return limpio;
    }
    return limpio.substring(0, 1).toUpperCase() + limpio.substring(1);
  }

  /// El hexadecimal ya fue validado por [Maquillaje.fromJson]; aun así se
  /// degrada a un color de la paleta si una fila histórica viniera alterada.
  Color _colorDe(String hexadecimal) {
    try {
      return Color(int.parse('FF${hexadecimal.substring(1)}', radix: 16));
    } catch (_) {
      return StyleMateTheme.primary;
    }
  }
}
