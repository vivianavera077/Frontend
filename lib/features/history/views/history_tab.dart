import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/widgets/stylemate_empty_state.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/views/history_calendar_screen.dart';
import 'package:stylemate/features/history/views/history_detail_screen.dart';
import 'package:stylemate/features/history/views/history_dialogs.dart';
import 'package:stylemate/features/history/views/history_list_screen.dart';
import 'package:stylemate/features/history/widgets/history_widgets.dart';
import 'package:stylemate/features/stats/view_models/estadisticas_view_model.dart';
import 'package:stylemate/features/stats/views/estadisticas_tab.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

/// Única pestaña «Historial» del shell (TASK-055 §1). Tres segmentos —Guardados,
/// Calendario y Estadísticas (P23, TASK-061)— con estado propio. No se añade un
/// cuarto destino a la `NavigationBar` ni una ruta paralela; el tercer segmento
/// solo se construye cuando el orquestador inyecta su ViewModel real.
class HistoryTab extends StatefulWidget {
  const HistoryTab({
    super.key,
    required this.viewModel,
    this.wardrobeViewModel,
    this.selectorFecha,
    this.estadisticasViewModel,
    this.resolverFotoMaquillaje,
  });

  final HistorialViewModel viewModel;
  final WardrobeViewModel? wardrobeViewModel;
  final FechaPicker? selectorFecha;

  /// TASK-061 (M7): opcional para conservar las pantallas aprobadas de M1–M6
  /// sin agregados. En producción se inyecta el servicio HTTP con JWT.
  final EstadisticasViewModel? estadisticasViewModel;

  /// Contrato v7: resuelve fotos de productos en la instantánea histórica.
  final Future<String> Function(String fotoPath)? resolverFotoMaquillaje;

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  int _segmento = 0;
  String? _detalleId;

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onCambio);
    widget.wardrobeViewModel?.addListener(_onInventario);
    _sincronizarInventario();
    widget.viewModel.cargar();
  }

  void _onCambio() {
    if (mounted) {
      setState(() {});
    }
  }

  void _onInventario() {
    if (!mounted) {
      return;
    }
    _sincronizarInventario();
  }

  void _sincronizarInventario() {
    final inventario = widget.wardrobeViewModel;
    if (inventario == null) {
      return;
    }
    widget.viewModel.actualizarInventario(<String, Garment>{
      for (final prenda in inventario.garments) prenda.id: prenda,
    });
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onCambio);
    widget.wardrobeViewModel?.removeListener(_onInventario);
    super.dispose();
  }

  void _abrirDetalle(ResumenOutfitHistorial outfit) {
    if (!mounted || outfit.id.isEmpty) {
      return;
    }
    setState(() => _detalleId = outfit.id);
  }

  void _volverAlHistorial() {
    if (!mounted) {
      return;
    }
    setState(() => _detalleId = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_detalleId != null) {
      return HistoryDetailScreen(
        outfitId: _detalleId!,
        viewModel: widget.viewModel,
        selectorFecha: widget.selectorFecha,
        onVolver: _volverAlHistorial,
        resolverFotoMaquillaje: widget.resolverFotoMaquillaje,
      );
    }
    return StyleMateScreen(
      appBar: null,
      // La columna usa Expanded para el IndexedStack: necesita altura acotada,
      // no el scroll externo (que provoca «unbounded height» en tiempo real).
      scrollable: false,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          // TASK-129: título único, grande y centrado; sin subtítulo repetido.
          Text(
            'Historial',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 10),
          // Los tres segmentos en una sola línea, con píldoras más pequeñas.
          Row(
            children: [
              Expanded(
                child: HistorialSegmento(
                  clave: 'historial-guardados',
                  etiqueta: 'Historial',
                  seleccionado: _segmento == 0,
                  onTap: () => setState(() => _segmento = 0),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: HistorialSegmento(
                  clave: 'historial-calendario',
                  etiqueta: 'Calendario',
                  seleccionado: _segmento == 1,
                  onTap: () => setState(() => _segmento = 1),
                ),
              ),
              // Sin ViewModel de M7 no se ofrece un segmento que no puede
              // mostrar datos; la pestaña M6 queda intacta.
              if (widget.estadisticasViewModel != null) ...[
                const SizedBox(width: 6),
                Expanded(
                  child: HistorialSegmento(
                    clave: 'historial-estadisticas',
                    etiqueta: 'Estadísticas',
                    seleccionado: _segmento == 2,
                    onTap: () => setState(() => _segmento = 2),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            // Cada segmento conserva su scroll y su selección de fecha.
            // P23 es el tercer segmento de esta misma pestaña.
            child: IndexedStack(
              index: _segmento,
              children: [
                HistoryListScreen(
                  viewModel: widget.viewModel,
                  onAbrirDetalle: _abrirDetalle,
                ),
                HistoryCalendarScreen(
                  viewModel: widget.viewModel,
                  onAbrirDetalle: _abrirDetalle,
                  onVerGuardados: () => setState(() => _segmento = 0),
                  selectorFecha: widget.selectorFecha,
                ),
                if (widget.estadisticasViewModel == null)
                  const StyleMateEmptyState(
                    title: 'Estadísticas no disponibles',
                    message: 'No hay datos de esta sesión para mostrar.',
                  )
                else
                  EstadisticasTab(
                    viewModel: widget.estadisticasViewModel!,
                    fotoDe: widget.viewModel.fotoDe,
                    etiquetaDe: widget.viewModel.etiquetaDe,
                    onVerGuardados: () => setState(() => _segmento = 0),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
