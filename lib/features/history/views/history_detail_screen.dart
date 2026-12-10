// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_error_state.dart';
import 'package:stylemate/core/widgets/stylemate_header.dart';
import 'package:stylemate/core/widgets/stylemate_loading.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/views/history_dialogs.dart';
import 'package:stylemate/features/history/widgets/history_widgets.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/outfit/views/maquillaje_detalle.dart';

/// Detalle de la instantánea histórica (RF-602/612, CP-43).
///
/// Todo lo que se muestra viene del detalle guardado: piezas, accesorios,
/// cartera, chaqueta, maquillaje, explicación y fechas. No se relee el perfil,
/// no se recalcula nada y no se reabre el ancla de P19.
class HistoryDetailScreen extends StatefulWidget {
  HistoryDetailScreen({
    super.key,
    required this.outfitId,
    required this.viewModel,
    required this.onVolver,
    this.selectorFecha,
    DetalleHistorialViewModel? detailViewModel,
    this.resolverFotoMaquillaje,
  }) : detailViewModel =
           detailViewModel ??
           DetalleHistorialViewModel(service: viewModel.service);

  final String outfitId;
  final HistorialViewModel viewModel;
  final DetalleHistorialViewModel detailViewModel;
  final VoidCallback onVolver;
  final FechaPicker? selectorFecha;

  /// Contrato v7: solo resuelve URLs firmadas de la instantánea guardada;
  /// nunca vuelve a consultar al agente ni cambia el maquillaje guardado.
  final Future<String> Function(String fotoPath)? resolverFotoMaquillaje;

  @override
  State<HistoryDetailScreen> createState() => _HistoryDetailScreenState();
}

class _HistoryDetailScreenState extends State<HistoryDetailScreen> {
  String? _claveAccion;
  String? _fechaAccion;
  String? _solicitudAccion;
  String? _avisoLocal;
  Map<String, String> _maquillajeFotoUrls = const <String, String>{};

  @override
  void initState() {
    super.initState();
    widget.detailViewModel.addListener(_onCambio);
    widget.viewModel.addListener(_onCambio);
    widget.detailViewModel.cargar(widget.outfitId);
    widget.viewModel.verificarRepeticion(outfitId: widget.outfitId);
  }

  void _onCambio() {
    if (!mounted) {
      return;
    }
    setState(() {});
    _resolverFotosMaquillaje();
  }

  Future<void> _resolverFotosMaquillaje() async {
    final resolver = widget.resolverFotoMaquillaje;
    final productos = widget.detailViewModel.detalle?.maquillaje?.productos;
    if (resolver == null || productos == null || productos.isEmpty) {
      return;
    }
    final urls = <String, String>{};
    for (final producto in productos) {
      if (producto.fotoPath.isEmpty) {
        continue;
      }
      try {
        final url = await resolver(producto.fotoPath);
        if (url.isNotEmpty) {
          urls[producto.fotoPath] = url;
        }
      } catch (_) {
        // Sin miniatura se muestra el color; el producto guardado sigue igual.
      }
    }
    if (mounted && urls.isNotEmpty) {
      setState(() => _maquillajeFotoUrls = urls);
    }
  }

  @override
  void dispose() {
    widget.detailViewModel.removeListener(_onCambio);
    widget.viewModel.removeListener(_onCambio);
    super.dispose();
  }

  String _nuevaSolicitud() => DateTime.now().microsecondsSinceEpoch.toString();

  Future<void> _marcarComoUsado({DateTime? fechaReintento}) async {
    final hoy = FechaCivil.hoy();
    final fecha =
        fechaReintento ??
        await pedirFechaUso(
          context: context,
          hoy: hoy,
          picker: widget.selectorFecha,
        );
    if (fecha == null || !mounted) {
      return;
    }
    final civil = FechaCivil.aTexto(fecha);
    if (FechaCivil.esFutura(civil, hoy: hoy)) {
      setState(() => _avisoLocal = HistoryMessages.fechaFutura);
      return;
    }
    _avisoLocal = null;
    final solicitud = fechaReintento == null
        ? _nuevaSolicitud()
        : _solicitudAccion!;
    _claveAccion = 'uso:$solicitud';
    _fechaAccion = civil;
    _solicitudAccion = solicitud;
    await widget.viewModel.registrarUso(
      outfitId: widget.outfitId,
      fechaUso: civil,
      solicitudId: solicitud,
      hoy: FechaCivil.aTexto(hoy),
    );
  }

  Future<void> _planificar({DateTime? fechaReintento}) async {
    final hoy = FechaCivil.hoy();
    DateTime? fecha = fechaReintento;
    if (fecha == null) {
      // TASK-209: límite real del backend; si falla, el selector abre normal.
      final limite = await LimitePlanificacion.consultar(
        widget.viewModel.service,
        widget.outfitId,
      );
      if (!mounted) {
        return;
      }
      fecha = await pedirFechaPlan(
        context: context,
        hoy: hoy,
        primeraFecha: limite?.primeraFecha,
        umbralDias: limite?.umbralDias,
        picker: widget.selectorFecha,
      );
    }
    if (fecha == null || !mounted) {
      return;
    }
    final civil = FechaCivil.aTexto(fecha);
    final solicitud = fechaReintento == null
        ? _nuevaSolicitud()
        : _solicitudAccion!;
    _claveAccion = 'plan:$solicitud';
    _fechaAccion = civil;
    _solicitudAccion = solicitud;
    await widget.viewModel.crearPlan(
      outfitId: widget.outfitId,
      fecha: civil,
      hoy: FechaCivil.aTexto(hoy),
      solicitudId: solicitud,
    );
  }

  void _reintentar() {
    final clave = _claveAccion;
    final fecha = _fechaAccion;
    if (clave == null || fecha == null) {
      return;
    }
    final civil = FechaCivil.desdeTexto(fecha);
    if (civil == null) {
      return;
    }
    if (clave.startsWith('uso:')) {
      _marcarComoUsado(fechaReintento: civil);
    } else if (clave.startsWith('plan:')) {
      _planificar(fechaReintento: civil);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.detailViewModel;
    return StyleMateScreen(
      appBar: null,
      padding: const EdgeInsets.fromLTRB(8, 16, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              button: true,
              label: 'Volver al historial',
              child: SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  key: const ValueKey('volver-historial'),
                  tooltip: 'Volver al historial',
                  icon: const Icon(
                    flutter.Icons.arrow_back,
                    color: StyleMateTheme.primary,
                  ),
                  onPressed: widget.onVolver,
                ),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(left: 16),
            child: StyleMateHeader(title: 'Detalle del outfit'),
          ),
          const SizedBox(height: 20),
          _avisos(),
          switch (vm.estado) {
            EstadoDetalleHistorial.cargando => StyleMateLoading(
              message: 'Estamos cargando el detalle…',
            ),
            EstadoDetalleHistorial.error => StyleMateErrorState(
              message:
                  widget.detailViewModel.mensajeError ??
                  'No pudimos cargar el detalle.',
              onRetry: () => widget.detailViewModel.cargar(widget.outfitId),
            ),
            EstadoDetalleHistorial.listo => _contenido(vm.detalle!),
          },
        ],
      ),
    );
  }

  Widget _avisos() {
    final compartido = widget.viewModel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_avisoLocal != null)
          HistorialFranja(texto: _avisoLocal!, icono: flutter.Icons.event_busy),
        if (compartido.aviso != null)
          HistorialFranja(
            texto: compartido.aviso!,
            icono: flutter.Icons.check_circle_outline,
            etiquetaAccion: 'Entendido',
            onAccion: compartido.descartarAviso,
          ),
        if (compartido.avisoRepeticion != null)
          HistorialFranja(
            texto: compartido.avisoRepeticion!,
            icono: flutter.Icons.history,
            etiquetaAccion: 'Entendido',
            onAccion: compartido.descartarAvisoRepeticion,
            compacta: true,
          ),
        if (compartido.claveConError == _claveAccion &&
            compartido.mensajeErrorAccion != null)
          HistorialFranja(
            texto: compartido.mensajeErrorAccion!,
            icono: flutter.Icons.error_outline,
            etiquetaAccion: 'Reintentar',
            onAccion: _reintentar,
          ),
      ],
    );
  }

  Widget _contenido(DetalleHistorial detalle) {
    final principales = detalle.itemsOrdenados
        .where(
          (i) => !<String>{'accesorio', 'cartera', 'chaqueta'}.contains(i.rol),
        )
        .toList(growable: false);
    final accesorios = detalle.itemsOrdenados
        .where((i) => i.rol == 'accesorio')
        .toList(growable: false);
    final cartera = detalle.itemsOrdenados
        .where((i) => i.rol == 'cartera')
        .toList(growable: false);
    final chaqueta = detalle.itemsOrdenados
        .where((i) => i.rol == 'chaqueta')
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Tu conjunto',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
          ),
        ),
        const SizedBox(height: 8),
        _piezas(principales),
        if (accesorios.isNotEmpty) ...[
          const SizedBox(height: 12),
          const _TituloBloque(titulo: 'Accesorios'),
          const SizedBox(height: 8),
          _piezas(accesorios, total: accesorios.length),
        ],
        if (cartera.isNotEmpty) ...[
          const SizedBox(height: 12),
          const _TituloBloque(titulo: 'Cartera'),
          const SizedBox(height: 8),
          _piezas(cartera),
        ],
        if (chaqueta.isNotEmpty) ...[
          const SizedBox(height: 12),
          const _TituloBloque(titulo: 'Chaqueta'),
          const SizedBox(height: 8),
          _piezas(chaqueta),
        ],
        if (detalle.maquillaje != null) ...[
          const SizedBox(height: 16),
          MaquillajeDetalle(
            maquillaje: detalle.maquillaje!,
            fotoUrls: _maquillajeFotoUrls,
          ),
        ],
        if (detalle.explicacion.isNotEmpty) ...[
          const SizedBox(height: 16),
          const _TituloBloque(titulo: 'Sugerencias del asistente'),
          const SizedBox(height: 6),
          Semantics(
            container: true,
            label: detalle.explicacion,
            child: Text(
              detalle.explicacion,
              style: const TextStyle(
                fontSize: 12,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        const _TituloBloque(titulo: 'Fechas'),
        const SizedBox(height: 6),
        Semantics(
          label: detalle.tieneFechaCreacion
              ? 'Creado: ${detalle.fechaCreacionLegible}'
              : 'Fecha no disponible',
          child: Text(
            detalle.tieneFechaCreacion
                ? 'Creado: ${detalle.fechaCreacionLegible}'
                : 'Fecha no disponible',
            style: const TextStyle(
              fontSize: 12,
              color: StyleMateTheme.muted,
              height: 1.4,
            ),
          ),
        ),
        for (final fecha in detalle.planes)
          Semantics(
            label: 'Planificado: ${FechaCivil.legible(fecha)}',
            child: Text(
              'Planificado: ${FechaCivil.legible(fecha)}',
              style: const TextStyle(
                fontSize: 12,
                color: StyleMateTheme.muted,
                height: 1.4,
              ),
            ),
          ),
        for (final evento in detalle.eventos)
          Semantics(
            label: 'Usado: ${evento.fechaLegible}',
            child: Text(
              'Usado: ${evento.fechaLegible}',
              style: const TextStyle(
                fontSize: 12,
                color: StyleMateTheme.muted,
                height: 1.4,
              ),
            ),
          ),
        const SizedBox(height: 20),
        HistorialFilaBoton(
          clave: 'planificar-detalle',
          etiqueta: 'Planificar fecha',
          icono: flutter.Icons.calendar_month,
          onPressed: () => _planificar(),
        ),
        HistorialFilaBoton(
          clave: 'marcar-usado-detalle',
          etiqueta: 'Marcar como usado',
          icono: flutter.Icons.check_circle_outline,
          onPressed: () => _marcarComoUsado(),
        ),
      ],
    );
  }

  /// Rejilla de prendas de dos columnas por fila (TASK-205). Cada minicuadro
  /// tiene la misma altura y muestra la foto real con su etiqueta; una foto
  /// ausente no se inventa.
  Widget _piezas(List<ItemGuardado> items, {int? total}) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i += 2)
          Padding(
            padding: EdgeInsets.only(bottom: i + 2 < items.length ? 10 : 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _cuadroPrenda(items[i], total: total)),
                const SizedBox(width: 10),
                Expanded(
                  child: i + 1 < items.length
                      ? _cuadroPrenda(items[i + 1], total: total)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// Minicuadro de una prenda: foto real a altura uniforme y etiqueta legible
  /// (`etiquetaDe`, con el rol como respaldo si el inventario no la conoce).
  Widget _cuadroPrenda(ItemGuardado item, {int? total}) {
    final disponible = widget.viewModel.sigueDisponible(item.garmentId);
    final esAccesorio = item.rol == 'accesorio' && total != null && total > 0;
    final rol = item.etiquetaRol;
    final nombre = widget.viewModel.etiquetaDe(item.garmentId);
    final titulo = nombre == 'Prenda' && rol.isNotEmpty ? rol : nombre;
    final subtipo = item.subtipo?.trim() ?? '';
    final secundaria = <String>[
      if (rol.isNotEmpty && rol != titulo) rol,
      if (subtipo.isNotEmpty) subtipo,
      if (esAccesorio) 'Pieza ${item.posicion + 1} de $total',
    ].join(' · ');
    final foto =
        widget.detailViewModel.detalle?.fotoUrlDe(item.garmentId) ??
        widget.viewModel.fotoDe(item.garmentId);
    final etiquetaFoto = 'Foto de $rol: $nombre';
    return Semantics(
      container: true,
      label:
          '$etiquetaFoto'
          '${disponible ? '' : '. Esta prenda ya no está disponible.'}',
      child: Container(
        height: 188,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: StyleMateTheme.surfaceVariant,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: StyleMateTheme.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: StyleMatePhoto(
                  imageUrl: foto?.trim() ?? '',
                  semanticLabel: etiquetaFoto,
                  fit: BoxFit.cover,
                  cacheWidth: 320,
                  backgroundColor: StyleMateTheme.complementary,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              titulo,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
                height: 1.25,
              ),
            ),
            if (secundaria.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                secundaria,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: StyleMateTheme.muted,
                  height: 1.25,
                ),
              ),
            ],
            if (!disponible) ...[
              const SizedBox(height: 2),
              const Text(
                'Esta prenda ya no está disponible',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  color: StyleMateTheme.muted,
                  height: 1.25,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TituloBloque extends StatelessWidget {
  const _TituloBloque({required this.titulo});

  final String titulo;

  @override
  Widget build(BuildContext context) => Text(
    titulo,
    style: const TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: StyleMateTheme.contrast,
      height: 1.3,
    ),
  );
}
