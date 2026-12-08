// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';
import 'package:stylemate/core/widgets/stylemate_empty_state.dart';
import 'package:stylemate/core/widgets/stylemate_error_state.dart';
import 'package:stylemate/core/widgets/stylemate_loading.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/widgets/history_widgets.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

/// P21 — Historial de la cuenta autenticada (RF-601/612, CP-37/43).
///
/// TASK-129: tarjetas mínimas con miniaturas reales y la fecha breve de
/// guardado, agrupadas por mes con el mes actual arriba. El detalle se abre
/// tocando la tarjeta, dentro de la pestaña Historial, sin ruta paralela.
class HistoryListScreen extends StatelessWidget {
  const HistoryListScreen({
    super.key,
    required this.viewModel,
    required this.onAbrirDetalle,
  });

  final HistorialViewModel viewModel;
  final void Function(ResumenOutfitHistorial outfit) onAbrirDetalle;

  @override
  Widget build(BuildContext context) {
    return StyleMateScreen(
      appBar: null,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          switch (viewModel.estado) {
            EstadoCargaHistorial.cargando => StyleMateLoading(
              message: 'Estamos cargando tu historial…',
            ),
            EstadoCargaHistorial.vacio => _vacio(context),
            EstadoCargaHistorial.error => StyleMateErrorState(
              message:
                  viewModel.mensajeError ?? 'No pudimos cargar tu historial.',
              onRetry: viewModel.cargar,
            ),
            EstadoCargaHistorial.listo => _lista(),
          },
        ],
      ),
    );
  }

  Widget _vacio(BuildContext context) {
    return StyleMateEmptyState(
      title: 'Todavía no tienes outfits en tu historial.',
      message:
          'Guarda una propuesta para verla aquí con sus fotos y '
          'su estado.',
      icon: flutter.Icons.history,
      actionLabel: 'Generar outfit',
      // TASK-149: misma ruta, argumentos y modo que el «+» de Mi armario.
      onAction: () => Navigator.of(context).pushNamed(WardrobeRoutes.register),
    );
  }

  Widget _lista() {
    final grupos = _gruposPorMes();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Guardar conserva el outfit. Planificar y confirmar su uso son '
          'acciones distintas.',
          style: TextStyle(
            fontSize: 12,
            color: StyleMateTheme.muted,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        if (viewModel.aviso != null) ...[
          HistorialFranja(
            texto: viewModel.aviso!,
            icono: flutter.Icons.check_circle_outline,
            etiquetaAccion: 'Entendido',
            onAccion: viewModel.descartarAviso,
          ),
        ],
        for (final grupo in grupos) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              grupo.etiqueta,
              key: ValueKey<String>('mes-${grupo.etiqueta}'),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: StyleMateTheme.contrast,
                height: 1.3,
              ),
            ),
          ),
          for (final outfit in grupo.outfits) ...[
            _tarjeta(outfit),
            const SizedBox(height: 12),
          ],
        ],
      ],
    );
  }

  /// La fecha real se escribe en forma natural. Sin fecha, texto discreto y
  /// gramaticalmente correcto: nunca «Guardado el fecha no disponible».
  static String guardadoTexto(ResumenOutfitHistorial outfit) =>
      outfit.tieneFechaCreacion
      ? 'Guardado el ${outfit.fechaCreacionLegible}'
      : 'Sin fecha de guardado';

  static String tituloTexto(ResumenOutfitHistorial outfit) =>
      outfit.tieneFechaCreacion
      ? 'Outfit del ${outfit.fechaCreacionLegible}'
      : 'Outfit guardado';

  /// Mes de la instantánea, solo para agrupar: nunca se muestra una fecha
  /// inventada ni se altera la fecha original de la tarjeta.
  static DateTime? _mesDe(ResumenOutfitHistorial outfit) {
    final civil = FechaCivil.desdeTexto(outfit.fechaCreacion);
    if (civil != null) {
      return DateTime(civil.year, civil.month);
    }
    final texto = outfit.fechaCreacion;
    if (texto == null) {
      return null;
    }
    final fecha = DateTime.tryParse(texto.trim());
    return fecha == null ? null : DateTime(fecha.year, fecha.month);
  }

  List<_GrupoMes> _gruposPorMes() {
    final porMes = <String, List<ResumenOutfitHistorial>>{};
    final etiquetas = <String, String>{};
    final sinFecha = <ResumenOutfitHistorial>[];
    for (final outfit in viewModel.outfits) {
      final mes = _mesDe(outfit);
      if (mes == null) {
        sinFecha.add(outfit);
        continue;
      }
      final clave = '${mes.year}-${mes.month.toString().padLeft(2, '0')}';
      (porMes[clave] ??= <ResumenOutfitHistorial>[]).add(outfit);
      final nombre = FechaCivil.meses[mes.month - 1];
      etiquetas[clave] =
          '${nombre[0].toUpperCase()}${nombre.substring(1)} de ${mes.year}';
    }
    final hoy = FechaCivil.hoy();
    final mesActual = '${hoy.year}-${hoy.month.toString().padLeft(2, '0')}';
    final claves = porMes.keys.toList()
      ..sort((a, b) {
        if (a == mesActual) {
          return -1;
        }
        if (b == mesActual) {
          return 1;
        }
        return b.compareTo(a);
      });
    return <_GrupoMes>[
      for (final clave in claves) _GrupoMes(etiquetas[clave]!, porMes[clave]!),
      if (sinFecha.isNotEmpty) _GrupoMes('Sin fecha', sinFecha),
    ];
  }

  Widget _tarjeta(ResumenOutfitHistorial outfit) {
    final miniaturas = viewModel.miniaturasDe(outfit);
    return StyleMateCard(
      key: ValueKey<String>('tarjeta-historial-${outfit.id}'),
      onTap: () => onAbrirDetalle(outfit),
      semanticLabel: '${tituloTexto(outfit)}. Abrir detalle.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final id in miniaturas)
                HistorialMiniatura(
                  foto: viewModel.fotoDe(id),
                  etiqueta: 'Foto de ${viewModel.etiquetaDe(id)}',
                  disponible: viewModel.sigueDisponible(id),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            guardadoTexto(outfit),
            style: const TextStyle(
              fontSize: 12,
              color: StyleMateTheme.muted,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

/// Grupo visual del listado: un mes con su rótulo y sus outfits.
class _GrupoMes {
  const _GrupoMes(this.etiqueta, this.outfits);

  final String etiqueta;
  final List<ResumenOutfitHistorial> outfits;
}
