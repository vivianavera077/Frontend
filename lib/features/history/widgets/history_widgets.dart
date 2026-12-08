// Fotos reales mediante StyleMatePhoto con URLs firmadas.
// TASK-009/TASK-047: `flutter.Icons` evita el glifo incorrecto de material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/history/models/history_models.dart';

/// Franja lavanda con borde izquierdo violeta acordada para todos los avisos
/// del M6 (errores, éxitos y repetición). El error nunca es rojo y nunca se
/// muestran códigos, UUID ni rutas.
class HistorialFranja extends StatelessWidget {
  const HistorialFranja({
    super.key,
    required this.texto,
    this.icono,
    this.etiquetaAccion,
    this.onAccion,
    this.liveRegion = true,
    this.compacta = false,
  });

  final String texto;
  final IconData? icono;
  final String? etiquetaAccion;
  final VoidCallback? onAccion;
  final bool liveRegion;

  /// Aviso secundario (p. ej. repetición de uso) con tipografía más pequeña;
  /// conserva el texto completo y la misma semántica.
  final bool compacta;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: liveRegion,
      label: texto,
      child: Container(
        margin: EdgeInsets.only(bottom: compacta ? 8 : 12),
        padding: EdgeInsets.all(compacta ? 10 : 12),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
          border: const Border(
            left: BorderSide(color: StyleMateTheme.primary, width: 4),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (icono != null) ...[
                  Icon(
                    icono,
                    size: compacta ? 15 : 18,
                    color: StyleMateTheme.primary,
                  ),
                  SizedBox(width: compacta ? 6 : 8),
                ],
                Expanded(
                  child: Text(
                    texto,
                    style: TextStyle(
                      fontSize: compacta ? 11 : 12,
                      color: StyleMateTheme.contrast,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
            if (etiquetaAccion != null && onAccion != null) ...[
              const SizedBox(height: 4),
              HistorialFilaBoton(
                etiqueta: etiquetaAccion!,
                icono: flutter.Icons.check,
                onPressed: onAccion,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Acción de fila unificada de TASK-047: 12 px, `height: 1.3`, w500, color
/// `contrast`, icono de 16 px en violeta, mínimo 48 px, texto envuelto y sin
/// `ellipsis`. No se crea un estilo paralelo para M6.
class HistorialFilaBoton extends StatelessWidget {
  const HistorialFilaBoton({
    super.key,
    required this.etiqueta,
    required this.icono,
    required this.onPressed,
    this.clave,
    this.habilitado = true,
  });

  final String etiqueta;
  final IconData icono;
  final VoidCallback? onPressed;
  final String? clave;
  final bool habilitado;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: habilitado,
      label: etiqueta,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: InkWell(
          key: clave == null ? null : ValueKey<String>(clave!),
          onTap: habilitado ? onPressed : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icono, size: 16, color: StyleMateTheme.primary),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    etiqueta,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Chip de estado literal del contrato: icono **y** texto, nunca solo color.
class HistorialEstadoChip extends StatelessWidget {
  const HistorialEstadoChip({super.key, required this.estado});

  final EstadoHistorial estado;

  @override
  Widget build(BuildContext context) {
    final IconData icono = switch (estado) {
      EstadoHistorial.planificado => flutter.Icons.calendar_month,
      EstadoHistorial.usado => flutter.Icons.check_circle,
      EstadoHistorial.guardado => flutter.Icons.bookmark_border,
    };
    final color = estado == EstadoHistorial.usado
        ? StyleMateTheme.contrast
        : StyleMateTheme.primary;
    return Semantics(
      container: true,
      label: 'Estado: ${estado.etiqueta.toLowerCase()}',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            estado.etiqueta,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

/// Miniatura real resuelta desde el inventario propio. Sin foto, fondo lavanda
/// y glifo; nunca se inventa una imagen ni se reutiliza la de otra cuenta.
class HistorialMiniatura extends StatelessWidget {
  const HistorialMiniatura({
    super.key,
    required this.foto,
    required this.etiqueta,
    this.tamano = 48,
    this.disponible = true,
  });

  final String? foto;
  final String etiqueta;
  final double tamano;
  final bool disponible;

  @override
  Widget build(BuildContext context) {
    final url = foto?.trim() ?? '';
    return Semantics(
      label: disponible
          ? etiqueta
          : '$etiqueta. Esta prenda ya no está disponible.',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: tamano,
          height: tamano,
          child: StyleMatePhoto(
            imageUrl: url,
            semanticLabel: etiqueta,
            cacheWidth: (tamano * 2).round(),
          ),
        ),
      ),
    );
  }
}

/// Indicadores de la celda del calendario: un círculo con contorno =
/// planificado y una flecha = usado. Un solo glifo por tipo, sin duplicar
/// marcadores cuando el día tiene plan y uso. La forma distingue los estados
/// sin depender solo del color (TASK-055 §4.2) y la celda conserva su etiqueta
/// semántica con el detalle.
class IndicadorCalendario extends StatelessWidget {
  const IndicadorCalendario({
    super.key,
    required this.planificados,
    required this.usados,
  });

  final int planificados;
  final int usados;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (planificados > 0)
          Container(
            key: const ValueKey<String>('indicador-planificado'),
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: StyleMateTheme.complementary,
              border: Border.all(color: StyleMateTheme.primary, width: 1.4),
            ),
          ),
        if (usados > 0) ...[
          if (planificados > 0) const SizedBox(width: 2),
          Icon(
            flutter.Icons.arrow_forward,
            key: const ValueKey<String>('indicador-usado'),
            size: 9,
            color: StyleMateTheme.primary,
          ),
        ],
      ],
    );
  }
}

/// Selector segmentado «Semana / Mes» del calendario. Conserva 48 px de área
/// táctil por segmento, tipografía con tracking suave y las claves estables
/// `calendario-semana` / `calendario-mes` que usan las pruebas y la semántica.
/// Ambos segmentos comparten el ancho del texto más largo, sin check ni adorno:
/// el seleccionado solo se colorea.
class HistorialVistaSelector extends StatelessWidget {
  const HistorialVistaSelector({
    super.key,
    required this.vista,
    required this.onCambiar,
  });

  /// 0 = mes, 1 = semana.
  final int vista;
  final ValueChanged<int> onCambiar;

  static const List<String> _etiquetas = <String>['Semana', 'Mes'];
  static const List<int> _valores = <int>[1, 0];
  static const List<String> _claves = <String>['semana', 'mes'];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final anchoDeseado = _anchoTexto(context, 'Semana') + 24;
        final anchoMaximo = constraints.hasBoundedWidth
            ? (constraints.maxWidth - 12) / 2
            : anchoDeseado;
        final ancho = anchoDeseado < anchoMaximo ? anchoDeseado : anchoMaximo;
        return Align(
          alignment: Alignment.centerLeft,
          child: Container(
            key: const ValueKey<String>('calendario-selector-vista'),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: StyleMateTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: StyleMateTheme.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < _etiquetas.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  SizedBox(width: ancho, child: _segmento(i)),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _segmento(int indice) {
    final seleccionado = vista == _valores[indice];
    return Semantics(
      button: true,
      selected: seleccionado,
      label: _etiquetas[indice],
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey<String>('calendario-${_claves[indice]}'),
          onTap: () => onCambiar(_valores[indice]),
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 48,
            child: Center(
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: seleccionado
                    ? BoxDecoration(
                        color: StyleMateTheme.secondary,
                        borderRadius: BorderRadius.circular(999),
                      )
                    : null,
                child: Text(
                  _etiquetas[indice],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: seleccionado
                        ? FontWeight.w600
                        : FontWeight.w500,
                    letterSpacing: 0.5,
                    height: 1.2,
                    color: seleccionado
                        ? StyleMateTheme.contrast
                        : StyleMateTheme.muted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Ancho del texto con el estilo real del segmento, para que ambos botones
  /// midan lo mismo sin estirarse al doble del contenido.
  double _anchoTexto(BuildContext context, String texto) {
    final painter = TextPainter(
      text: TextSpan(
        text: texto,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
          height: 1.2,
          fontFamily: StyleMateTheme.kFontFamily,
          fontFamilyFallback: StyleMateTheme.fontFamilyFallback,
        ),
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    return painter.width;
  }
}

/// Segmento compacto de la pestaña Historial (Historial / Calendario /
/// Estadísticas). Se muestran los tres en una sola línea; el área táctil
/// conserva 48 px aunque la píldora visual sea más pequeña que un chip.
class HistorialSegmento extends StatelessWidget {
  const HistorialSegmento({
    super.key,
    required this.clave,
    required this.etiqueta,
    required this.seleccionado,
    required this.onTap,
  });

  final String clave;
  final String etiqueta;
  final bool seleccionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: seleccionado,
      label: etiqueta,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey<String>(clave),
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 48,
            child: Center(
              child: Container(
                height: 32,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: seleccionado
                      ? StyleMateTheme.secondary
                      : StyleMateTheme.complementary,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: seleccionado
                        ? StyleMateTheme.primary
                        : StyleMateTheme.line,
                    width: seleccionado ? 1.5 : 1,
                  ),
                ),
                // TASK-138: sin FittedBox por segmento; los tres comparten el
                // mismo tamaño de letra y solo se recortan si no hay ancho.
                child: Text(
                  etiqueta,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: seleccionado
                        ? FontWeight.w600
                        : FontWeight.w500,
                    letterSpacing: 0.2,
                    color: StyleMateTheme.contrast,
                    height: 1.2,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
