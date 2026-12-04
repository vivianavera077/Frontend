// TASK-032: se usa el IconData de Flutter para la flecha común de M1–M3.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_card.dart';
import 'package:stylemate/features/auth/widgets/auth_header.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';

/// P06 — Editar perfil: nombre, acceso a P07/P08 y tono de piel.
///
/// Las tres pantallas comparten el mismo [ProfileViewModel] y, por tanto, un
/// único borrador. Editar un grupo no altera los demás y solo [save] escribe en
/// `profiles`; las pantallas de estilos y colores nunca guardan por su cuenta.
class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key, required this.viewModel});

  final ProfileViewModel viewModel;

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  late final TextEditingController _nombreController;

  @override
  void initState() {
    super.initState();
    _nombreController = TextEditingController(
      text: widget.viewModel.draftNombre,
    );
  }

  @override
  void dispose() {
    _nombreController.dispose();
    super.dispose();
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

  Future<void> _openPreference(Widget screen) {
    return Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return _PreferenceScaffold(
      viewModel: widget.viewModel,
      title: 'Editar perfil',
      subtitle: 'Actualiza tus datos y preferencias. Solo tú puedes verlos.',
      // TASK-032: solo aquí se retira la palabra «Volver»; la flecha sigue
      // funcionando y conserva su etiqueta accesible.
      mostrarEtiquetaVolver: false,
      body: _buildBody,
    );
  }

  Widget _buildBody(BuildContext context, ProfileViewModel vm) {
    if (vm.status == ProfileLoadStatus.loading) {
      return Semantics(
        label: 'Cargando tu perfil',
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 56),
          child: Center(
            child: CircularProgressIndicator(color: StyleMateTheme.primary),
          ),
        ),
      );
    }

    final saving = vm.isSaving || vm.status == ProfileLoadStatus.saving;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Datos visibles',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: StyleMateTheme.contrast,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nombreController,
                enabled: !saving,
                onChanged: vm.setNombre,
                textCapitalization: TextCapitalization.words,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'Nombre visible',
                  hintText: 'Escribe tu nombre',
                  helperText: 'Si lo dejas vacío, aparecerá «Sin nombre».',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AuthCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tus preferencias',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: StyleMateTheme.contrast,
                ),
              ),
              const SizedBox(height: 4),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Estilos favoritos'),
                subtitle: Text(
                  ProfilePreferenceCatalog.summary(
                    vm.draftEstilos,
                    ProfilePreferenceCatalog.estiloLabels,
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: StyleMateTheme.primary,
                ),
                onTap: saving
                    ? null
                    : () => _openPreference(
                        StylesEditScreen(viewModel: widget.viewModel),
                      ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Colores favoritos'),
                subtitle: Text(
                  ProfilePreferenceCatalog.summary(
                    vm.draftColores,
                    ProfilePreferenceCatalog.colorLabels,
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: StyleMateTheme.primary,
                ),
                onTap: saving
                    ? null
                    : () => _openPreference(
                        ColorsEditScreen(viewModel: widget.viewModel),
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AuthCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Tono de piel (opcional)',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: StyleMateTheme.contrast,
                ),
              ),
              const SizedBox(height: 12),
              Semantics(
                label: 'Opciones de tono de piel',
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final id in ProfilePreferenceCatalog.tonoIds)
                      StyleMateCatalogChip(
                        value: 'tono-$id',
                        label: ProfilePreferenceCatalog.label(
                          id,
                          ProfilePreferenceCatalog.tonoLabels,
                        ),
                        selected: vm.draftTono == id,
                        onSelected: (selected) =>
                            vm.setTono(selected ? id : null),
                        enabled: !saving,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (vm.status == ProfileLoadStatus.error &&
            vm.errorMessage != null) ...[
          const SizedBox(height: 16),
          Semantics(
            label: 'Error al guardar: ${vm.errorMessage}',
            child: AuthCard(
              error: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: StyleMateTheme.primary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    vm.errorMessage!,
                    style: const TextStyle(
                      fontSize: 14,
                      color: StyleMateTheme.contrast,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
        StyleMateButton(
          label: saving ? 'Guardando…' : 'Guardar cambios',
          onPressed: saving ? null : _saveAndClose,
          isLoading: saving,
          enabled: !saving,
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
            style: TextStyle(color: StyleMateTheme.muted),
          ),
        ),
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
          children: [
            const Text(
              'Puedes elegir más de uno.',
              style: TextStyle(fontSize: 14, color: StyleMateTheme.muted),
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
                    color: StyleMateTheme.tertiary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${selected.length} seleccionados',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: StyleMateTheme.contrast,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            StyleMateButton(
              label: 'Listo',
              onPressed: () => Navigator.of(context).pop(),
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
          children: [
            const Text(
              'Puedes quitarlos cuando quieras. Elegir colores solo orienta '
              'las sugerencias; no limita qué puedes combinar.',
              style: TextStyle(
                fontSize: 13,
                color: StyleMateTheme.muted,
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
                          border: Border.all(
                            color: StyleMateTheme.primary,
                            width: 1,
                          ),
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
    this.mostrarEtiquetaVolver = true,
  });

  final ProfileViewModel viewModel;
  final String title;
  final String subtitle;
  final bool mostrarEtiquetaVolver;
  final Widget Function(BuildContext context, ProfileViewModel viewModel) body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StyleMateTheme.complementary,
      body: SafeArea(
        child: Center(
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
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: mostrarEtiquetaVolver
                            ? TextButton.icon(
                                onPressed: () => Navigator.of(context).pop(),
                                icon: const Icon(
                                  Icons.arrow_back,
                                  color: StyleMateTheme.primary,
                                ),
                                label: const Text(
                                  'Volver',
                                  style: TextStyle(
                                    color: StyleMateTheme.primary,
                                  ),
                                ),
                              )
                            : Semantics(
                                button: true,
                                label: 'Volver al perfil',
                                excludeSemantics: true,
                                child: SizedBox(
                                  width: 48,
                                  height: 48,
                                  child: IconButton(
                                    key: const ValueKey('volver-perfil-editar'),
                                    tooltip: 'Volver al perfil',
                                    icon: const Icon(
                                      flutter.Icons.arrow_back,
                                      color: StyleMateTheme.primary,
                                    ),
                                    onPressed: () =>
                                        Navigator.of(context).pop(),
                                  ),
                                ),
                              ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            StyleMateHeader(
                              kicker: 'Tu espacio',
                              title: title,
                              subtitle: subtitle,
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
