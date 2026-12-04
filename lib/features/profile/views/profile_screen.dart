// TASK-009: `flutter.Icons` evita el icono incorrecto de `material_ui`.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show Icons;
import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_catalog_chip.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_card.dart';
import 'package:stylemate/features/auth/widgets/auth_header.dart';
import 'package:stylemate/features/history/models/repeticion_umbral.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/profile/views/profile_edit_screen.dart';

/// P04 — Perfil propio (RF-106).
///
/// Los datos se obtienen solo de la sesión autenticada a través de
/// [ProfileViewModel]; no hay parámetros externos ni consultas a otras cuentas.
/// Las preferencias no existen todavía: se muestra el estado vacío acordado.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.viewModel,
    required this.onSignOutRequested,
    required this.onVerGuardados,
  });

  final ProfileViewModel viewModel;

  /// Delega el cierre real al `AuthGateViewModel`; la navegación limpia la
  /// realiza el gate con `pushNamedAndRemoveUntil`.
  final Future<void> Function() onSignOutRequested;

  /// TASK-018: abre P20 desde Perfil, sin pantalla intermedia ni botones
  /// nuevos en «Generar outfit». El UID lo toma P20 del servicio inyectado.
  final VoidCallback onVerGuardados;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _signingOut = false;

  /// RF-609: resalta el chip tocado mientras se confirma la escritura; el
  /// valor definitivo solo se anuncia cuando la lectura persistida lo valida.
  int? _umbralPendiente;

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onViewModelChanged);
    widget.viewModel.load();
  }

  void _onViewModelChanged() {
    if (!mounted) {
      return;
    }
    setState(() {
      // Solo se retira el resaltado cuando el servicio confirmó (o restauró)
      // el valor; nunca antes, para no fingir un guardado no verificado.
      if (widget.viewModel.avisoUmbral != null) {
        _umbralPendiente = null;
      }
    });
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onViewModelChanged);
    super.dispose();
  }

  /// El chip deja de estar pendiente en cuanto el ViewModel publica el valor
  /// persistido (confirmado o restaurado tras un fallo).
  void _onUmbralTocado(int dias) {
    setState(() => _umbralPendiente = dias);
    widget.viewModel.guardarUmbral(dias);
  }

  /// Abre P06 con el mismo ViewModel: el borrador se comparte con P07/P08.
  Future<void> _openEditProfile() {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ProfileEditScreen(viewModel: widget.viewModel),
      ),
    );
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: const Text(
          'Volverás al inicio de sesión y no podrás volver a estas pantallas '
          'con Atrás.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Sí, cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _signingOut = true);
    try {
      await widget.onSignOutRequested();
    } catch (_) {
      // El gate ya fuerza el destino de login; si falla, se rehabilita el botón.
      if (mounted) {
        setState(() => _signingOut = false);
      }
    }
  }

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
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const StyleMateHeader(
                    kicker: 'Tu espacio',
                    title: 'Mi perfil',
                    subtitle:
                        'Tus datos y preferencias. Solo tú puedes verlos.',
                    showLogo: true,
                  ),
                  const SizedBox(height: 20),
                  _buildStatusContent(),
                  const SizedBox(height: 16),
                  _buildGuardadosRow(),
                  const SizedBox(height: 24),
                  _buildSignOutSection(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusContent() {
    switch (widget.viewModel.status) {
      case ProfileLoadStatus.loading:
      case ProfileLoadStatus.saving:
        return _buildLoading();
      case ProfileLoadStatus.error:
        return _buildError();
      case ProfileLoadStatus.ready:
        return _buildReady();
    }
  }

  Widget _buildLoading() {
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

  Widget _buildError() {
    return AuthCard(
      error: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.error_outline,
            size: 40,
            color: StyleMateTheme.primary,
          ),
          const SizedBox(height: 12),
          const Text(
            'No pudimos cargar tu perfil. Revisa tu conexión e inténtalo de '
            'nuevo.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: StyleMateTheme.contrast,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          StyleMateButton(
            label: 'Reintentar',
            onPressed: () => widget.viewModel.load(),
          ),
        ],
      ),
    );
  }

  Widget _buildReady() {
    final profile = widget.viewModel.data;
    if (profile == null) {
      return _buildError();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.person_outline,
                size: 26,
                color: StyleMateTheme.primary,
              ),
              const SizedBox(height: 12),
              const Text(
                'Nombre',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: StyleMateTheme.muted,
                ),
              ),
              const SizedBox(height: 4),
              Text(profile.name, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 20),
              const Text(
                'Correo electrónico',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: StyleMateTheme.muted,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                profile.email ?? 'Sin correo',
                style: Theme.of(context).textTheme.bodyLarge,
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
                'Preferencias',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: StyleMateTheme.contrast,
                ),
              ),
              const SizedBox(height: 8),
              if (!profile.hasPreferences)
                const Text(
                  ProfileData.emptyPreferencesMessage,
                  style: TextStyle(
                    fontSize: 14,
                    color: StyleMateTheme.muted,
                    height: 1.5,
                  ),
                )
              else
                Semantics(
                  label: 'Preferencias guardadas',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _preferenceRow(
                        'Estilos',
                        ProfilePreferenceCatalog.summary(
                          profile.estilos,
                          ProfilePreferenceCatalog.estiloLabels,
                        ),
                      ),
                      _preferenceRow(
                        'Colores',
                        ProfilePreferenceCatalog.summary(
                          profile.colores,
                          ProfilePreferenceCatalog.colorLabels,
                        ),
                      ),
                      if (profile.tono != null)
                        _preferenceRow(
                          'Tono de piel',
                          ProfilePreferenceCatalog.label(
                            profile.tono!,
                            ProfilePreferenceCatalog.tonoLabels,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildUmbralCard(),
        const SizedBox(height: 16),
        StyleMateButton(label: 'Editar perfil', onPressed: _openEditProfile),
      ],
    );
  }

  /// RF-609: tarjeta compacta dentro de las preferencias. Cuatro chips con la
  /// anatomía de TASK-044; el valor se envía al backend, nunca se calcula aquí.
  Widget _buildUmbralCard() {
    final vm = widget.viewModel;
    return AuthCard(
      child: Semantics(
        container: true,
        label:
            'Aviso de repetición. Umbral actual: '
            '${UmbralRepeticion.etiqueta(vm.repeticionUmbralDias)}.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Aviso de repetición',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: StyleMateTheme.contrast,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final dias in UmbralRepeticion.valores)
                  StyleMateCatalogChip(
                    value: 'umbral-$dias',
                    label: UmbralRepeticion.etiqueta(dias),
                    selected:
                        (_umbralPendiente ?? vm.repeticionUmbralDias) == dias,
                    onSelected: (_) => _onUmbralTocado(dias),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Te avisaremos si vuelves a usar una combinación dentro de este '
              'periodo. No bloquea ni cuenta guardados sin uso.',
              style: TextStyle(
                fontSize: 11,
                color: StyleMateTheme.muted,
                height: 1.4,
              ),
            ),
            if (vm.avisoUmbral != null) ...[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  vm.avisoUmbral!,
                  style: const TextStyle(
                    fontSize: 11,
                    color: StyleMateTheme.contrast,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _preferenceRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        '$label: $value',
        style: const TextStyle(
          fontSize: 14,
          color: StyleMateTheme.muted,
          height: 1.5,
        ),
      ),
    );
  }

  /// TASK-018 — acceso directo a P20 desde Perfil.
  ///
  /// Fila con el marcador del historial y flecha de acceso; mantiene la paleta
  /// StyleMate y un área táctil de 56 px, por encima del mínimo de 48.
  Widget _buildGuardadosRow() {
    return Semantics(
      button: true,
      label: 'Mis outfits guardados. Abrir historial de outfits guardados.',
      child: Container(
        key: const ValueKey('perfil-ver-guardados'),
        decoration: BoxDecoration(
          color: StyleMateTheme.complementary,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: StyleMateTheme.cardBorder),
        ),
        // Material propio para que el ripple del ListTile no quede oculto
        // sobre el DecoratedBox contenedor.
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 4,
            ),
            leading: const Icon(
              flutter.Icons.bookmark_border,
              color: StyleMateTheme.primary,
            ),
            title: const Text(
              'Mis outfits guardados',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: StyleMateTheme.contrast,
              ),
            ),
            trailing: const Icon(
              flutter.Icons.chevron_right,
              color: StyleMateTheme.primary,
            ),
            minTileHeight: 56,
            onTap: widget.onVerGuardados,
          ),
        ),
      ),
    );
  }

  Widget _buildSignOutSection() {
    return Semantics(
      button: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StyleMateButton(
            label: 'Cerrar sesión',
            onPressed: _confirmSignOut,
            isLoading: _signingOut,
            enabled: !_signingOut,
          ),
          const SizedBox(height: 12),
          const Text(
            'Volverás al inicio de sesión y no podrás volver a estas pantallas '
            'con Atrás.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
          ),
        ],
      ),
    );
  }
}
