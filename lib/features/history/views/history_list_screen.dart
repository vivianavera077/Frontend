import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/widgets/history_widgets.dart';
import 'package:stylemate/features/outfit/outfit_routes.dart';

/// P21 — Historial de la cuenta autenticada (RF-601/612, CP-37/43).
///
/// Tarjetas compactas con miniaturas reales, fecha de creación, ocasión,
/// estado literal del contrato, resumen y fechas complementarias. El detalle
/// se abre dentro de la pestaña Historial, sin ruta paralela a P20.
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
    return SingleChildScrollView(
      key: const ValueKey<String>('p21-scroll'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          switch (viewModel.estado) {
            EstadoCargaHistorial.cargando => _cargando(),
            EstadoCargaHistorial.vacio => _vacio(context),
            EstadoCargaHistorial.error => _error(context),
            EstadoCargaHistorial.listo => _lista(context),
          },
        ],
      ),
    );
  }

  Widget _cargando() {
    return Semantics(
      liveRegion: true,
      label: 'Estamos cargando tu historial…',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Estamos cargando tu historial…',
            key: ValueKey<String>('cargando-historial'),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: StyleMateTheme.contrast,
            ),
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < 2; i++) ...[
            Container(
              key: ValueKey<String>('esqueleto-historial-$i'),
              height: 92,
              decoration: BoxDecoration(
                color: StyleMateTheme.disabledBackground,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  Widget _vacio(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: StyleMateTheme.secondary,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              'Todavía no tienes outfits en tu historial.',
              key: ValueKey<String>('historial-vacio'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Guarda una propuesta para verla aquí con sus fotos y su estado.',
            style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: StyleMateConstants.buttonHeight,
            child: FilledButton(
              key: const ValueKey('historial-generar'),
              onPressed: () =>
                  Navigator.of(context).pushNamed(OutfitRoutes.generar),
              style: FilledButton.styleFrom(
                backgroundColor: StyleMateTheme.primary,
              ),
              child: const Text('Generar outfit'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _error(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HistorialFranja(
            texto: 'No pudimos cargar tu historial',
            icono: Icons.error_outline,
          ),
          Text(
            viewModel.mensajeError ?? 'No pudimos cargar tu historial.',
            style: const TextStyle(
              fontSize: 12,
              color: StyleMateTheme.contrast,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: StyleMateConstants.buttonHeight,
            child: FilledButton(
              key: const ValueKey('reintentar-historial'),
              onPressed: viewModel.cargar,
              style: FilledButton.styleFrom(
                backgroundColor: StyleMateTheme.primary,
              ),
              child: const Text('Reintentar'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _lista(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // TASK-085: la cabecera «Historial / Tus outfits» ya la dibuja el shell
        // (TASK-070); repetir el título aquí era un duplicado visual.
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
            icono: Icons.check_circle_outline,
            etiquetaAccion: 'Entendido',
            onAccion: viewModel.descartarAviso,
          ),
        ],
        for (final outfit in viewModel.outfits) ...[
          _tarjeta(outfit),
          const SizedBox(height: 14),
        ],
      ],
    );
  }

  /// TASK-085: la fecha real se escribe en forma natural («Guardado el 30 de
  /// noviembre de 2026»). Sin fecha, texto discreto y gramaticalmente correcto:
  /// nunca «Guardado el fecha no disponible» ni «Outfit del fecha…».
  static String guardadoTexto(ResumenOutfitHistorial outfit) =>
      outfit.tieneFechaCreacion
      ? 'Guardado el ${outfit.fechaCreacionLegible}'
      : 'Guardado';

  static String tituloTexto(ResumenOutfitHistorial outfit) =>
      outfit.tieneFechaCreacion
      ? 'Outfit del ${outfit.fechaCreacionLegible}'
      : 'Outfit guardado';

  Widget _tarjeta(ResumenOutfitHistorial outfit) {
    final miniaturas = viewModel.miniaturasDe(outfit);
    final contexto = viewModel.contextoDe(outfit);
    return Semantics(
      container: true,
      label:
          '${tituloTexto(outfit)}. '
          'Estado: ${outfit.estado.etiqueta.toLowerCase()}.',
      child: Container(
        key: ValueKey<String>('tarjeta-historial-${outfit.id}'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: StyleMateTheme.complementary,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: StyleMateTheme.cardBorder),
        ),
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
                if (outfit.miniaturaIds.length > miniaturas.length)
                  Text(
                    'y ${outfit.miniaturaIds.length - miniaturas.length} '
                    'prendas más',
                    style: const TextStyle(
                      fontSize: 11,
                      color: StyleMateTheme.muted,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    tituloTexto(outfit),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.contrast,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                HistorialEstadoChip(estado: outfit.estado),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              guardadoTexto(outfit),
              style: const TextStyle(
                fontSize: 12,
                color: StyleMateTheme.muted,
                height: 1.3,
              ),
            ),
            if (contexto.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                contexto,
                style: const TextStyle(
                  fontSize: 12,
                  color: StyleMateTheme.muted,
                  height: 1.3,
                ),
              ),
            ],
            if (outfit.resumen.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                outfit.resumen,
                style: const TextStyle(
                  fontSize: 12,
                  color: StyleMateTheme.contrast,
                  height: 1.4,
                ),
              ),
            ],
            if (outfit.ultimoUso != null) ...[
              const SizedBox(height: 6),
              Semantics(
                label: 'Último uso: ${FechaCivil.legible(outfit.ultimoUso)}',
                child: Text(
                  'Último uso: ${FechaCivil.legible(outfit.ultimoUso)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: StyleMateTheme.muted,
                    height: 1.3,
                  ),
                ),
              ),
            ],
            if (outfit.planes.isNotEmpty)
              for (final fecha in outfit.planes)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Semantics(
                    label: 'Planificado: ${FechaCivil.legible(fecha)}',
                    child: Text(
                      'Planificado: ${FechaCivil.legible(fecha)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: StyleMateTheme.muted,
                        height: 1.3,
                      ),
                    ),
                  ),
                ),
            const SizedBox(height: 8),
            HistorialFilaBoton(
              clave: 'ver-detalle-${outfit.id}',
              etiqueta: 'Ver detalle',
              icono: Icons.chevron_right,
              onPressed: () => onAbrirDetalle(outfit),
            ),
          ],
        ),
      ),
    );
  }
}
