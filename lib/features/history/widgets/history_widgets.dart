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
  });

  final String texto;
  final IconData? icono;
  final String? etiquetaAccion;
  final VoidCallback? onAccion;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: liveRegion,
      label: texto,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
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
                  Icon(icono, size: 18, color: StyleMateTheme.primary),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    texto,
                    style: const TextStyle(
                      fontSize: 12,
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

/// Indicadores de la celda del calendario: contorno = planificado, check =
/// usado, ambos cuando hay los dos. Nunca solo color (TASK-055 §4.2).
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
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: StyleMateTheme.primary, width: 1.5),
            ),
          ),
        if (usados > 0) ...[
          if (planificados > 0) const SizedBox(width: 3),
          const Icon(
            flutter.Icons.check,
            key: ValueKey<String>('indicador-usado'),
            size: 11,
            color: StyleMateTheme.contrast,
          ),
        ],
      ],
    );
  }
}
