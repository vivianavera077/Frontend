// Las fotos se construyen con el componente core y se reducen antes de cargar.
// El tree shaker de iconos de Web solo registra los IconData de Flutter.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/core/widgets/stylemate_state.dart'
    show StyleMateErrorState, StyleMateLoadingState;
import 'package:stylemate/features/assistant/views/assistant_chat_sheet.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/wardrobe_filter_state.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_product.dart';
import 'package:stylemate/features/wardrobe/makeup/view_models/makeup_inventory_view_model.dart';
import 'package:stylemate/features/wardrobe/views/deactivate_confirmation_dialog.dart';
import 'package:stylemate/features/wardrobe/views/disponibilidad_selector.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/wardrobe/views/wardrobe_collection.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';
import 'package:stylemate/features/wardrobe/widgets/perchero_del_dia.dart';
import 'package:stylemate/features/wardrobe/widgets/wardrobe_category_carousel.dart';
import 'package:stylemate/features/wardrobe/widgets/wardrobe_garment_card.dart';
import 'package:stylemate/features/wardrobe/widgets/wardrobe_header.dart';
import 'package:stylemate/features/wardrobe/widgets/wardrobe_search_bar.dart';

/// P11 / P08 — Armario digital (RF-201).
///
/// Refactorización visual minimalista TASK-105: fondo blanco puro,
/// FloatingActionButton lavanda endFloat, cuadrícula uniforme de 2 columnas
/// y menú modal de opciones. Conserva 100% de la lógica de negocio y persistencia.
class WardrobeScreen extends StatefulWidget {
  const WardrobeScreen({
    super.key,
    required this.viewModel,
    this.makeupViewModel,
    this.onAbrirFormularioMaquillaje,
  });

  final WardrobeViewModel viewModel;

  /// TASK-091: sección «Mi maquillaje».
  final MakeupInventoryViewModel? makeupViewModel;

  /// Abre el formulario de maquillaje en una ruta apilada.
  final Future<bool?> Function(MakeupProduct? producto)?
  onAbrirFormularioMaquillaje;

  @override
  State<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends State<WardrobeScreen> {
  /// Fotos ya subidas al Storage privado pero todavía no registradas como
  /// prendas. Cada selección añade una entrada: ninguna sobrescribe a otra.
  final List<PreparedPhoto> _pending = <PreparedPhoto>[];

  /// RF-213: el texto vive en el controlador; la ViewModel solo expone la
  /// consulta derivada.
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.viewModel.query);
    widget.viewModel.addListener(_onChanged);
    widget.viewModel.load();
    _cargarPendientes();
  }

  /// TASK-141: los borradores de foto subida viven en almacenamiento local,
  /// no solo en memoria, para poder continuarlos o descartarlos al reabrir.
  Future<void> _cargarPendientes() async {
    final fotos = await const PendingPhotoStore().load();
    if (!mounted) {
      return;
    }
    setState(() {
      _pending
        ..clear()
        ..addAll(
          fotos.map(
            (foto) => PreparedPhoto(
              localPath: foto.localPath,
              storagePath: foto.storagePath,
              signedUrl: foto.signedUrl,
            ),
          ),
        );
    });
  }

  void _onChanged() {
    if (!mounted) {
      return;
    }
    final query = widget.viewModel.query;
    if (_searchController.text != query) {
      _searchController.text = query;
    }
    setState(() {});
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearchAndFilters() {
    _searchController.clear();
    widget.viewModel.clearSearchAndFilters();
  }

  /// Quita solo los filtros de categoría activos usando la lógica existente.
  void _quitarFiltrosCategoria() {
    for (final id in widget.viewModel.filters.categorias.toList()) {
      widget.viewModel.toggleFilter(WardrobeFilterState.dimensionCategoria, id);
    }
  }

  /// TASK-176: abre el asistente de estilo que ya existe con el armario de
  /// esta sesión. No crea lógica de recomendación nueva.
  Future<void> _abrirEstilista() {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: StyleMateColors.oldMoneyCream,
      builder: (_) => AssistantChatSheet(wardrobe: widget.viewModel),
    );
  }

  /// TASK-203: «Usar hoy» del perchero abre el asistente existente con la
  /// prenda elegida como ancla para que la IA la conserve en sus propuestas.
  Future<void> _abrirEstilistaCon(Garment prenda) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: StyleMateColors.oldMoneyCream,
      builder: (_) =>
          AssistantChatSheet(wardrobe: widget.viewModel, ancla: prenda),
    );
  }

  Future<void> _openAddGarment() async {
    final registered = await Navigator.of(context)
        .pushNamed<bool>(WardrobeRoutes.register);
    if (registered == true) {
      widget.viewModel.markInvalido();
      await widget.viewModel.load();
    }
  }

  // ---------- Navegación y acciones de prenda ----------

  Future<void> _openEdit(Garment garment) async {
    final changed = await Navigator.of(context)
        .pushNamed<bool>(WardrobeRoutes.edit, arguments: garment);
    if (changed == true && mounted) {
      widget.viewModel.markInvalido();
      await widget.viewModel.load();
    }
  }

  /// TASK-137: abre la foto propia de la prenda en un visor a pantalla
  /// completa. No edita, no borra ni cambia la disponibilidad.
  Future<void> _openFoto(Garment garment) async {
    await Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black87,
        transitionDuration: const Duration(milliseconds: 200),
        reverseTransitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (_, _, _) => _VisorFotoPrenda(
          url: garment.photoUrl,
          etiqueta: garment.nombreEtiqueta ?? garment.categoria,
        ),
        transitionsBuilder: (_, animacion, _, hijo) =>
            FadeTransition(opacity: animacion, child: hijo),
      ),
    );
  }

  Future<void> _openAvailability(Garment garment) async {
    await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cambiar disponibilidad'),
        content: DisponibilidadSelector(
          garmentService: widget.viewModel.garmentService,
          uid: widget.viewModel.uid,
          garment: garment,
          onUpdated: (updated) {
            widget.viewModel.replaceGarment(updated);
            widget.viewModel.markInvalido();
          },
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop<bool>(false),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  Future<void> _openDetail(Garment garment) async {
    final changed = await Navigator.of(context)
        .pushNamed<bool>(WardrobeRoutes.garmentDetail, arguments: garment);
    if (changed == true && mounted) {
      widget.viewModel.markInvalido();
      await widget.viewModel.load();
    }
  }

  Future<void> _confirmDeactivate(Garment garment) async {
    final confirmed = await DeactivateConfirmationDialog.show(
      context,
      garmentService: widget.viewModel.garmentService,
      uid: widget.viewModel.uid,
      garment: garment,
      onMutated: widget.viewModel.markInvalido,
    );
    if (confirmed == true && mounted) {
      widget.viewModel.markInvalido();
      await widget.viewModel.load();
    }
  }

  // ---------- Estados y secciones ----------

  /// TASK-141: tarjeta compacta tipo advertencia, con la minifoto y solo dos
  /// acciones: continuar el registro o descartar el borrador.
  Widget _buildPendingSection() {
    return Semantics(
      container: true,
      label: 'Fotos pendientes de registrar',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final photo in _pending) _buildPendingTile(photo),
        ],
      ),
    );
  }

  Widget _buildPendingTile(PreparedPhoto photo) {
    return Container(
      key: ValueKey<String>('pending-${photo.storagePath}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
      decoration: BoxDecoration(
        // TASK-176: aviso en crema/dorado Old Money; conserva el significado
        // de advertencia con texto e icono propios.
        color: StyleMateColors.oldMoneyGoldSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: StyleMateColors.oldMoneyGold),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 44,
              height: 44,
              child: StyleMatePhoto(
                imageUrl: photo.signedUrl,
                semanticLabel: 'Miniatura de la foto pendiente',
                cacheWidth: 88,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Row(
                  children: <Widget>[
                    Icon(
                      flutter.Icons.warning_amber_rounded,
                      size: 15,
                      color: Color(0xFF8A5A00),
                    ),
                    SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Registro incompleto',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF8A5A00),
                        ),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 4,
                  children: <Widget>[
                    TextButton(
                      key: ValueKey<String>(
                        'pending-continuar-${photo.storagePath}',
                      ),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        foregroundColor: StyleMateColors.oldMoneyText,
                      ),
                      onPressed: () => _openRegister(photo),
                      child: const Text('Continuar registro'),
                    ),
                    TextButton(
                      key: ValueKey<String>(
                        'pending-descartar-${photo.storagePath}',
                      ),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        foregroundColor: Colors.grey[700],
                      ),
                      onPressed: () => _discardPending(photo),
                      child: const Text('Descartar'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// TASK-141: descarte efectivo. Primero se persiste para que no reaparezca
  /// al recargar y después se intenta borrar el objeto real de Storage. Si el
  /// borrado remoto no es posible, se avisa; nunca se finge que se borró.
  Future<void> _discardPending(PreparedPhoto photo) async {
    final persistido = await const PendingPhotoStore().remove(
      photo.storagePath,
    );
    var borrado = true;
    try {
      await widget.viewModel.garmentService.removeStoredPhoto(
        photo.storagePath,
      );
    } catch (_) {
      borrado = false;
    }
    if (!mounted) {
      return;
    }
    setState(() => _pending.remove(photo));
    final mensaje = !persistido
        ? 'No se pudo guardar el descarte; la foto podría reaparecer.'
        : (!borrado
              ? 'La foto se descartó, pero no se pudo borrar del almacenamiento.'
              : null);
    if (mensaje != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(mensaje)));
    }
  }

  Future<void> _openRegister(PreparedPhoto photo) async {
    final registered = await Navigator.of(context)
        .pushNamed<bool>(WardrobeRoutes.register, arguments: photo);
    if (!mounted) {
      return;
    }
    if (registered != true) {
      return;
    }
    await const PendingPhotoStore().remove(photo.storagePath);
    if (!mounted) {
      return;
    }
    setState(() {
      _pending.removeWhere((item) => item.storagePath == photo.storagePath);
    });
    widget.viewModel.markInvalido();
    await widget.viewModel.load();
  }

  Widget _buildError() {
    return StyleMateErrorState(
      message: widget.viewModel.errorMessage ?? WardrobeMessages.loadError,
      onRetry: widget.viewModel.load,
    );
  }

  Widget _buildEmpty() {
    return StyleMateCard(
      padding: const EdgeInsets.all(24),
      color: StyleMateColors.oldMoneyCream,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Icon(
            flutter.Icons.checkroom,
            size: 44,
            color: StyleMateColors.oldMoneyGold,
          ),
          const SizedBox(height: 12),
          const Text(
            'Tu armario está vacío',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: StyleMateColors.oldMoneyText,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Añade una foto desde la cámara o la galería con el botón (+) '
            'abajo a la derecha. Solo tú puedes ver tus prendas y sus fotos.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: StyleMateColors.oldMoneyMuted,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResults() {
    return Semantics(
      label: 'Sin resultados',
      child: StyleMateCard(
        padding: const EdgeInsets.all(24),
        color: StyleMateColors.oldMoneyCream,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Icon(
              flutter.Icons.search_off,
              size: 40,
              color: StyleMateColors.oldMoneyGold,
            ),
            const SizedBox(height: 12),
            const Text(
              'No encontramos prendas',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: StyleMateColors.oldMoneyText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Prueba con otro nombre o quita algún filtro. Solo buscamos '
              'entre tus prendas; no mostramos las de otras cuentas.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: StyleMateColors.oldMoneyMuted,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            StyleMateButton(
              key: const ValueKey<String>('wardrobe-clear-search-filters'),
              label: 'Limpiar búsqueda y filtros',
              onPressed: _clearSearchAndFilters,
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Build ----------

  @override
  Widget build(BuildContext context) {
    final visible = widget.viewModel.visibleGarments;
    // Contador del encabezado sobre el inventario propio activo, no sobre la
    // vista filtrada: aplicar filtros no debe cambiar el total.
    final activas = widget.viewModel.garments
        .where((g) => g.activa)
        .toList(growable: false);
    final total = activas.length;
    final disponiblesList = activas
        .where((g) => g.estaDisponible)
        .toList(growable: false);
    final disponibles = disponiblesList.length;
    return StyleMateScreen(
      maxWidth: 412,
      backgroundColor: StyleMateColors.oldMoneyBackground,
      // TASK-149: el armario crece desde arriba; no se centra en la pantalla
      // cuando hay pocas prendas.
      scrollable: false,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: FloatingActionButton(
        key: const ValueKey<String>('wardrobe-add-fab'),
        tooltip: 'Añadir prenda',
        // TASK-176: dorado Old Money con icono oscuro (contraste accesible).
        backgroundColor: StyleMateColors.oldMoneyGold,
        foregroundColor: StyleMateColors.oldMoneyText,
        elevation: 3,
        onPressed: _openAddGarment,
        child: const Icon(flutter.Icons.add, size: 28),
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              WardrobeHeader(
                total: total,
                disponibles: disponibles,
                onAbrirEstilista: _abrirEstilista,
              ),
              if (_pending.isNotEmpty) ...<Widget>[
                _buildPendingSection(),
                const SizedBox(height: 16),
              ],
              WardrobeSearchBar(
                controller: _searchController,
                onChanged: widget.viewModel.setQuery,
              ),
              const SizedBox(height: 14),
              PercheroDelDia(
                garments: disponiblesList,
                onUsarHoy: _abrirEstilistaCon,
              ),
              const SizedBox(height: 14),
              WardrobeCategoryCarousel(
                filters: widget.viewModel.filters,
                onCategoryTap: (id) => widget.viewModel.toggleFilter(
                  WardrobeFilterState.dimensionCategoria,
                  id,
                ),
                onTodo: _quitarFiltrosCategoria,
                onFavoritas: () => widget.viewModel.toggleFilter(
                  WardrobeFilterState.dimensionFavoritas,
                  'true',
                ),
              ),
              const SizedBox(height: 6),
              switch (widget.viewModel.status) {
                WardrobeStatus.loading => const StyleMateLoadingState(
                  message: 'Cargando tus prendas…',
                ),
                WardrobeStatus.error => _buildError(),
                WardrobeStatus.empty => _buildEmpty(),
                WardrobeStatus.ready =>
                  widget.viewModel.hasNoResults
                      ? _buildNoResults()
                      : WardrobeCollection(
                          children: <Widget>[
                            for (final garment in visible)
                              WardrobeGarmentCard(
                                key: ValueKey<String>(
                                  'garment-card-${garment.id}',
                                ),
                                garment: garment,
                                garmentService: widget.viewModel.garmentService,
                                uid: widget.viewModel.uid,
                                isFeatured: false,
                                onVerDetalle: _openDetail,
                                onVerFoto: _openFoto,
                                onEditar: _openEdit,
                                onCambiarDisponibilidad: _openAvailability,
                                onDarDeBaja: _confirmDeactivate,
                              ),
                          ],
                        ),
              },
            ],
          ),
        ),
      ),
    );
  }
}

/// Visor a pantalla completa de la foto propia de una prenda (TASK-137).
///
/// Reutiliza [StyleMatePhoto] y, por tanto, la caché de imágenes ya cargada
/// por la tarjeta. Permite zoom con gestos y se cierra con la X, el gesto
/// atrás o un deslizamiento hacia abajo mientras la imagen no esté ampliada.
/// No edita, no borra y no cambia la disponibilidad.
class _VisorFotoPrenda extends StatefulWidget {
  const _VisorFotoPrenda({required this.url, required this.etiqueta});

  final String? url;
  final String etiqueta;

  @override
  State<_VisorFotoPrenda> createState() => _VisorFotoPrendaState();
}

class _VisorFotoPrendaState extends State<_VisorFotoPrenda> {
  final TransformationController _transformacion = TransformationController();
  double _arrastre = 0;
  bool _ampliada = false;

  @override
  void initState() {
    super.initState();
    _transformacion.addListener(_onTransformacion);
  }

  @override
  void dispose() {
    _transformacion.removeListener(_onTransformacion);
    _transformacion.dispose();
    super.dispose();
  }

  void _onTransformacion() {
    final ampliada = _transformacion.value.getMaxScaleOnAxis() > 1.01;
    if (ampliada != _ampliada) {
      setState(() => _ampliada = ampliada);
    }
  }

  void _cerrar() => Navigator.of(context).maybePop();

  void _alSoltar(DragEndDetails detalles) {
    if (_arrastre > 90) {
      _cerrar();
      return;
    }
    setState(() => _arrastre = 0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: GestureDetector(
                // Con la imagen ampliada el gesto pertenece al pan del zoom.
                onVerticalDragUpdate: _ampliada
                    ? null
                    : (detalles) =>
                          setState(() => _arrastre += detalles.delta.dy),
                onVerticalDragEnd: _ampliada ? null : _alSoltar,
                child: Transform.translate(
                  offset: Offset(0, _arrastre.clamp(0.0, 240.0)),
                  child: InteractiveViewer(
                    key: const ValueKey<String>('visor-foto-prenda'),
                    transformationController: _transformacion,
                    minScale: 1,
                    maxScale: 4,
                    panEnabled: _ampliada,
                    child: Center(
                      child: Semantics(
                        image: true,
                        label: 'Foto de ${widget.etiqueta} en grande',
                        child: StyleMatePhoto(
                          imageUrl: widget.url,
                          semanticLabel: 'Foto de ${widget.etiqueta}',
                          fit: BoxFit.contain,
                          backgroundColor: Colors.black,
                          cacheWidth: 1024,
                          emptyLabel: 'Sin foto',
                          errorLabel: 'No se pudo cargar la foto',
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: Semantics(
                button: true,
                label: 'Cerrar visor de foto',
                child: IconButton(
                  key: const ValueKey<String>('visor-foto-cerrar'),
                  autofocus: true,
                  tooltip: 'Cerrar',
                  onPressed: _cerrar,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black45,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.close, size: 28),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
