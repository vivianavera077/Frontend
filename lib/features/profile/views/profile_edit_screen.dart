// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/core/widgets/stylemate_option_group.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';

/// P06 — Editar perfil: nombre, acceso a P07/P08 y tono de piel.
///
/// Las tres pantallas comparten el mismo [ProfileViewModel] y, por tanto, un
/// único borrador. Editar un grupo no altera los demás y solo [save] escribe en
/// `profiles`; las pantallas de estilos y colores nunca guardan por su cuenta.
///
/// TASK-189: rediseño Old Money. Las reglas de preferencias y guardado no
/// cambian; los colores se siguen eligiendo con [ProfileViewModel.toggleColor]
/// y el texto libre con [ProfileViewModel.setColoresDesdeTexto].
class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key, required this.viewModel});

  final ProfileViewModel viewModel;

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  late final TextEditingController _nombreController;
  late final TextEditingController _colorEscrito;
  String? _errorColorEscrito;

  /// Si los campos ya se sembraron con los datos cargados (una sola vez).
  bool _sembrado = false;

  @override
  void initState() {
    super.initState();
    _nombreController = TextEditingController(
      text: widget.viewModel.draftNombre,
    );
    _colorEscrito = TextEditingController(
      text: _etiquetasColores(widget.viewModel),
    );
    _sembrado = widget.viewModel.data != null;
    widget.viewModel.addListener(_onVmChanged);
    // Si el ViewModel quedó en carga inicial sin nadie que la ejecute (una
    // instancia nueva tras reconstruir la ruta), se inicia aquí. Si ya hay
    // una carga en curso, `load()` la comparte y no duplica la consulta.
    if (widget.viewModel.status == ProfileLoadStatus.loading &&
        widget.viewModel.data == null) {
      widget.viewModel.load();
    }
  }

  /// Cuando la carga termina después de abrir la pantalla, los campos vacíos
  /// se rellenan una sola vez; nunca pisa lo que la usuaria ya escribió.
  void _onVmChanged() {
    if (!mounted || _sembrado) {
      return;
    }
    final vm = widget.viewModel;
    // Solo con la carga terminada: durante `loading` los datos son la
    // identidad de la sesión y aún no traen las preferencias.
    if (vm.status != ProfileLoadStatus.ready) {
      return;
    }
    _sembrado = true;
    if (_nombreController.text.isEmpty && vm.draftNombre.isNotEmpty) {
      _nombreController.text = vm.draftNombre;
    }
    final etiquetas = _etiquetasColores(vm);
    if (_colorEscrito.text.isEmpty && etiquetas.isNotEmpty) {
      _colorEscrito.text = etiquetas;
    }
  }

  static String _etiquetasColores(ProfileViewModel vm) {
    final ids = vm.draftColores;
    if (ids.isEmpty) {
      return '';
    }
    return ids
        .map((id) => ProfilePreferenceCatalog.colorLabels[id] ?? id)
        .join(', ');
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onVmChanged);
    _nombreController.dispose();
    _colorEscrito.dispose();
    super.dispose();
  }

  /// Guarda el color favorito escrito (uno o varios separados por coma).
  void _aplicarColorFavorito(ProfileViewModel vm) {
    final aplicado = vm.setColoresDesdeTexto(_colorEscrito.text);
    setState(() {
      _errorColorEscrito = aplicado
          ? null
          : 'Escribe al menos un color del catálogo (ej. Negro, rojo).';
      _colorEscrito.text = _etiquetasColores(vm);
    });
  }

  Future<void> _saveAndClose() async {
    final saved = await widget.viewModel.save();
    if (!saved || !mounted || !Navigator.of(context).canPop()) {
      return;
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Cambios guardados.')));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return _PreferenceScaffold(
      viewModel: widget.viewModel,
      title: 'Editar perfil',
      subtitle: 'Actualiza tus datos.',
      body: _buildBody,
    );
  }

  Widget _buildBody(BuildContext context, ProfileViewModel vm) {
    final saving = vm.isSaving || vm.status == ProfileLoadStatus.saving;
    final sinDatos = vm.data == null;
    // La carga y el error se muestran SOBRE el formulario: la pantalla nunca
    // se queda solo con un círculo eterno y siempre se puede escribir.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vm.status == ProfileLoadStatus.loading) ...[
          Semantics(
            label: 'Cargando tu perfil',
            child: const Row(
              children: <Widget>[
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _oldMoneyGold,
                  ),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Cargando tu perfil…',
                    style: TextStyle(fontSize: 13, color: _oldMoneyMuted),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (vm.status == ProfileLoadStatus.error) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _oldMoneyCard(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  vm.errorMessage ?? 'No pudimos cargar tu perfil.',
                  style: const TextStyle(
                    fontSize: 14,
                    color: _oldMoneyText,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                if (!vm.errorAlGuardar)
                  StyleMateButton(
                    label: 'Reintentar',
                    backgroundColor: _oldMoneyGold,
                    foregroundColor: _oldMoneyText,
                    borderColor: _oldMoneyGold,
                    onPressed: saving ? null : () => vm.load(),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _oldMoneyCard(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _tituloSeccion('Datos visibles'),
              const SizedBox(height: 12),
              TextField(
                controller: _nombreController,
                enabled: !saving,
                onChanged: vm.setNombre,
                textCapitalization: TextCapitalization.words,
                maxLength: 60,
                decoration: _campoOldMoney(
                  label: 'Nombre visible',
                  hint: 'Escribe tu nombre',
                  helper: 'Si lo dejas vacío, aparecerá «Sin nombre».',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _oldMoneyCard(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _tituloSeccion('Color favorito'),
              const SizedBox(height: 4),
              const Text(
                'Toca uno o varios colores del catálogo.',
                style: TextStyle(fontSize: 12, color: _oldMoneyMuted),
              ),
              const SizedBox(height: 10),
              Semantics(
                label: 'Opciones de colores favoritos',
                child: Wrap(
                  spacing: 2,
                  runSpacing: 2,
                  children: <Widget>[
                    for (final id in ProfilePreferenceCatalog.colorIds)
                      _colorDot(vm, id),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _resumenColores(vm),
                key: const ValueKey<String>('perfil-colores-resumen'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: _oldMoneyMuted,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _oldMoneyCard(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'O escribe el color',
                style: TextStyle(
                  fontFamily: StyleMateTypography.fontDisplay,
                  fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _oldMoneyText,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const ValueKey<String>('perfil-color-escrito'),
                      controller: _colorEscrito,
                      enabled: !saving,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _aplicarColorFavorito(vm),
                      decoration: _campoOldMoney(
                        label: 'Color favorito',
                        hint: 'Ej. Azul, rojo',
                        error: _errorColorEscrito,
                        dense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    key: const ValueKey<String>('perfil-color-agregar'),
                    tooltip: 'Guardar color favorito',
                    onPressed: saving ? null : () => _aplicarColorFavorito(vm),
                    icon: const Icon(Icons.check, color: _oldMoneyText),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _oldMoneyCard(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _tituloSeccion('Tono de piel (opcional)'),
              const SizedBox(height: 12),
              _opcionGrupo(
                'Tono de piel',
                'tono',
                ProfilePreferenceCatalog.tonoIds,
                ProfilePreferenceCatalog.tonoLabels,
                vm.draftTono != null ? <String>{vm.draftTono!} : const {},
                vm.setTono,
              ),
            ],
          ),
        ),
        if (sinDatos) ...[
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Text(
              'Todavía no cargamos tus datos. Puedes escribir, pero '
              'reintenta antes de guardar.',
              style: TextStyle(
                fontSize: 12,
                color: _oldMoneyMuted,
                height: 1.4,
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
        StyleMateButton(
          label: saving ? 'Guardando…' : 'Guardar cambios',
          onPressed: saving || sinDatos ? null : _saveAndClose,
          isLoading: saving,
          enabled: !saving && !sinDatos,
          backgroundColor: _oldMoneyGold,
          foregroundColor: _oldMoneyText,
          borderColor: _oldMoneyGold,
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: saving
              ? null
              : () {
                  vm.startEditing();
                  Navigator.of(context).pop();
                },
          child: const Text(
            'Descartar cambios',
            style: TextStyle(color: _oldMoneyMuted),
          ),
        ),
      ],
    );
  }

  /// Texto de apoyo con los nombres de los colores ya elegidos; nunca sustituye
  /// a la muestra ni al nombre individual de cada opción.
  String _resumenColores(ProfileViewModel vm) {
    final ids = vm.draftColores;
    if (ids.isEmpty) {
      return 'Ningún color seleccionado.';
    }
    final nombres = ids
        .map((id) => ProfilePreferenceCatalog.colorLabels[id] ?? id)
        .join(', ');
    return 'Seleccionados: $nombres';
  }

  /// Bolita pequeña de un color del catálogo con selección múltiple. El área
  /// táctil mide 48 dp aunque el círculo visible sea pequeño.
  Widget _colorDot(ProfileViewModel vm, String id) {
    final etiqueta = ProfilePreferenceCatalog.label(
      id,
      ProfilePreferenceCatalog.colorLabels,
    );
    final muestra = ProfilePreferenceCatalog.colorSwatches[id];
    final seleccionado = vm.draftColores.contains(id);
    final colorIcono = muestra == null || muestra.computeLuminance() > 0.5
        ? _oldMoneyText
        : Colors.white;
    return Semantics(
      button: true,
      selected: seleccionado,
      label: 'Color $etiqueta',
      excludeSemantics: true,
      child: SizedBox(
        width: 48,
        height: 48,
        child: InkWell(
          key: ValueKey<String>('perfil-color-chip-$id'),
          borderRadius: BorderRadius.circular(24),
          onTap: () => vm.toggleColor(id),
          child: Center(
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: muestra,
                shape: BoxShape.circle,
                border: Border.all(
                  color: seleccionado ? _oldMoneyGold : _oldMoneyLine,
                  width: seleccionado ? 2.5 : 1,
                ),
              ),
              child: seleccionado
                  ? Icon(Icons.check, size: 16, color: colorIcono)
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  /// Muestras orientativas de cada tono de piel (no representan a la persona).
  static const Map<String, Color> _tonosPiel = <String, Color>{
    'claro': Color(0xFFF7D9C4),
    'medio-claro': Color(0xFFEDC2A4),
    'medio': Color(0xFFD9A377),
    'medio-oscuro': Color(0xFFB97C4E),
    'oscuro': Color(0xFF7A4A2B),
    'prefiero-no-indicarlo': StyleMateColors.line,
  };

  /// Tono de piel con muestra de color, dos opciones por fila.
  Widget _tonoGrupo(
    String titulo,
    List<String> ids,
    Map<String, String> labels,
    Set<String> seleccionados,
    void Function(String) onSeleccionar,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          titulo,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: _oldMoneyText,
          ),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final ancho = (constraints.maxWidth - 8) / 2;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final id in ids)
                  SizedBox(
                    width: ancho,
                    child: _opcionTono(
                      id,
                      labels[id] ?? id,
                      seleccionados.contains(id),
                      () => onSeleccionar(id),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _opcionTono(
    String id,
    String etiqueta,
    bool seleccionado,
    VoidCallback onTap,
  ) {
    final color = _tonosPiel[id] ?? StyleMateColors.oldMoneyGoldSoft;
    return Semantics(
      button: true,
      selected: seleccionado,
      label: 'Tono de piel: $etiqueta',
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey<String>('perfil-tono-$id'),
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: seleccionado
                ? StyleMateColors.oldMoneyGoldSoft
                : _oldMoneyCream,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: seleccionado ? _oldMoneyGold : _oldMoneyLine,
              width: seleccionado ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: _oldMoneyLine),
                ),
                child: id == 'prefiero-no-indicarlo'
                    ? const Icon(Icons.block, size: 14, color: _oldMoneyMuted)
                    : null,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  etiqueta,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: seleccionado
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: _oldMoneyText,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Grupo de selección única/múltiple representado como chips accesibles.
  Widget _opcionGrupo(
    String titulo,
    String grupo,
    List<String> ids,
    Map<String, String> labels,
    Set<String> seleccionados,
    void Function(String) onSeleccionar,
  ) {
    if (grupo == 'tono') {
      return _tonoGrupo(titulo, ids, labels, seleccionados, onSeleccionar);
    }
    final opciones = ids
        .map(
          (id) => StyleMateOption(
            id: id,
            label: labels[id] ?? id,
            semanticLabel: '${labels[id] ?? id}, $grupo',
          ),
        )
        .toList(growable: false);

    // Para tono es selección única; para estilos/colores es múltiple. El
    // grupo solo permite una selección activa visualmente; el VM gestiona el
    // borrado/múltiple para estilos y colores.
    final activa = seleccionados.isNotEmpty ? seleccionados.first : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          titulo,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: _oldMoneyText,
          ),
        ),
        const SizedBox(height: 8),
        StyleMateOptionGroup(
          titulo: '',
          grupo: grupo,
          opciones: opciones,
          seleccion: activa,
          onSeleccionar: (id) => onSeleccionar(id),
          // Menos aire entre título y opciones, y chips centrados.
          espacioSuperior: 4,
          alineacion: WrapAlignment.center,
        ),
        if (grupo != 'tono') ...[
          const SizedBox(height: 8),
          Semantics(
            label:
                '${seleccionados.length} seleccionada${seleccionados.length == 1 ? '' : 's'}',
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: StyleMateColors.oldMoneyGoldSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${seleccionados.length} seleccionada${seleccionados.length == 1 ? '' : 's'}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _oldMoneyText,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// P07 — Estilos favoritos (selección múltiple, IDs normalizados).
class StylesEditScreen extends StatelessWidget {
  const StylesEditScreen({super.key, required this.viewModel});

  final ProfileViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return _PreferenceScaffold(
      viewModel: viewModel,
      title: 'Estilos favoritos',
      subtitle: 'Elegir estilos solo orienta tus sugerencias.',
      body: (context, vm) {
        final selected = vm.draftEstilos;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              'Puedes elegir más de uno.',
              style: TextStyle(fontSize: 14, color: _oldMoneyMuted),
            ),
            const SizedBox(height: 16),
            Semantics(
              label: 'Opciones de estilos favoritos',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final id in ProfilePreferenceCatalog.estiloIds)
                    StyleMateCatalogChip(
                      value: 'estilo-$id',
                      label: ProfilePreferenceCatalog.label(
                        id,
                        ProfilePreferenceCatalog.estiloLabels,
                      ),
                      selected: selected.contains(id),
                      onSelected: (_) => vm.toggleEstilo(id),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Semantics(
              label: '${selected.length} seleccionados',
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: StyleMateColors.oldMoneyGoldSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${selected.length} seleccionados',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _oldMoneyText,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            StyleMateButton(
              label: 'Listo',
              onPressed: () => Navigator.of(context).pop(),
              backgroundColor: _oldMoneyGold,
              foregroundColor: _oldMoneyText,
              borderColor: _oldMoneyGold,
            ),
          ],
        );
      },
    );
  }
}

/// P08 — Colores favoritos con muestra, nombre legible y casilla.
class ColorsEditScreen extends StatelessWidget {
  const ColorsEditScreen({super.key, required this.viewModel});

  final ProfileViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return _PreferenceScaffold(
      viewModel: viewModel,
      title: 'Colores favoritos',
      subtitle:
          'Cada color tiene su nombre para que no dependas de la '
          'tonalidad.',
      body: (context, vm) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              'Puedes quitarlos cuando quieras. Elegir colores solo orienta '
              'las sugerencias; no limita qué puedes combinar.',
              style: TextStyle(
                fontSize: 13,
                color: _oldMoneyMuted,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            Semantics(
              label: 'Opciones de colores favoritos',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final id in ProfilePreferenceCatalog.colorIds)
                    StyleMateCatalogChip(
                      value: 'color-$id',
                      label: ProfilePreferenceCatalog.label(
                        id,
                        ProfilePreferenceCatalog.colorLabels,
                      ),
                      semanticsLabel:
                          'Color ${ProfilePreferenceCatalog.label(id, ProfilePreferenceCatalog.colorLabels)}',
                      selected: vm.draftColores.contains(id),
                      onSelected: (_) => vm.toggleColor(id),
                      avatar: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: ProfilePreferenceCatalog.colorSwatches[id],
                          shape: BoxShape.circle,
                          border: Border.all(color: _oldMoneyGold, width: 1),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            StyleMateButton(
              label: 'Listo',
              onPressed: () => Navigator.of(context).pop(),
              backgroundColor: _oldMoneyGold,
              foregroundColor: _oldMoneyText,
              borderColor: _oldMoneyGold,
            ),
          ],
        );
      },
    );
  }
}

/// Marco común: logotipo oficial, cabecera, tema y scroll con ancho fijo.
class _PreferenceScaffold extends StatelessWidget {
  const _PreferenceScaffold({
    required this.viewModel,
    required this.title,
    required this.subtitle,
    required this.body,
  });

  final ProfileViewModel viewModel;
  final String title;
  final String subtitle;
  final Widget Function(BuildContext context, ProfileViewModel viewModel) body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _oldMoneyBackground,
      body: SafeArea(
        // TASK-148: el contenido queda arriba. Con Center, una pantalla con
        // pocos datos se veía a media altura y se movía según su altura.
        child: Align(
          alignment: Alignment.topCenter,
          // TASK-046: ancho máximo; a 320 dp no desborda.
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: StyleMateConstants.appMaxWidth.toDouble(),
            ),
            child: SingleChildScrollView(
              // TASK-032: la caja táctil queda a 8 dp de la SafeArea.
              padding: const EdgeInsets.fromLTRB(8, 16, 16, 32),
              child: AnimatedBuilder(
                animation: viewModel,
                builder: (context, _) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // Título a la altura de la flecha de volver.
                      Row(
                        children: <Widget>[
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: Semantics(
                              button: true,
                              label: 'Volver al perfil',
                              excludeSemantics: true,
                              child: IconButton(
                                key: const ValueKey('volver-perfil-editar'),
                                tooltip: 'Volver al perfil',
                                icon: const Icon(
                                  flutter.Icons.arrow_back,
                                  color: _oldMoneyText,
                                ),
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontFamily: StyleMateTypography.fontDisplay,
                                fontFamilyFallback:
                                    StyleMateTypography.fontFamilyFallback,
                                fontSize: 22,
                                fontWeight: FontWeight.w600,
                                color: _oldMoneyText,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              subtitle,
                              style: const TextStyle(
                                fontSize: 13,
                                color: _oldMoneyMuted,
                              ),
                            ),
                            const SizedBox(height: 20),
                            body(context, viewModel),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Paleta Old Money de la vista (TASK-189): aliases de los tokens existentes.
const Color _oldMoneyBackground = StyleMateColors.oldMoneyBackground;
const Color _oldMoneyCream = StyleMateColors.oldMoneyCream;
const Color _oldMoneyGold = StyleMateColors.oldMoneyGold;
const Color _oldMoneyText = StyleMateColors.oldMoneyText;
const Color _oldMoneyMuted = StyleMateColors.oldMoneyMuted;
const Color _oldMoneyLine = StyleMateColors.oldMoneyLine;

BoxDecoration _oldMoneyCard({double radius = 18}) => BoxDecoration(
  color: _oldMoneyCream,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: _oldMoneyGold.withValues(alpha: 0.55)),
);

Widget _tituloSeccion(String texto) => Text(
  texto,
  style: const TextStyle(
    fontFamily: StyleMateTypography.fontDisplay,
    fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    color: _oldMoneyText,
  ),
);

InputDecoration _campoOldMoney({
  required String label,
  String? hint,
  String? helper,
  String? error,
  bool dense = false,
}) {
  OutlineInputBorder borde(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    helperText: helper,
    errorText: error,
    isDense: dense,
    filled: true,
    fillColor: _oldMoneyCream,
    labelStyle: const TextStyle(color: _oldMoneyMuted),
    hintStyle: const TextStyle(color: _oldMoneyMuted),
    helperStyle: const TextStyle(color: _oldMoneyMuted),
    errorStyle: const TextStyle(color: Color(0xFF7A2E2E)),
    enabledBorder: borde(_oldMoneyLine),
    border: borde(_oldMoneyLine),
    focusedBorder: borde(_oldMoneyGold, 1.5),
    errorBorder: borde(const Color(0xFF7A2E2E)),
    focusedErrorBorder: borde(const Color(0xFF7A2E2E), 1.5),
  );
}
