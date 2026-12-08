import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_action_toolbar.dart';
import 'package:stylemate/core/widgets/stylemate_availability_badge.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';
import 'package:stylemate/core/widgets/stylemate_empty_state.dart';
import 'package:stylemate/core/widgets/stylemate_error_state.dart';
import 'package:stylemate/core/widgets/stylemate_header.dart';
import 'package:stylemate/core/widgets/stylemate_loading.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';
import 'package:stylemate/features/history/views/history_dialogs.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/outfit/models/saved_outfits_args.dart';
import 'package:stylemate/features/outfit/views/maquillaje_detalle.dart';
import 'package:stylemate/features/outfit/view_models/saved_outfits_view_model.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

/// P20 — «Mis outfits guardados» (RF-314). Colección visual de outfits
/// guardados con corazón superpuesto, disponibilidad, menú de 3 puntos y
/// «Ver detalle». No añade destino a la navegación inferior.
class SavedOutfitsScreen extends StatefulWidget {
  SavedOutfitsScreen({
    super.key,
    required this.uid,
    SavedOutfitService? service,
    SavedOutfitsViewModel? viewModel,
    Map<String, Garment> inventario = const <String, Garment>{},
    this.wardrobeViewModel,
    this.onVerPropuestas,
    SavedOutfitsArgs? args,
    this.onSalirSinPila,
  }) : args = args ?? const SavedOutfitsArgs(OrigenGuardados.propuestas),
       viewModel =
           viewModel ??
           SavedOutfitsViewModel(
             service: service ?? DefaultSavedOutfitService(),
             uid: uid,
             inventario: inventario,
           );

  static const String routeName = '/outfits/guardados';

  final String uid;
  final SavedOutfitsViewModel viewModel;
  final WardrobeViewModel? wardrobeViewModel;
  final VoidCallback? onVerPropuestas;

  /// Origen de navegación: controla la etiqueta de la flecha, no el historial.
  final SavedOutfitsArgs args;

  /// Salida para ruta directa (deep link) sin pila que permita `pop()`.
  final VoidCallback? onSalirSinPila;

  @override
  State<SavedOutfitsScreen> createState() => _SavedOutfitsScreenState();
}

class _SavedOutfitsScreenState extends State<SavedOutfitsScreen> {
  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onChanged);
    widget.wardrobeViewModel?.addListener(_onWardrobeChanged);
    _sincronizarInventario();
    widget.viewModel.cargar();
  }

  void _sincronizarInventario() {
    final inventario = widget.wardrobeViewModel;
    if (inventario == null || inventario.uid != widget.uid) {
      return;
    }
    widget.viewModel.actualizarInventario(<String, Garment>{
      for (final prenda in inventario.garments) prenda.id: prenda,
    });
  }

  void _onWardrobeChanged() {
    if (!mounted) {
      return;
    }
    _sincronizarInventario();
  }

  void _onChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onChanged);
    widget.wardrobeViewModel?.removeListener(_onWardrobeChanged);
    super.dispose();
  }

  /// Etiqueta accesible (tooltip y Semantics) de la flecha, según el origen.
  String get _etiquetaVolver => widget.args.origen == OrigenGuardados.perfil
      ? 'Volver al perfil'
      : 'Volver a tus propuestas';

  void _volver() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    widget.onSalirSinPila?.call();
  }

  void _verPropuestas() {
    final accion = widget.onVerPropuestas;
    if (accion != null) {
      accion();
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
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
              label: _etiquetaVolver,
              excludeSemantics: true,
              child: SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  key: const ValueKey('volver-propuestas'),
                  tooltip: _etiquetaVolver,
                  icon: const Icon(
                    flutter.Icons.arrow_back,
                    color: StyleMateTheme.primary,
                  ),
                  onPressed: _volver,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 4),
                StyleMateHeader(
                  kicker: 'Outfits',
                  title: 'Mis outfits guardados',
                  subtitle:
                      'Conjuntos que guardaste desde tus propuestas, '
                      'con las fotos de tus prendas.',
                ),
                const SizedBox(height: 20),
                _contenido(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _contenido() {
    switch (widget.viewModel.estado) {
      case EstadoGuardados.cargando:
        return StyleMateLoading(
            message: 'Estamos cargando tus outfits guardados…');
      case EstadoGuardados.listo:
        return _lista();
      case EstadoGuardados.vacio:
        return _vacio();
      case EstadoGuardados.error:
        return StyleMateErrorState(
          message: widget.viewModel.mensajeError ??
              'No pudimos cargar tus outfits guardados.',
          onRetry: widget.viewModel.cargar,
        );
    }
  }

  Widget _vacio() {
    return StyleMateEmptyState(
      title: 'Todavía no tienes outfits guardados.',
      message: 'Cuando una propuesta te guste, pulsa «Guardar outfit» y '
          'aparecerá aquí con las fotos de tus prendas.',
      icon: Icons.bookmark_border,
      actionLabel: 'Generar outfit',
      onAction: _verPropuestas,
    );
  }

  Widget _lista() {
    final viewModel = widget.viewModel;
    final fallido = viewModel.idConErrorEliminar == null
        ? <SavedOutfit>[]
        : viewModel.outfits
              .where((outfit) => outfit.id == viewModel.idConErrorEliminar)
              .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Tus outfits',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Guardar conserva la propuesta. No registra que la usaste ni la añade '
          'al calendario.',
          style: TextStyle(
            fontSize: 12,
            color: StyleMateTheme.muted,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        if (viewModel.avisoEliminar != null)
          _franjaExitoEliminar(viewModel.avisoEliminar!),
        if (fallido.isNotEmpty) _franjaErrorEliminar(viewModel, fallido.first),
        if (viewModel.hayPrendasBajas) _avisoPrendasBajas(),
        for (final outfit in viewModel.outfits) ...[
          _tarjeta(outfit, viewModel),
          const SizedBox(height: 14),
        ],
        const Text(
          'Planificar un día y confirmar que usaste el outfit se hacen por '
          'separado en «Guardados, historial y calendario».',
          style: TextStyle(
            fontSize: 11,
            color: StyleMateTheme.muted,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _avisoPrendasBajas() {
    return Semantics(
      container: true,
      child: Container(
        key: const ValueKey<String>('aviso-prendas-bajas'),
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
          border: const Border(
            left: BorderSide(color: StyleMateTheme.primary, width: 4),
          ),
        ),
        child: const Text(
          'Algunas prendas ya no están disponibles',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
          ),
        ),
      ),
    );
  }

  Future<void> _marcarComoUsado(SavedOutfit outfit) async {
    if (!widget.viewModel.puedeMarcarComoUsado(outfit.id)) return;
    final hoy = hoyEcuador();
    final solicitudId =
        'usado-${outfit.id}-${DateTime.now().microsecondsSinceEpoch}';
    final fecha = await pedirFechaUso(context: context, hoy: hoy);
    if (fecha == null || !mounted) return;
    final civil = FechaCivil.aTexto(fecha);
    await widget.viewModel.marcarComoUsado(
      outfitId: outfit.id,
      fechaUso: civil,
      solicitudId: solicitudId,
    );
  }

  String _etiquetaLegible(SavedOutfit outfit) {
    final fecha = outfit.fechaSeleccionada?.trim() ?? '';
    return fecha.isEmpty ? 'Outfit guardado' : 'Outfit del $fecha';
  }

  Widget _menuEliminar(SavedOutfit outfit) {
    final etiqueta = _etiquetaLegible(outfit);
    return Semantics(
      button: true,
      label: 'Acciones para $etiqueta',
      child: SizedBox(
        width: 48,
        height: 48,
        child: PopupMenuButton<String>(
          key: ValueKey<String>('acciones-guardado-${outfit.id}'),
          tooltip: 'Acciones para $etiqueta',
          color: StyleMateTheme.complementary,
          padding: EdgeInsets.zero,
          icon: const Icon(
            flutter.Icons.more_vert,
            color: StyleMateTheme.primary,
          ),
          itemBuilder: (_) => <PopupMenuEntry<String>>[
            PopupMenuItem<String>(
              value: 'eliminar',
              height: 48,
              child: Semantics(
                button: true,
                label: 'Eliminar outfit',
                child: const Text(
                  'Eliminar outfit',
                  style: TextStyle(
                    fontSize: 14,
                    color: StyleMateTheme.contrast,
                  ),
                ),
              ),
            ),
          ],
          onSelected: (_) => _confirmarEliminar(outfit),
        ),
      ),
    );
  }

  Future<void> _confirmarEliminar(SavedOutfit outfit) async {
    final etiqueta = _etiquetaLegible(outfit);
    final confirma = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        key: const ValueKey<String>('confirmar-eliminar-guardado-dialog'),
        backgroundColor: StyleMateTheme.complementary,
        title: const Text(
          'Eliminar outfit',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
          ),
        ),
        content: Text(
          '¿Eliminar «$etiqueta»? Se quitará este outfit de tu lista. Tus '
          'prendas y tus otros outfits no cambian.',
          key: const ValueKey<String>('confirmar-eliminar-contenido'),
          style: const TextStyle(
            fontSize: 14,
            color: StyleMateTheme.muted,
            height: 1.5,
          ),
        ),
        actions: <Widget>[
          TextButton(
            key: const ValueKey<String>('eliminar-guardado-cancel'),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop<bool>(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            key: const ValueKey<String>('eliminar-guardado-confirm'),
            onPressed: () => Navigator.of(context).pop<bool>(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirma != true || !mounted) {
      return;
    }
    await widget.viewModel.eliminarOutfit(outfit.id);
  }

  Widget _franjaExitoEliminar(String mensaje) {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const ValueKey<String>('aviso-eliminar-exito'),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
          border: const Border(
            left: BorderSide(color: StyleMateTheme.primary, width: 4),
          ),
        ),
        child: Text(
          mensaje,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
          ),
        ),
      ),
    );
  }

  Widget _franjaErrorEliminar(
    SavedOutfitsViewModel viewModel,
    SavedOutfit outfit,
  ) {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const ValueKey<String>('aviso-eliminar-error'),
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
            Text(
              viewModel.mensajeErrorEliminar ?? 'No pudimos eliminar el outfit.',
              style: const TextStyle(
                fontSize: 12,
                color: StyleMateTheme.contrast,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: StyleMateButton(
                key: const ValueKey<String>('reintentar-eliminar'),
                label: 'Reintentar',
                variant: StyleMateButtonType.secondary,
                onPressed: () => _confirmarEliminar(outfit),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tarjeta(SavedOutfit outfit, SavedOutfitsViewModel viewModel) {
    final ocasionId = outfit.ocasion ?? '';
    final climaId = outfit.clima ?? '';
    final ocasion = GenerationOptions.etiquetaOcasion(ocasionId);
    final clima = GenerationOptions.etiquetaClima(climaId);
    final contexto = <String>[
      if (ocasion.isNotEmpty || ocasionId.isNotEmpty)
        'Ocasión: ${ocasion.isEmpty ? ocasionId : ocasion}',
      if (clima.isNotEmpty || climaId.isNotEmpty)
        'Clima: ${clima.isEmpty ? climaId : clima}',
    ].join(' · ');
    return StyleMateCard(
      key: ValueKey<String>('guardado-${outfit.id}'),
      semanticLabel: _etiquetaLegible(outfit),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _etiquetaLegible(outfit),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: StyleMateTheme.contrast,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _menuEliminar(outfit),
            ],
          ),
          if (contexto.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              contexto,
              style: const TextStyle(
                fontSize: 12,
                color: StyleMateTheme.muted,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final item in outfit.itemsOrdenados)
                _miniatura(item, viewModel),
            ],
          ),
          const SizedBox(height: 8),
          _estadoYMarcarUsado(outfit, viewModel),
          if (outfit.maquillaje != null) ...[
            const SizedBox(height: 12),
            MaquillajeDetalle(maquillaje: outfit.maquillaje!),
          ],
        ],
      ),
    );
  }

  Widget _estadoYMarcarUsado(
    SavedOutfit outfit,
    SavedOutfitsViewModel viewModel,
  ) {
    final usado = viewModel.usado(outfit.id);
    final enCurso = viewModel.usoEnCurso(outfit.id);
    final mensaje = viewModel.mensajeUso(outfit.id);
    final completo = viewModel.conjuntoCompleto(outfit.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              usado == true
                  ? 'Usado'
                  : usado == false
                  ? 'Sin usar'
                  : 'Estado de uso no verificado',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: StyleMateTheme.contrast,
              ),
            ),
            SizedBox(
              height: 48,
              child: StyleMateButton(
                key: ValueKey<String>('marcar-usado-${outfit.id}'),
                label: enCurso ? 'Marcando…' : 'Marcar como usado',
                variant: StyleMateButtonType.secondary,
                icon: flutter.Icons.check_circle_outline,
                onPressed: viewModel.puedeMarcarComoUsado(outfit.id)
                    ? () => _marcarComoUsado(outfit)
                    : null,
              ),
            ),
          ],
        ),
        if (!completo)
          const Text(
            'Faltan piezas para formar un conjunto completo.',
            style: TextStyle(fontSize: 11, color: StyleMateTheme.contrast),
          ),
        if (mensaje != null)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                mensaje,
                style: const TextStyle(
                  fontSize: 11,
                  color: StyleMateTheme.contrast,
                  height: 1.3,
                ),
              ),
            ),
          ),
        if (viewModel.puedeReintentarUso(outfit.id))
          SizedBox(
            height: 48,
            child: StyleMateButton(
              label: 'Reintentar uso',
              variant: StyleMateButtonType.secondary,
              onPressed: () => viewModel.reintentarUso(outfit.id),
            ),
          ),
      ],
    );
  }

  Widget _miniatura(ItemGuardado item, SavedOutfitsViewModel viewModel) {
    final foto = viewModel.fotoDe(item.garmentId);
    final disponible = viewModel.sigueDisponible(item.garmentId);
    final etiqueta =
        'Foto de ${item.etiquetaRol}: ${viewModel.etiquetaDe(item.garmentId)}';
    return Semantics(
      label: disponible
          ? etiqueta
          : '$etiqueta. Esta prenda ya no está disponible.',
      child: SizedBox(
        width: 72,
        child: Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 64,
                height: 64,
                child: StyleMatePhoto(
                  imageUrl: foto,
                  semanticLabel: etiqueta,
                  cacheWidth: 128,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              item.etiquetaRol,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
            if (!disponible)
              const Text(
                'No disponible',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10, color: StyleMateTheme.muted),
              ),
          ],
        ),
      ),
    );
  }
}
