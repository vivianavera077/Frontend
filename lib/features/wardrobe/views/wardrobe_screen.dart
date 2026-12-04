// Las fotos se construyen con el componente core y se reducen antes de cargar.
// El tree shaker de iconos de Web solo registra los IconData de Flutter.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
// Ancho máximo lo proporciona StyleMateScreen.
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/core/widgets/stylemate_state.dart'
    show StyleMateErrorState, StyleMateLoadingState;
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/features/wardrobe/views/wardrobe_collection.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_card.dart';
import 'package:stylemate/features/auth/widgets/auth_header.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/wardrobe/models/disponibilidad.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/models/subcategoria_catalog.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_product.dart';
import 'package:stylemate/features/wardrobe/makeup/view_models/makeup_inventory_view_model.dart';
// M5 vive una sola vez en la pestaña independiente del shell.
import 'package:stylemate/features/wardrobe/models/wardrobe_filter_state.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';
import 'package:stylemate/features/wardrobe/views/deactivate_confirmation_dialog.dart';
import 'package:stylemate/features/wardrobe/views/disponibilidad_selector.dart';
import 'package:stylemate/features/wardrobe/views/favorite_button.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

/// P11 — Armario digital (RF-201).
///
/// Lista únicamente las prendas de la sesión y muestra por separado las fotos
/// pendientes de registrar (RF-202/203). Muestra estados de carga, vacío, error
/// con reintento y éxito; nunca inventa fotos, prendas ni categorías.
class WardrobeScreen extends StatefulWidget {
  const WardrobeScreen({
    super.key,
    required this.viewModel,
    this.makeupViewModel,
    this.onAbrirFormularioMaquillaje,
  });

  final WardrobeViewModel viewModel;

  /// TASK-091: sección «Mi maquillaje». Opcional para conservar las pantallas
  /// aprobadas de M1–M7 que construyen esta vista con dobles de prueba.
  final MakeupInventoryViewModel? makeupViewModel;

  /// Abre el formulario de maquillaje en una ruta apilada; devuelve `true`
  /// cuando se guardó un producto.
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
  /// consulta derivada. Se sincroniza cuando la limpieza global la pone a cero.
  late final TextEditingController _searchController;
  final TextEditingController _customColorController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.viewModel.query);
    widget.viewModel.addListener(_onChanged);
    widget.viewModel.load();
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
    _customColorController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    widget.viewModel.setQuery('');
  }

  void _clearSearchAndFilters() {
    _searchController.clear();
    widget.viewModel.clearSearchAndFilters();
  }

  Future<void> _openSource() async {
    final source = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                flutter.Icons.photo_camera,
                color: StyleMateTheme.primary,
              ),
              title: const Text('Tomar una foto'),
              onTap: () =>
                  Navigator.of(sheetContext).pop(WardrobeRoutes.camera),
            ),
            ListTile(
              leading: const Icon(
                flutter.Icons.photo_library,
                color: StyleMateTheme.primary,
              ),
              title: const Text('Elegir de la galería'),
              onTap: () =>
                  Navigator.of(sheetContext).pop(WardrobeRoutes.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) {
      return;
    }
    final result = await Navigator.of(context).pushNamed<PreparedPhoto>(source);
    if (result == null || !mounted) {
      return;
    }
    // Flujo unificado: la foto confirmada abre P14 de inmediato, sin dejarla
    // detenida en «pendientes». Solo se conserva si la usuaria cancela P14.
    final registered = await Navigator.of(context)
        .pushNamed<bool>(WardrobeRoutes.register, arguments: result);
    if (!mounted) {
      return;
    }
    if (registered == true) {
      // La prenda ya quedó vinculada: recargar para que aparezca en el
      // armario y dejar el inventario limpio para P18/P19 (TASK-016).
      widget.viewModel.markInvalido();
      await widget.viewModel.load();
    } else {
      _addPending(result);
    }
  }

  /// Añade una foto a pendientes solo si su `storagePath` aún no está, para
  /// retomarla después sin duplicados.
  void _addPending(PreparedPhoto photo) {
    if (_pending.any((item) => item.storagePath == photo.storagePath)) {
      return;
    }
    setState(() {
      _pending.add(photo);
    });
  }

  @override
  Widget build(BuildContext context) {
    return StyleMateScreen(
      maxWidth: 412,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const StyleMateHeader(
            kicker: 'Mesa de estilo viva',
            title: 'Mi armario',
            subtitle: 'Fotos reales, piezas propias y siempre solo tuyas.',
            centerTitle: false,
          ),
          if (_pending.isNotEmpty) ...<Widget>[
            _buildPendingSection(),
            const SizedBox(height: 16),
          ],
          _buildContent(),
        ],
      ),
    );
  }

  /// Sección diferenciada de las prendas registradas: fondo lavanda con borde
  /// morado, una etiqueta «Pendiente» por foto y aviso de que el objeto de
  /// Storage permanece. Nunca afirma que exista una prenda guardada.
  Widget _buildPendingSection() {
    return Semantics(
      container: true,
      label: 'Fotos pendientes de registrar',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: StyleMateTheme.primary, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(
                  flutter.Icons.pending_actions,
                  color: StyleMateTheme.primary,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Fotos pendientes de registrar',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Estas fotos aún no son prendas registradas. Registrar cada '
              'prenda es un paso aparte. Al descartar una foto, el objeto '
              'permanece en tu almacenamiento privado; su limpieza se hará '
              'en un paso posterior.',
              style: TextStyle(
                fontSize: 13,
                color: StyleMateTheme.muted,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 12),
            for (final photo in _pending) _buildPendingTile(photo),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingTile(PreparedPhoto photo) {
    return Semantics(
      container: true,
      label: 'Foto pendiente de registrar',
      child: Padding(
        key: ValueKey<String>('pending-${photo.storagePath}'),
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            SizedBox(
              width: 56,
              height: 56,
              child: StyleMatePhoto(
                imageUrl: photo.signedUrl,
                semanticLabel: 'Foto pendiente de registrar',
                cacheWidth: 112,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: StyleMateTheme.disabledBackground,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Pendiente',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: StyleMateTheme.primaryDark,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Aún sin prenda registrada',
                    style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
                  ),
                  const SizedBox(height: 2),
                  TextButton.icon(
                    key: ValueKey<String>('register-${photo.storagePath}'),
                    icon: const Icon(flutter.Icons.add, size: 16),
                    label: const Text('Registrar prenda'),
                    onPressed: () => _openRegister(photo),
                  ),
                ],
              ),
            ),
            IconButton(
              key: ValueKey<String>('discard-${photo.storagePath}'),
              tooltip: 'Descartar foto pendiente',
              icon: const Icon(
                flutter.Icons.close,
                color: StyleMateTheme.primary,
              ),
              onPressed: () => _discardPending(photo),
            ),
          ],
        ),
      ),
    );
  }

  /// Descarta la foto solo de la lista en memoria: el objeto de Storage no se
  /// borra (limpieza pendiente de otro lote).
  void _discardPending(PreparedPhoto photo) {
    setState(() {
      _pending.remove(photo);
    });
  }

  /// Abre P14 con la foto elegida. Tras registrar, quita esa foto de
  /// pendientes y recarga `listMine` para que aparezca en el armario. Varias
  /// fotos pueden registrarse sin sobrescribirse.
  Future<void> _openRegister(PreparedPhoto photo) async {
    final registered = await Navigator.of(context)
        .pushNamed<bool>(WardrobeRoutes.register, arguments: photo);
    if (registered != true || !mounted) {
      return;
    }
    setState(() {
      _pending.removeWhere((item) => item.storagePath == photo.storagePath);
    });
    widget.viewModel.markInvalido();
    await widget.viewModel.load();
  }

  Widget _buildContent() {
    switch (widget.viewModel.status) {
      case WardrobeStatus.loading:
        return const StyleMateLoadingState(message: 'Cargando tus prendas…');
      case WardrobeStatus.error:
        return _buildError();
      case WardrobeStatus.empty:
        return _buildEmpty();
      case WardrobeStatus.ready:
        return _buildReady();
    }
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            flutter.Icons.checkroom,
            size: 44,
            color: StyleMateTheme.primary,
          ),
          const SizedBox(height: 12),
          const Text(
            'Tu armario está vacío',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: StyleMateTheme.contrast,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Añade una foto desde la cámara o la galería y regístrala en un '
            'solo paso. Solo tú puedes ver tus prendas y sus fotos.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.5),
          ),
          const SizedBox(height: 20),
          StyleMateButton(label: '+ Añadir prenda', onPressed: _openSource),
        ],
      ),
    );
  }

  Widget _buildReady() {
    final visible = widget.viewModel.visibleGarments;
    final chips = widget.viewModel.filters.activeChips();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StyleMateButton(label: '+ Añadir prenda', onPressed: _openSource),
        const SizedBox(height: 12),
        _buildEssentialsBanner(),
        const SizedBox(height: 16),
        _buildSearchField(),
        const SizedBox(height: 12),
        if (chips.isNotEmpty) ...[
          _buildActiveFilters(chips),
          const SizedBox(height: 12),
        ],
        _buildFilterPanel(),
        const SizedBox(height: 16),
        if (widget.viewModel.hasNoResults)
          _buildNoResults()
        else
          WardrobeCollection(
            title: 'Tu mesa de estilo',
            subtitle: 'Fotos reales, piezas propias y disponibilidad visible.',
            children: <Widget>[
              for (final garment in visible) _buildCard(garment),
            ],
          ),
      ],
    );
  }

  /// RF-216: aviso compacto sobre tipos esenciales que faltan. Es un dato del
  /// inventario propio, no un generador de outfits ni un mensaje de error.
  Widget _buildEssentialsBanner() {
    final faltan = widget.viewModel.missingEssentials;
    return Semantics(
      container: true,
      label: widget.viewModel.essentialsMessage,
      child: Container(
        key: const ValueKey<String>('wardrobe-essentials-banner'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: StyleMateTheme.line),
        ),
        child: Row(
          children: [
            Icon(
              faltan.isEmpty
                  ? flutter.Icons.check_circle_outline
                  : flutter.Icons.info_outline,
              size: 18,
              color: StyleMateTheme.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.viewModel.essentialsMessage,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: StyleMateTheme.contrast,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// RF-213: campo con lupa y botón X. Solo notifica a la ViewModel; no
  /// dispara `load()` ni regenera URLs firmadas.
  Widget _buildSearchField() {
    return Semantics(
      label: 'Buscar por nombre o categoría',
      child: TextField(
        key: const ValueKey<String>('wardrobe-search-field'),
        controller: _searchController,
        onChanged: widget.viewModel.setQuery,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Buscar por nombre o categoría',
          prefixIcon: const Icon(
            flutter.Icons.search,
            color: StyleMateTheme.primary,
          ),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  key: const ValueKey<String>('wardrobe-search-clear'),
                  tooltip: 'Limpiar búsqueda',
                  icon: const Icon(
                    flutter.Icons.close,
                    color: StyleMateTheme.muted,
                  ),
                  onPressed: _clearSearch,
                ),
        ),
      ),
    );
  }

  /// RF-214: panel nativo plegable con las seis dimensiones. Los chips son
  /// multi-selección; el contenido solo se construye al desplegar.
  Widget _buildFilterPanel() {
    // Divisor sutil y único entre secciones: da ritmo sin repetir textos.
    const sectionDivider = Padding(
      padding: EdgeInsets.symmetric(vertical: 4),
      child: Divider(height: 1, color: StyleMateTheme.line),
    );
    return Padding(
      // Margen externo moderado; la tarjeta ya lleva padding propio.
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: AuthCard(
        // ExpansionTile usa un ListTile: necesita su propio Material porque
        // AuthCard pinta un DecoratedBox con fondo.
        child: Material(
          color: Colors.transparent,
          child: ExpansionTile(
            key: const ValueKey<String>('wardrobe-filters-tile'),
            tilePadding: const EdgeInsets.symmetric(horizontal: 8),
            childrenPadding: const EdgeInsets.symmetric(horizontal: 8),
            title: const Text(
              'Filtros',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
            children: [
              _buildDimension('Categoría', flutter.Icons.category_outlined, [
                for (final id in GarmentFormState.categorias)
                  _filterChip(
                    dimension: WardrobeFilterState.dimensionCategoria,
                    value: id,
                    label: GarmentFormState.etiqueta(id),
                  ),
              ], trailing: _buildLowerBodyCounts()),
              sectionDivider,
              // RF-221: subcategorías cerradas de calzado; comparación exacta.
              _buildDimension(
                'Subcategoría de calzado',
                flutter.Icons.directions_walk_outlined,
                [
                  for (final id in GarmentFormState.subcategoriasCalzado)
                    _filterChip(
                      dimension:
                          WardrobeFilterState.dimensionSubcategoriaCalzado,
                      value: id,
                      label: GarmentFormState.subcategoriaEtiquetas[id] ?? id,
                    ),
                ],
              ),
              sectionDivider,
              // TASK-044: estampados y subtipos de accesorio/cabello comparten
              // el catálogo único de `garments.subcategoria`.
              _buildDimension(
                'Estampado o subtipo',
                flutter.Icons.style_outlined,
                [
                  for (final id in SubcategoriaCatalog.patrones)
                    _filterChip(
                      dimension: WardrobeFilterState.dimensionSubcategoria,
                      value: id,
                      label: SubcategoriaCatalog.etiqueta(id),
                    ),
                  for (final id in SubcategoriaCatalog.accesorios)
                    _filterChip(
                      dimension: WardrobeFilterState.dimensionSubcategoria,
                      value: id,
                      label: SubcategoriaCatalog.etiqueta(id),
                    ),
                  for (final id in SubcategoriaCatalog.carteras)
                    _filterChip(
                      dimension: WardrobeFilterState.dimensionSubcategoria,
                      value: id,
                      label: SubcategoriaCatalog.etiqueta(id),
                    ),
                ],
              ),
              sectionDivider,
              _buildDimension('Color', flutter.Icons.palette_outlined, [
                for (final id in ProfilePreferenceCatalog.colorIds)
                  _filterChip(
                    dimension: WardrobeFilterState.dimensionColor,
                    value: id,
                    label: ProfilePreferenceCatalog.label(
                      id,
                      ProfilePreferenceCatalog.colorLabels,
                    ),
                  ),
              ], trailing: _buildCustomColorField()),
              sectionDivider,
              _buildDimension('Estilo', flutter.Icons.style_outlined, [
                for (final id in ProfilePreferenceCatalog.estiloIds)
                  _filterChip(
                    dimension: WardrobeFilterState.dimensionEstilo,
                    value: id,
                    label: ProfilePreferenceCatalog.label(
                      id,
                      ProfilePreferenceCatalog.estiloLabels,
                    ),
                  ),
              ]),
              sectionDivider,
              _buildDimension('Clima', flutter.Icons.cloud_outlined, [
                for (final value in _sortedSuggestions(
                  GarmentFormState.climaSugerencias,
                ))
                  _filterChip(
                    dimension: WardrobeFilterState.dimensionClima,
                    value: value,
                    label: value,
                  ),
              ]),
              sectionDivider,
              _buildDimension('Ocasión', flutter.Icons.event_outlined, [
                for (final opcion in GenerationOptions.ocasiones)
                  _filterChip(
                    dimension: WardrobeFilterState.dimensionOcasion,
                    value: opcion.id,
                    label: opcion.etiqueta,
                    selectedOverride: widget.viewModel.filters.ocasiones.any(
                      GarmentFormState.grupoOcasion(opcion.id).contains,
                    ),
                    onSelectedOverride: (_) => _toggleOcasionFilter(opcion.id),
                  ),
              ]),
              sectionDivider,
              _buildDimension('Favoritas', flutter.Icons.favorite_border, [
                _filterChip(
                  dimension: WardrobeFilterState.dimensionFavoritas,
                  value: 'true',
                  label: 'Favoritas',
                ),
                _filterChip(
                  dimension: WardrobeFilterState.dimensionFavoritas,
                  value: 'false',
                  label: 'No favoritas',
                ),
              ]),
              sectionDivider,
              // RF-219: 7.ª dimensión; los estados no se confunden con «baja».
              _buildDimension(
                'Disponibilidad',
                flutter.Icons.check_circle_outline,
                [
                  for (final id in Disponibilidad.valores)
                    _filterChip(
                      dimension: WardrobeFilterState.dimensionDisponibilidad,
                      value: id,
                      label: Disponibilidad.etiqueta(id),
                    ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.only(top: 4, bottom: 2),
                child: Text(
                  'Los campos vacíos no excluyen prendas; filtrar no cambia '
                  'su disponibilidad.',
                  style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// RF-220: resumen independiente de faldas y shorts calculado sobre
  /// `visibleGarments`. No cambia el cálculo de esenciales (ya las acepta) ni
  /// genera outfits: es solo un dato del inventario filtrado.
  Widget _buildLowerBodyCounts() {
    final faldas = widget.viewModel.conteoFaldas;
    final shorts = widget.viewModel.conteoShorts;
    return Semantics(
      container: true,
      label: 'Faldas: $faldas. Shorts: $shorts.',
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          'Faldas: $faldas · Shorts: $shorts',
          key: const ValueKey<String>('wardrobe-count-faldas-shorts'),
          style: const TextStyle(fontSize: 12, color: StyleMateTheme.muted),
        ),
      ),
    );
  }

  /// Nombre exacto de un color personalizado: se compara con `color`, no con
  /// el slug de la paleta, y por eso cubre colores escritos por la usuaria.
  /// Se muestra como sub-bloque dentro de la sección Color.
  Widget _buildCustomColorField() {
    final controller = _customColorController;
    return Padding(
      padding: const EdgeInsets.only(left: 4, top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                flutter.Icons.colorize,
                size: 16,
                color: StyleMateTheme.primary,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Otro color (personalizado)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: StyleMateTheme.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey<String>('wardrobe-custom-color-field'),
                  controller: controller,
                  decoration: const InputDecoration(
                    hintText: 'Nombre exacto del color',
                  ),
                  onSubmitted: (value) => _addCustomColor(controller, value),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                key: const ValueKey<String>('wardrobe-custom-color-add'),
                tooltip: 'Añadir color personalizado',
                icon: const Icon(
                  flutter.Icons.add,
                  color: StyleMateTheme.primary,
                ),
                onPressed: () => _addCustomColor(controller, controller.text),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _addCustomColor(TextEditingController controller, String raw) {
    final value = raw.trim();
    if (value.isEmpty) {
      return;
    }
    widget.viewModel.toggleFilter(WardrobeFilterState.dimensionColor, value);
    controller.clear();
  }

  List<String> _sortedSuggestions(Set<String> values) =>
      values.toList()..sort();

  /// TASK-040: «Salida casual» también alcanza las prendas que conservan los
  /// alias históricos `diario`/`deporte`. Se agrupan dentro de la dimensión
  /// (OR interno) sin reescribir los metadatos guardados.
  void _toggleOcasionFilter(String id) {
    final grupo = GarmentFormState.grupoOcasion(id);
    final actuales = widget.viewModel.filters.ocasiones;
    final activo = actuales.any(grupo.contains);
    final siguiente = Set<String>.from(actuales)..removeWhere(grupo.contains);
    if (!activo) {
      siguiente.addAll(grupo);
    }
    widget.viewModel.setFilters(
      widget.viewModel.filters.copyWith(ocasiones: siguiente),
    );
  }

  Widget _buildDimension(
    String title,
    IconData icon,
    List<Widget> chips, {
    Widget? trailing,
  }) {
    return Semantics(
      label: title,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: StyleMateTheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: chips),
            ?trailing,
          ],
        ),
      ),
    );
  }

  bool _isSelected(String dimension, String value) {
    final filters = widget.viewModel.filters;
    switch (dimension) {
      case WardrobeFilterState.dimensionCategoria:
        return filters.categorias.contains(value);
      case WardrobeFilterState.dimensionColor:
        return filters.colores.contains(value);
      case WardrobeFilterState.dimensionEstilo:
        return filters.estilos.contains(value);
      case WardrobeFilterState.dimensionClima:
        return filters.climas.contains(value);
      case WardrobeFilterState.dimensionOcasion:
        return filters.ocasiones.contains(value);
      case WardrobeFilterState.dimensionFavoritas:
        return filters.favoritas == (value == 'true');
      case WardrobeFilterState.dimensionDisponibilidad:
        return filters.disponibilidad.contains(value);
      case WardrobeFilterState.dimensionSubcategoriaCalzado:
        return filters.subcategoriaCalzado.contains(value);
      case WardrobeFilterState.dimensionSubcategoria:
        return filters.subcategorias.contains(value);
      default:
        return false;
    }
  }

  Widget _filterChip({
    required String dimension,
    required String value,
    required String label,
    bool? selectedOverride,
    ValueChanged<bool>? onSelectedOverride,
  }) {
    final selected = selectedOverride ?? _isSelected(dimension, value);
    // TASK-046: un solo chip para todos los catálogos; check violeta y
    // Semantics(selected) los aporta StyleMateCatalogChip.
    return StyleMateCatalogChip(
      value: 'filter-$dimension-$value',
      label: label,
      selected: selected,
      onSelected:
          onSelectedOverride ??
          (_) => widget.viewModel.toggleFilter(dimension, value),
    );
  }

  String _chipLabel(WardrobeFilterChip chip) {
    switch (chip.dimension) {
      case WardrobeFilterState.dimensionCategoria:
        return GarmentFormState.etiqueta(chip.value);
      case WardrobeFilterState.dimensionColor:
        return ProfilePreferenceCatalog.label(
          chip.value,
          ProfilePreferenceCatalog.colorLabels,
        );
      case WardrobeFilterState.dimensionEstilo:
        return ProfilePreferenceCatalog.label(
          chip.value,
          ProfilePreferenceCatalog.estiloLabels,
        );
      case WardrobeFilterState.dimensionOcasion:
        final etiqueta = GenerationOptions.etiquetaOcasion(chip.value);
        return etiqueta.isEmpty ? chip.value : etiqueta;
      case WardrobeFilterState.dimensionFavoritas:
        return chip.value == 'true' ? 'Favoritas' : 'No favoritas';
      case WardrobeFilterState.dimensionDisponibilidad:
        return Disponibilidad.etiqueta(chip.value);
      case WardrobeFilterState.dimensionSubcategoriaCalzado:
      case WardrobeFilterState.dimensionSubcategoria:
        return GarmentFormState.subcategoriaEtiquetas[chip.value] ?? chip.value;
      default:
        return chip.value;
    }
  }

  /// Un solo chip activo por ocasión canónica: los alias del grupo no se
  /// muestran por separado aunque estén en el estado del filtro.
  List<WardrobeFilterChip> _collapseOcasiones(List<WardrobeFilterChip> chips) {
    final visibles = <WardrobeFilterChip>[];
    final ocasionesYaVistas = <String>{};
    for (final chip in chips) {
      if (chip.dimension != WardrobeFilterState.dimensionOcasion) {
        visibles.add(chip);
        continue;
      }
      final canonica = GarmentFormState.ocasionCanonica(chip.value);
      if (ocasionesYaVistas.add(canonica)) {
        visibles.add(
          WardrobeFilterChip(dimension: chip.dimension, value: canonica),
        );
      }
    }
    return visibles;
  }

  void _quitarChipActivo(WardrobeFilterChip chip) {
    if (chip.dimension == WardrobeFilterState.dimensionOcasion) {
      _toggleOcasionFilter(chip.value);
      return;
    }
    widget.viewModel.toggleFilter(chip.dimension, chip.value);
  }

  Widget _buildActiveFilters(List<WardrobeFilterChip> chips) {
    final visibles = _collapseOcasiones(chips);
    return AuthCard(
      child: Semantics(
        label: 'Filtros activos',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Filtros activos',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: StyleMateTheme.contrast,
                  ),
                ),
                TextButton(
                  key: const ValueKey<String>('wardrobe-clear-filters'),
                  onPressed: widget.viewModel.clearFilters,
                  child: const Text(
                    'Limpiar filtros',
                    style: TextStyle(color: StyleMateTheme.primaryDark),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final chip in visibles)
                  Chip(
                    key: ValueKey<String>(
                      'active-chip-${chip.dimension}-${chip.value}',
                    ),
                    label: Text(_chipLabel(chip)),
                    onDeleted: () => _quitarChipActivo(chip),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Estado derivado: no altera loading/empty/error ni la tarjeta P15.
  Widget _buildNoResults() {
    return Semantics(
      label: 'Sin resultados',
      child: StyleMateCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              flutter.Icons.search_off,
              size: 40,
              color: StyleMateTheme.primary,
            ),
            const SizedBox(height: 12),
            const Text(
              'No encontramos prendas',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Prueba con otro nombre o quita algún filtro. Solo buscamos '
              'entre tus prendas; no mostramos las de otras cuentas.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, height: 1.5),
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

  /// La ficha devuelve `true` cuando editó, cambió favorita o dio de baja:
  /// recargamos `listMine` (que filtra `activa=true`) con datos reales.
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

  Widget _buildCard(Garment garment) {
    return StyleMateCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 260,
            child: StyleMatePhoto(
              imageUrl: garment.photoUrl,
              semanticLabel: 'Foto propia de ${garment.nombreEtiqueta}',
              cacheWidth: 640,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      garment.nombreEtiqueta ?? garment.categoria,
                      style: Theme.of(context).textTheme.titleMedium,
                      softWrap: true,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${garment.categoria} · ${garment.color ?? 'Color no indicado'}',
                      style: Theme.of(context).textTheme.bodyMedium,
                      softWrap: true,
                    ),
                    const SizedBox(height: 6),
                    DisponibilidadSelector(
                      key: ValueKey<String>('disponibilidad-${garment.id}'),
                      garmentService: widget.viewModel.garmentService,
                      uid: widget.viewModel.uid,
                      garment: garment,
                      onUpdated: (updated) {
                        widget.viewModel.replaceGarment(updated);
                        // TASK-016: la mutación fue real; al volver a Outfits se
                        // recarga una sola vez para confirmar el dato del servidor.
                        widget.viewModel.markInvalido();
                      },
                    ),
                  ],
                ),
              ),
              FavoriteButton(
                garmentService: widget.viewModel.garmentService,
                uid: widget.viewModel.uid,
                garment: garment,
                onUpdated: (updated) {
                  widget.viewModel.replaceGarment(updated);
                  widget.viewModel.markInvalido();
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              TextButton.icon(
                key: ValueKey<String>('garment-detail-${garment.id}'),
                icon: const Icon(flutter.Icons.visibility_outlined, size: 16),
                label: const Text('Ver detalles'),
                onPressed: () => _openDetail(garment),
              ),
              TextButton.icon(
                key: ValueKey<String>('garment-deactivate-${garment.id}'),
                icon: const Icon(flutter.Icons.archive_outlined, size: 16),
                label: const Text('Dar de baja'),
                onPressed: () => _confirmDeactivate(garment),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
