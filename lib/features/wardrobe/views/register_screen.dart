// Fotos reales mediante StyleMatePhoto con URLs firmadas.
// El tree shaker de iconos de Web solo registra los IconData de Flutter.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
// Ancho máximo lo proporciona StyleMateScreen.
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/core/widgets/stylemate_change_button.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/core/widgets/stylemate_app_bar.dart';
// Campos accesibles mediante StyleMateTextField.
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/core/widgets/stylemate_loading.dart';
import 'package:stylemate/core/widgets/stylemate_error_state.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_card.dart';
import 'package:stylemate/features/auth/widgets/auth_header.dart';
import 'package:stylemate/features/auth/widgets/auth_text_field.dart';
import 'package:stylemate/features/outfit/models/generation_options.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/models/subcategoria_catalog.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

/// P14B — Registrar prenda con metadatos y color dominante
/// (RF-204/205/206/207/208/209) y P16 — Editar prenda existente (RF-210).
///
/// La misma pantalla se reutiliza en modo edición cuando el ViewModel recibe
/// un `Garment`: precarga todos los metadatos, muestra el ID de solo lectura,
/// permite «Cambiar foto» y guarda con UPDATE (sin INSERT ni duplicados).
/// Sin reconocimiento automático de categoría.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.viewModel,
    this.onRegistrarOtra,
  });

  final RegisterViewModel viewModel;

  /// TASK-040: inyectable en pruebas de navegación. Por defecto la pantalla
  /// abre cámara/galería y sustituye esta ruta por un formulario nuevo.
  final VoidCallback? onRegistrarOtra;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _nombre = TextEditingController();
  final TextEditingController _marca = TextEditingController();
  final TextEditingController _customColor = TextEditingController();
  bool _editandoColor = false;

  @override
  void initState() {
    super.initState();
    final form = widget.viewModel.form;
    // P16: los controles de texto muestran los valores ya guardados.
    _nombre.text = form.nombreEtiqueta;
    _marca.text = form.marca;
    if (widget.viewModel.isEditing && form.colorId == null) {
      _customColor.text = form.color;
    }
    // TASK-044: el color es 100 % manual. No se invoca la detección automática
    // ni se envía la foto a ningún servicio de análisis de color.
  }

  @override
  void dispose() {
    _nombre.dispose();
    _marca.dispose();
    _customColor.dispose();
    super.dispose();
  }

  /// Elegir un chip de la paleta descarta el texto personalizado pendiente.
  void _selectPaletteColor(String? id) {
    _customColor.clear();
    widget.viewModel.setColorId(id);
    setState(() => _editandoColor = false);
  }

  void _applyCustomColor() {
    widget.viewModel.setCustomColor(_customColor.text);
    if (widget.viewModel.customColorError == null) {
      setState(() => _editandoColor = false);
    }
  }

  Future<void> _save() async {
    // El ViewModel publica `exito`; la pantalla permanece hasta que la usuaria
    // elige «Ver en el armario» o «Registrar otra prenda» (_finish).
    await widget.viewModel.save();
  }

  /// Sale con `true`: el armario recarga `listMine` y retira la foto vinculada
  /// de pendientes, sin importar cuál de las dos salidas de éxito se use.
  void _finish() => Navigator.of(context).pop<bool>(true);

  void _cancel() => Navigator.of(context).pop<bool>(false);

  /// Hoja única de selección de origen. La comparten «Cambiar foto» (P16) y
  /// «Registrar otra prenda» (P14B): sin rutas nuevas ni pantallas duplicadas.
  Future<String?> _elegirFuenteFoto() => showModalBottomSheet<String>(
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
            onTap: () => Navigator.of(sheetContext).pop(WardrobeRoutes.camera),
          ),
          ListTile(
            leading: const Icon(
              flutter.Icons.photo_library,
              color: StyleMateTheme.primary,
            ),
            title: const Text('Elegir de la galería'),
            onTap: () => Navigator.of(sheetContext).pop(WardrobeRoutes.gallery),
          ),
        ],
      ),
    ),
  );

  /// P16 «Cambiar foto»: cámara/galería ya suben la imagen con `_objectPath`.
  /// Elegirla no guarda: el reemplazo solo se aplica al «Guardar cambios».
  Future<void> _changePhoto() async {
    final source = await _elegirFuenteFoto();
    if (source == null || !mounted) {
      return;
    }
    final photo = await Navigator.of(context).pushNamed<PreparedPhoto>(source);
    if (photo != null && mounted) {
      widget.viewModel.setNewPhoto(photo);
      // TASK-044: la foto nueva se vincula, pero el color sigue siendo manual.
    }
  }

  /// TASK-040: «Registrar otra prenda» vuelve a la selección cámara/galería y
  /// **sustituye** esta ruta por un formulario nuevo. Así no se apilan dos
  /// registros y el ViewModel recién creado nace con foto, color, metadatos y
  /// estados limpios; la prenda anterior no se arrastra al nuevo formulario.
  Future<void> _registrarOtraPrenda() async {
    final accion = widget.onRegistrarOtra;
    if (accion != null) {
      accion();
      return;
    }
    final source = await _elegirFuenteFoto();
    if (source == null || !mounted) {
      return;
    }
    final photo = await Navigator.of(context).pushNamed<PreparedPhoto>(source);
    if (photo == null || !mounted) {
      return;
    }
    await Navigator.of(context)
        .pushReplacementNamed(WardrobeRoutes.register, arguments: photo);
  }

  @override
  Widget build(BuildContext context) {
    return StyleMateScreen(
      appBar: StyleMateAppBar(
        title: widget.viewModel.isEditing
            ? 'Editar prenda'
            : 'Registrar prenda',
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(start: 8),
          child: Semantics(
            button: true,
            label: 'Volver',
            excludeSemantics: true,
            child: IconButton(
              key: const ValueKey<String>('volver-registro'),
              tooltip: 'Volver',
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              padding: EdgeInsets.zero,
              icon: const Icon(
                flutter.Icons.arrow_back,
                color: StyleMateTheme.primary,
              ),
              onPressed: _cancel,
            ),
          ),
        ),
      ),
      maxWidth: 412,
      child: ListenableBuilder(
        listenable: widget.viewModel,
        builder: (context, _) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              StyleMateHeader(
                kicker: 'Tu guardarropa',
                title: widget.viewModel.isEditing
                    ? 'Editar prenda'
                    : 'Registrar prenda',
                subtitle: widget.viewModel.isEditing
                    ? 'El identificador no cambia: guardar actualiza esta misma prenda, no crea una copia.'
                    : 'Solo la categoría es obligatoria; los demás datos puedes dejarlos para después.',
                centerTitle: false,
              ),
              if (widget.viewModel.isEditing) ...<Widget>[
                _buildReadOnlyId(widget.viewModel.garment!),
                const SizedBox(height: 16),
              ],
              _buildPreview(widget.viewModel.previewPhoto),
              const SizedBox(height: 16),
              _buildBody(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildReadOnlyId(Garment garment) {
    return Semantics(
      container: true,
      label: 'Identificador de la prenda, solo lectura',
      child: AuthCard(
        key: const ValueKey<String>('edit-garment-id'),
        child: Row(
          children: [
            const Icon(
              flutter.Icons.lock_outlined,
              color: StyleMateTheme.primary,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ID de la prenda (no editable)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.muted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    garment.id,
                    key: const ValueKey<String>('edit-garment-id-value'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: StyleMateTheme.contrast,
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

  Widget _buildPreview(PreparedPhoto photo) {
    final vm = widget.viewModel;
    final editing = vm.isEditing;
    final hasNew = vm.newPhoto != null;
    return Semantics(
      container: true,
      label: editing
          ? (hasNew ? 'Foto nueva seleccionada' : 'Foto actual de la prenda')
          : 'Foto pendiente elegida para registrar',
      child: AuthCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 64,
                  height: 64,
                  child: StyleMatePhoto(
                    imageUrl: photo.signedUrl,
                    semanticLabel: 'Vista previa de la foto elegida',
                    cacheWidth: 128,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    editing
                        ? (hasNew ? 'Foto nueva' : 'Foto actual')
                        : 'Foto elegida',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                ),
              ],
            ),
            if (editing) ...[
              const SizedBox(height: 12),
              const Text(
                'Cambiar foto no guarda por sí solo: debes Guardar cambios. Si '
                'el guardado falla, la foto original se conserva y no se borra.',
                style: TextStyle(
                  fontSize: 12,
                  color: StyleMateTheme.muted,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 10),
              StyleMateButton(
                key: const ValueKey<String>('edit-change-photo'),
                label: 'Cambiar foto',
                onPressed: vm.isBusy ? null : _changePhoto,
              ),
              if (hasNew) ...[
                const SizedBox(height: 4),
                TextButton(
                  key: const ValueKey<String>('edit-keep-photo'),
                  onPressed: vm.isBusy ? null : vm.clearNewPhoto,
                  child: const Text('Conservar la foto actual'),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    final vm = widget.viewModel;
    switch (vm.status) {
      case RegisterState.validando:
      case RegisterState.comprimiendo:
      case RegisterState.guardando:
        return _buildBusy(_busyLabel(vm.status));
      case RegisterState.exito:
        return _buildSuccess();
      case RegisterState.error:
        return _buildError(vm.errorMessage ?? WardrobeMessages.registerError);
      case RegisterState.form:
        return _buildForm();
    }
  }

  String _busyLabel(RegisterState state) {
    switch (state) {
      case RegisterState.validando:
        return 'Estamos revisando que la foto sea JPG o PNG válida…';
      case RegisterState.comprimiendo:
        return 'Estamos reduciendo el tamaño de la foto…';
      case RegisterState.guardando:
        return widget.viewModel.isEditing
            ? 'Guardando los cambios de la prenda…'
            : 'Guardando el registro de la prenda…';
      default:
        return '';
    }
  }

  Widget _buildBusy(String label) =>
      AuthCard(child: StyleMateLoading(message: label));

  Widget _buildSuccess() {
    final editing = widget.viewModel.isEditing;
    final message = editing
        ? WardrobeMessages.editSuccess
        : WardrobeMessages.registerSuccess;
    return Semantics(
      label: message,
      child: AuthCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(
              flutter.Icons.check_circle,
              size: 44,
              color: StyleMateTheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              editing ? 'Cambios guardados' : 'Prenda registrada',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: StyleMateTheme.contrast,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: StyleMateTheme.muted,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            StyleMateButton(
              label: editing ? 'Volver al armario' : 'Ver en el armario',
              onPressed: _finish,
            ),
            if (!editing) ...[
              const SizedBox(height: 10),
              StyleMateButton(
                key: const ValueKey<String>('register-otra-prenda'),
                label: 'Registrar otra prenda',
                onPressed: _registrarOtraPrenda,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildError(String message) => StyleMateErrorState(
    key: const ValueKey<String>('register-error'),
    message: message,
    onRetry: widget.viewModel.retry,
    onBack: _cancel,
    backLabel: 'Cancelar',
  );

  Widget _sectionLabel(String text, {required IconData icon}) => Row(
    children: [
      Icon(icon, color: StyleMateTheme.primary, size: 20),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
          ),
        ),
      ),
    ],
  );

  Widget _buildForm() {
    final form = widget.viewModel.form;
    final subcategorias = form.subcategoriasDisponibles;
    return AuthCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            label: 'Categoría obligatoria',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionLabel(
                  'Categoría de la prenda *',
                  icon: flutter.Icons.category_outlined,
                ),
                const SizedBox(height: 10),
                Wrap(
                  key: const ValueKey<String>('register-categoria'),
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final id in GarmentFormState.categorias)
                      StyleMateCatalogChip(
                        value: 'register-categoria-chip-$id',
                        label: GarmentFormState.etiqueta(id),
                        selected: form.categoria == id,
                        onSelected: (_) => widget.viewModel.setCategoria(id),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (subcategorias.isNotEmpty) ...[
            const SizedBox(height: 26),
            Semantics(
              container: true,
              label: SubcategoriaCatalog.esPatron(form.subcategoria)
                  ? 'Estampado (opcional)'
                  : 'Subcategoría (opcional)',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionLabel(
                    form.categoria == GarmentFormState.categoriaCalzado ||
                            form.categoria == 'accesorios' ||
                            form.categoria == 'carteras'
                        ? 'Subcategoría (opcional)'
                        : 'Estampado (opcional)',
                    icon:
                        form.categoria == GarmentFormState.categoriaCalzado ||
                            form.categoria == 'accesorios' ||
                            form.categoria == 'carteras'
                        ? flutter.Icons.checkroom_outlined
                        : flutter.Icons.palette_outlined,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    key: const ValueKey<String>('register-subcategoria'),
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final id in subcategorias)
                        StyleMateCatalogChip(
                          value: 'register-subcategoria-chip-$id',
                          label: SubcategoriaCatalog.etiqueta(id),
                          selected: form.subcategoria == id,
                          onSelected: (selected) => widget.viewModel
                              .setSubcategoria(selected ? id : null),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 26),
          StyleMateTextField(
            key: const ValueKey<String>('register-nombre'),
            controller: _nombre,
            label: 'Nombre o etiqueta',
            hintText: 'Ej. blusa blanca de verano',
            icon: flutter.Icons.label_outline,
            optional: true,
            onChanged: widget.viewModel.setNombreEtiqueta,
          ),
          const SizedBox(height: 26),
          _buildColorCard(),
          const SizedBox(height: 26),
          Semantics(
            container: true,
            label: 'Estilo (opcional)',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionLabel(
                  'Estilo (opcional)',
                  icon: flutter.Icons.style_outlined,
                ),
                const SizedBox(height: 10),
                Wrap(
                  key: const ValueKey<String>('register-estilo'),
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final id in GarmentFormState.estilos)
                      StyleMateCatalogChip(
                        value: 'register-estilo-chip-$id',
                        label: ProfilePreferenceCatalog.estiloLabels[id] ?? id,
                        selected: widget.viewModel.estiloSeleccionado(id),
                        onSelected: (_) => widget.viewModel.toggleEstilo(id),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          _buildClimaSection(widget.viewModel),
          const SizedBox(height: 26),
          _buildOcasionesSection(widget.viewModel),
          const SizedBox(height: 12),
          StyleMateTextField(
            key: const ValueKey<String>('register-marca'),
            controller: _marca,
            label: 'Marca (opcional)',
            hintText: 'Ej. Nike',
            icon: flutter.Icons.branding_watermark_outlined,
            optional: true,
            onChanged: widget.viewModel.setMarca,
          ),
          const SizedBox(height: 8),
          // Material propio: sin él, el DecoratedBox de AuthCard oculta el
          // fondo y el ripple del ListTile (assert en modo debug).
          Material(
            color: Colors.transparent,
            child: SwitchListTile(
              key: const ValueKey<String>('register-favorita'),
              title: const Text(WardrobeMessages.favoriteLabel),
              value: form.esFavorita,
              onChanged: widget.viewModel.setFavorita,
            ),
          ),
          const SizedBox(height: 26),
          StyleMateButton(
            key: const ValueKey<String>('register-guardar'),
            label: widget.viewModel.isEditing ? 'Guardar cambios' : 'Guardar',
            onPressed: _save,
          ),
          const SizedBox(height: 10),
          StyleMateButton(label: 'Cancelar', onPressed: _cancel),
        ],
      ),
    );
  }

  /// TASK-044: el clima usa la misma fuente única que el asistente
  /// (`GenerationOptions.climas`); no hay texto libre que cree duplicados.
  /// Los metadatos históricos (`lluvia`) siguen legibles y se comparan como
  /// equivalentes a `lluvioso` en la capa de contexto.
  Widget _buildClimaSection(RegisterViewModel vm) {
    return Semantics(
      container: true,
      label: 'Clima apto (opcional)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel(
            'Clima apto (opcional)',
            icon: flutter.Icons.cloud_outlined,
          ),
          const SizedBox(height: 10),
          Wrap(
            key: const ValueKey<String>('register-clima'),
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final opcion in GenerationOptions.climas)
                StyleMateCatalogChip(
                  value: 'register-clima-chip-${opcion.id}',
                  label: opcion.etiqueta,
                  selected: vm.form.clima.contains(opcion.id),
                  onSelected: (_) => vm.toggleClima(opcion.id),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// TASK-040: ocasiones del catálogo oficial DERCAS 6.1, con `GenerationOptions`
  /// como fuente única. Ya no hay texto libre ni valores nuevos: los alias
  /// históricos (`diario`, `deporte`) siguen visibles en la ficha y se comparan
  /// como equivalentes a «Salida casual» sin reescribir la prenda.
  Widget _buildOcasionesSection(RegisterViewModel vm) {
    return Semantics(
      container: true,
      label: 'Ocasiones compatibles (opcional)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionLabel(
            'Ocasiones compatibles (opcional)',
            icon: flutter.Icons.event_outlined,
          ),
          const SizedBox(height: 10),
          Wrap(
            key: const ValueKey<String>('register-ocasiones'),
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final opcion in GenerationOptions.ocasiones)
                StyleMateCatalogChip(
                  value: 'register-ocasiones-chip-${opcion.id}',
                  label: opcion.etiqueta,
                  selected: vm.ocasionSeleccionada(opcion.id),
                  onSelected: (_) => vm.toggleOcasionCanonica(opcion.id),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Muestra circular uniforme (24 px): la etiqueta siempre acompaña al color,
  /// nunca es el único indicador. Los tonos claros llevan un borde violeta
  /// tenue; no se usan contornos negros.
  Widget _swatch(String id) {
    final swatch = ProfilePreferenceCatalog.colorSwatches[id];
    final needsBorder = <String>{'blanco', 'beige', 'amarillo'}.contains(id);
    return Container(
      key: ValueKey<String>('register-color-swatch-$id'),
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: swatch ?? StyleMateTheme.secondary,
        shape: BoxShape.circle,
        border: Border.all(
          color: needsBorder ? StyleMateTheme.primary : StyleMateTheme.line,
          width: 1,
        ),
      ),
    );
  }

  /// Tarjeta compacta del color ya elegido. Conserva el nombre exacto de los
  /// colores personalizados y ofrece una sola acción de cambio.
  Widget _buildColorSeleccionadoCard({
    required String etiqueta,
    String? id,
    required VoidCallback onCambiar,
  }) {
    return Container(
      key: const ValueKey<String>('register-color-seleccionado'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: StyleMateTheme.complementary,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: StyleMateTheme.primary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (id != null &&
                  ProfilePreferenceCatalog.colorSwatches.containsKey(id))
                _swatch(id)
              else
                Container(
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(
                    color: StyleMateTheme.secondary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    flutter.Icons.edit_outlined,
                    size: 14,
                    color: StyleMateTheme.primary,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  etiqueta,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: StyleMateTheme.contrast,
                  ),
                ),
              ),
            ],
          ),
          // TASK-085: se reutiliza el botón canónico de TASK-047/P19: misma
          // tipografía, grosor, color morado oscuro, alineación, espaciado
          // e icono. La clave se mantiene para las pruebas existentes.
          StyleMateChangeButton(
            buttonKey: const ValueKey<String>('register-color-correct'),
            label: 'Cambiar color',
            onPressed: onCambiar,
          ),
        ],
      ),
    );
  }

  /// TASK-044: el color es manual desde el inicio. No se llama al endpoint de
  /// detección ni se muestra una sugerencia automática; los colores ya
  /// guardados se conservan y se muestran en una tarjeta compacta con una sola
  /// acción «Cambiar color».
  Widget _buildColorCard() {
    final vm = widget.viewModel;
    final chosenId = vm.form.colorId;
    final tieneColor = chosenId != null || vm.form.color.trim().isNotEmpty;
    final esPalette =
        chosenId != null &&
        ProfilePreferenceCatalog.colorIds.contains(chosenId);

    return Semantics(
      container: true,
      label: 'Color de la prenda, selección manual (opcional)',
      child: AuthCard(
        key: const ValueKey<String>('register-color'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 4),
            _sectionLabel(
              'Color de la prenda (opcional)',
              icon: flutter.Icons.palette_outlined,
            ),
            const SizedBox(height: 14),
            if (tieneColor && !_editandoColor) ...[
              _buildColorSeleccionadoCard(
                etiqueta: esPalette
                    ? (ProfilePreferenceCatalog.colorLabels[chosenId] ??
                          chosenId)
                    : vm.form.color,
                id: esPalette ? chosenId : null,
                onCambiar: () => setState(() => _editandoColor = true),
              ),
            ] else ...[
              Wrap(
                key: const ValueKey<String>('register-color-palette'),
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final id in GarmentFormState.colores)
                    StyleMateCatalogChip(
                      value: 'register-color-chip-$id',
                      label: ProfilePreferenceCatalog.colorLabels[id] ?? id,
                      avatar: _swatch(id),
                      selected: chosenId == id,
                      onSelected: (_) =>
                          _selectPaletteColor(chosenId == id ? null : id),
                    ),
                  StyleMateCatalogChip(
                    value: 'register-color-none',
                    label: 'Sin color',
                    selected: chosenId == null && vm.form.color.trim().isEmpty,
                    onSelected: (_) => _selectPaletteColor(null),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              StyleMateTextField(
                key: const ValueKey<String>('register-color-custom'),
                controller: _customColor,
                label: 'Otro color',
                hintText: 'Ej. Rosa pastel',
                icon: flutter.Icons.edit_outlined,
                errorText: vm.customColorError,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _applyCustomColor(),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    height: 48,
                    child: TextButton(
                      key: const ValueKey<String>('register-color-custom-use'),
                      onPressed: _applyCustomColor,
                      child: const Text('Usar'),
                    ),
                  ),
                  if (tieneColor)
                    SizedBox(
                      height: 48,
                      child: TextButton(
                        key: const ValueKey<String>('register-color-remove'),
                        onPressed: () {
                          _customColor.clear();
                          widget.viewModel.limpiarColor();
                        },
                        child: const Text('Quitar color'),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}
