// Fotos reales mediante StyleMatePhoto con URLs firmadas.
// TASK-009/TASK-047: `flutter.Icons` evita el glifo incorrecto de material_ui.
// TASK-183: presentación Old Money (fondo crema, dorado, texto oscuro) sin
// cambiar datos, acciones ni estados del M6/M7.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/history/models/history_models.dart';

const Color _oro = StyleMateColors.oldMoneyGold;
const Color _texto = StyleMateColors.oldMoneyText;
const Color _crema = StyleMateColors.oldMoneyCream;
const Color _linea = StyleMateColors.oldMoneyLine;
const Color _apagado = StyleMateColors.oldMoneyMuted;

/// Café oscuro del chip «Usado» (TASK-188). Es un tono local de presentación
/// Old Money; no redefine ni sustituye los tokens compartidos.
const Color _cafeOscuro = Color(0xFF3B2E23);

/// Franja de aviso del M6 (errores, éxitos y repetición) en clave Old Money:
/// fondo crema, borde izquierdo dorado y texto oscuro. El error nunca es rojo
/// y nunca se muestran códigos, UUID ni rutas.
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
          color: _crema,
          borderRadius: BorderRadius.circular(14),
          // Un solo borde lateral dorado: con borderRadius no se pueden
          // combinar varios lados de colores distintos.
          border: const Border(left: BorderSide(color: _oro, width: 4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (icono != null) ...[
                  Icon(icono, size: compacta ? 15 : 18, color: _oro),
                  SizedBox(width: compacta ? 6 : 8),
                ],
                Expanded(
                  child: Text(
                    texto,
                    style: TextStyle(
                      fontSize: compacta ? 11 : 12,
                      color: _texto,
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

/// Acción de fila unificada del M6: 12 px, `height: 1.3`, w500, texto oscuro,
/// icono de 16 px dorado, mínimo 48 px, texto envuelto y sin `ellipsis`.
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
                Icon(icono, size: 16, color: _oro),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    etiqueta,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                      color: _texto,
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
/// Se conservan las diferencias significativas entre estados.
///
/// TASK-188: presentación Old Money en píldora.
/// - `Usado`: fondo café oscuro, texto crema.
/// - `Planificado`: fondo dorado, texto oscuro.
/// - `Guardado`: contorno dorado sobre crema, texto oscuro legible.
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
    final (Color fondo, Color texto, Color borde) = switch (estado) {
      EstadoHistorial.usado => (_cafeOscuro, _crema, _cafeOscuro),
      EstadoHistorial.planificado => (_oro, _texto, _oro),
      EstadoHistorial.guardado => (_crema, _texto, _oro),
    };
    return Semantics(
      container: true,
      label: 'Estado: ${estado.etiqueta.toLowerCase()}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: fondo,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: borde),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 14, color: texto),
            const SizedBox(width: 4),
            Text(
              estado.etiqueta,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: texto,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Miniatura real resuelta desde el inventario propio. Sin foto, fondo neutro
/// y glifo; nunca se inventa una imagen ni se reutiliza la de otra cuenta.
///
/// TASK-188: admite ajuste y colores de la caja como parámetros de estilo
/// opcionales; los valores por defecto conservan el aspecto usado por el
/// detalle y el calendario.
class HistorialMiniatura extends StatelessWidget {
  const HistorialMiniatura({
    super.key,
    required this.foto,
    required this.etiqueta,
    this.tamano = 48,
    this.disponible = true,
    this.ajuste = BoxFit.cover,
    this.colorFondo = StyleMateColors.oldMoneyPhotoBackground,
    this.colorBorde = _linea,
  });

  final String? foto;
  final String etiqueta;
  final double tamano;
  final bool disponible;
  final BoxFit ajuste;
  final Color colorFondo;
  final Color colorBorde;

  @override
  Widget build(BuildContext context) {
    final url = foto?.trim() ?? '';
    return Semantics(
      label: disponible
          ? etiqueta
          : '$etiqueta. Esta prenda ya no está disponible.',
      child: Container(
        decoration: BoxDecoration(
          color: colorFondo,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorBorde),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: SizedBox(
            width: tamano,
            height: tamano,
            child: StyleMatePhoto(
              imageUrl: url,
              semanticLabel: etiqueta,
              fit: ajuste,
              cacheWidth: (tamano * 2).round(),
              backgroundColor: colorFondo,
            ),
          ),
        ),
      ),
    );
  }
}

/// Marcadores de la celda del calendario en clave Old Money:
/// - dorado relleno = Planificado,
/// - oscuro relleno = Usado.
///
/// La forma y el texto de la celda acompañan al color, nunca depende solo de
/// él. Las claves estables `indicador-planificado` / `indicador-usado` se usan
/// en pruebas y en la leyenda.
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
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: _oro,
            ),
          ),
        if (planificados > 0 && usados > 0) const SizedBox(width: 3),
        if (usados > 0)
          Container(
            key: const ValueKey<String>('indicador-usado'),
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: _texto,
            ),
          ),
      ],
    );
  }
}

/// Selector segmentado «Semana / Mes» del calendario. Conserva 48 px de área
/// táctil por segmento, tipografía con tracking suave y las claves estables
/// `calendario-semana` / `calendario-mes`. Ambos segmentos comparten el ancho
/// del texto más largo; el seleccionado se rellena de dorado.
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
              color: _crema,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: _linea),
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
                        color: _oro,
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
                    color: seleccionado ? _texto : _apagado,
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

/// Segmento compacto de la pestaña Historial (Lista / Calendario /
/// Estadísticas). Se muestran en una sola línea; el área táctil conserva 48 px
/// aunque la píldora visual sea más pequeña que un chip. El seleccionado va en
/// dorado con texto oscuro.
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
                  color: seleccionado ? _oro : _crema,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: seleccionado ? _oro : _linea,
                    width: 1,
                  ),
                ),
                // TASK-138: sin FittedBox por segmento; los segmentos comparten
                // el mismo tamaño de letra y solo se recortan si no hay ancho.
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
                    color: seleccionado ? _texto : _apagado,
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
