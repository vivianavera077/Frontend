// TASK-009: `flutter.Icons` evita el glifo incorrecto de `material_ui`.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/auth/widgets/auth_header.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/views/history_dialogs.dart';
import 'package:stylemate/features/history/widgets/history_widgets.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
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

  /// Resuelve las fotos de los productos citados en la instantánea. Un fallo
  /// conserva el color de reserva; la instantánea no se reescribe.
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
      // El selector ya limita `lastDate`; esta guarda cubre reintentos y
      // cualquier inyección externa. El botón no envía nada.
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
    final fecha =
        fechaReintento ??
        await pedirFechaPlan(
          context: context,
          hoy: hoy,
          picker: widget.selectorFecha,
        );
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
    return Scaffold(
      backgroundColor: StyleMateTheme.complementary,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: StyleMateConstants.appMaxWidth.toDouble(),
            ),
            child: SingleChildScrollView(
              key: const ValueKey<String>('detalle-historial-scroll'),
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(height: 4),
                        StyleMateHeader(
                          kicker: 'Historial / Detalle',
                          title: 'Detalle del outfit',
                          subtitle: '',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _avisos(),
                  switch (vm.estado) {
                    EstadoDetalleHistorial.cargando => _cargando(),
                    EstadoDetalleHistorial.error => _error(),
                    EstadoDetalleHistorial.listo => _contenido(vm.detalle!),
                  },
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _avisos() {
    final compartido = widget.viewModel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_avisoLocal != null)
          HistorialFranja(texto: _avisoLocal!, icono: Icons.event_busy),
        if (compartido.aviso != null)
          HistorialFranja(
            texto: compartido.aviso!,
            icono: Icons.check_circle_outline,
            etiquetaAccion: 'Entendido',
            onAccion: compartido.descartarAviso,
          ),
        if (compartido.avisoRepeticion != null)
          HistorialFranja(
            texto: compartido.avisoRepeticion!,
            icono: Icons.history,
            etiquetaAccion: 'Entendido',
            onAccion: compartido.descartarAvisoRepeticion,
          ),
        if (compartido.claveConError == _claveAccion &&
            compartido.mensajeErrorAccion != null)
          HistorialFranja(
            texto: compartido.mensajeErrorAccion!,
            icono: Icons.error_outline,
            etiquetaAccion: 'Reintentar',
            onAccion: _reintentar,
          ),
      ],
    );
  }

  Widget _cargando() {
    return Semantics(
      liveRegion: true,
      label: 'Estamos cargando el detalle…',
      child: const Text(
        'Estamos cargando el detalle…',
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: StyleMateTheme.contrast,
        ),
      ),
    );
  }

  Widget _error() {
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HistorialFranja(
            texto:
                widget.detailViewModel.mensajeError ??
                'No pudimos cargar el detalle.',
            icono: Icons.error_outline,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: StyleMateConstants.buttonHeight,
            child: FilledButton(
              key: const ValueKey('reintentar-detalle'),
              onPressed: () => widget.detailViewModel.cargar(widget.outfitId),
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

  String _contexto(DetalleHistorial d) {
    final partes = <String>[
      if (d.tieneFechaCreacion) d.fechaCreacionLegible,
      if (d.ocasion != null)
        'Ocasión: ${GenerationOptions.etiquetaOcasion(d.ocasion!).isEmpty ? d.ocasion : GenerationOptions.etiquetaOcasion(d.ocasion!)}',
      if (d.clima != null)
        'Clima: ${GenerationOptions.etiquetaClima(d.clima!).isEmpty ? d.clima : GenerationOptions.etiquetaClima(d.clima!)}',
      if (d.calzado != null) 'Calzado: ${d.calzado}',
    ];
    final accesorios = d.items.where((i) => i.rol == 'accesorio').length;
    if (accesorios > 0) {
      partes.add('Accesorios: $accesorios');
    }
    if (d.items.any((i) => i.rol == 'cartera')) {
      partes.add('Cartera');
    }
    if (d.items.any((i) => i.rol == 'chaqueta')) {
      partes.add('Chaqueta');
    }
    return partes.join(' · ');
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
        Semantics(
          label: _contexto(detalle),
          child: Text(
            _contexto(detalle),
            style: const TextStyle(
              fontSize: 12,
              color: StyleMateTheme.muted,
              height: 1.4,
            ),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Tu conjunto',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
          ),
        ),
        const SizedBox(height: 8),
        for (final item in principales) _pieza(item),
        if (accesorios.isNotEmpty) ...[
          const SizedBox(height: 12),
          const _TituloBloque(titulo: 'Accesorios'),
          for (final item in accesorios) _pieza(item, total: accesorios.length),
        ],
        if (cartera.isNotEmpty) ...[
          const SizedBox(height: 12),
          const _TituloBloque(titulo: 'Cartera'),
          for (final item in cartera) _pieza(item),
        ],
        if (chaqueta.isNotEmpty) ...[
          const SizedBox(height: 12),
          const _TituloBloque(titulo: 'Chaqueta'),
          for (final item in chaqueta) _pieza(item),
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
          // TASK-085: sin fecha real se muestra un texto sobrio, sin «el/de».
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
        // Planificar y marcar como usado siguen siendo acciones distintas y
        // ambas disponibles: una planificación previa no bloquea la siguiente.
        HistorialFilaBoton(
          clave: 'planificar-detalle',
          etiqueta: 'Planificar fecha',
          icono: Icons.calendar_month,
          onPressed: () => _planificar(),
        ),
        HistorialFilaBoton(
          clave: 'marcar-usado-detalle',
          etiqueta: 'Marcar como usado',
          icono: Icons.check_circle_outline,
          onPressed: () => _marcarComoUsado(),
        ),
      ],
    );
  }

  Widget _pieza(ItemGuardado item, {int? total}) {
    final disponible = widget.viewModel.sigueDisponible(item.garmentId);
    final esAccesorio = item.rol == 'accesorio' && total != null && total > 0;
    final subtipo = item.subtipo?.trim() ?? '';
    final etiqueta = subtipo.isEmpty
        ? item.etiquetaRol
        : '${item.etiquetaRol} · $subtipo';
    final etiquetaPrenda = widget.viewModel.etiquetaDe(item.garmentId);
    return Semantics(
      container: true,
      label: esAccesorio
          ? 'Foto de $etiqueta, accesorio ${item.posicion + 1} de $total: '
                '$etiquetaPrenda'
                '${disponible ? '' : '. Esta prenda ya no está disponible.'}'
          : 'Foto de ${item.etiquetaRol}: $etiquetaPrenda'
                '${disponible ? '' : '. Esta prenda ya no está disponible.'}',
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HistorialMiniatura(
              // TASK-085: se prefiere la URL firmada resuelta por el adaptador
              // del detalle antes que la instantánea del armario.
              foto:
                  widget.detailViewModel.detalle?.fotoUrlDe(item.garmentId) ??
                  widget.viewModel.fotoDe(item.garmentId),
              etiqueta: 'Foto de ${item.etiquetaRol}: $etiquetaPrenda',
              tamano: 56,
              disponible: disponible,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    etiqueta,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.contrast,
                      height: 1.3,
                    ),
                  ),
                  if (esAccesorio) ...[
                    const SizedBox(height: 2),
                    Semantics(
                      container: true,
                      child: Text(
                        'Pieza ${item.posicion + 1} de $total',
                        key: ValueKey<String>(
                          'pieza-historial-${item.posicion}-de-$total',
                        ),
                        style: const TextStyle(
                          fontSize: 11,
                          color: StyleMateTheme.muted,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 2),
                  Text(
                    etiquetaPrenda,
                    style: const TextStyle(
                      fontSize: 12,
                      color: StyleMateTheme.muted,
                      height: 1.3,
                    ),
                  ),
                  if (!disponible)
                    const Text(
                      'Esta prenda ya no está disponible',
                      style: TextStyle(
                        fontSize: 11,
                        color: StyleMateTheme.muted,
                        height: 1.3,
                      ),
                    ),
                ],
              ),
            ),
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
