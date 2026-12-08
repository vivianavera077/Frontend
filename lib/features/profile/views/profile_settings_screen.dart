import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_app_bar.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/profile/views/profile_edit_screen.dart';

/// Ajustes del perfil: identidad y acciones de la cuenta, como los ajustes de
/// una aplicación real. Editar perfil y cerrar sesión viven aquí.
class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({
    super.key,
    required this.viewModel,
    required this.onSignOutRequested,
    this.fotoPerfil,
  });

  final ProfileViewModel viewModel;
  final Future<void> Function() onSignOutRequested;

  /// Foto elegida por la usuaria (bytes locales), si existe.
  final Uint8List? fotoPerfil;

  /// Versión visible; debe coincidir con `version` de pubspec.yaml.
  static const String version = '1.0.0';

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  bool _signingOut = false;

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: const Text(
          'Volverás al inicio de sesión y no podrás volver a estas pantallas '
          'con Atrás.',
        ),
        actions: <Widget>[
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
      if (mounted) {
        setState(() => _signingOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Respaldo de sesión: nunca «sin nombre / sin correo» si hay sesión activa.
    final perfil =
        widget.viewModel.data ?? widget.viewModel.sessionRepository.currentProfile;
    final nombre = perfil?.name ?? 'Sin nombre';
    final inicial = nombre.trim().isEmpty
        ? '?'
        : nombre.trim().characters.first.toUpperCase();
    return Scaffold(
      backgroundColor: StyleMateTheme.complementary,
      appBar: StyleMateAppBar(
        title: 'Ajustes',
        leading: Padding(
          padding: const EdgeInsetsDirectional.only(start: 8),
          child: IconButton(
            key: const ValueKey<String>('ajustes-volver'),
            tooltip: 'Volver',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back),
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 412),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: <Widget>[
                Center(
                  child: CircleAvatar(
                    key: const ValueKey<String>('ajustes-avatar'),
                    radius: 28,
                    backgroundColor: const Color(0xFFB39DDB),
                    backgroundImage: widget.fotoPerfil == null
                        ? null
                        : MemoryImage(widget.fotoPerfil!),
                    child: widget.fotoPerfil != null
                        ? null
                        : Text(
                            inicial,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: StyleMateTheme.contrast,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  nombre,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: StyleMateTheme.contrast,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  perfil?.email ?? 'Sin correo',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: StyleMateTheme.muted,
                  ),
                ),
                const SizedBox(height: 20),
                _opcion(
                  clave: 'ajustes-editar-perfil',
                  icono: Icons.person_outline,
                  titulo: 'Editar perfil',
                  subtitulo: 'Nombre, color favorito y tono de piel',
                  onTap: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          ProfileEditScreen(viewModel: widget.viewModel),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _opcion(
                  clave: 'ajustes-cerrar-sesion',
                  icono: Icons.logout,
                  titulo: 'Cerrar sesión',
                  subtitulo: 'Salir de tu cuenta en este dispositivo',
                  onTap: _signingOut ? null : _confirmSignOut,
                ),
                if (_signingOut) ...<Widget>[
                  const SizedBox(height: 20),
                  const Center(
                    child: CircularProgressIndicator(
                      color: StyleMateTheme.primary,
                    ),
                  ),
                ],
                const SizedBox(height: 32),
                const Text(
                  'StyleMate v${ProfileSettingsScreen.version}',
                  key: ValueKey<String>('ajustes-version'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: StyleMateTheme.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _opcion({
    required String clave,
    required IconData icono,
    required String titulo,
    required String subtitulo,
    required VoidCallback? onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: StyleMateTheme.complementary,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: StyleMateTheme.cardBorder),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: ListTile(
          key: ValueKey<String>(clave),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: Icon(icono, color: StyleMateTheme.primary),
          title: Text(
            titulo,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: StyleMateTheme.contrast,
            ),
          ),
          subtitle: Text(
            subtitulo,
            style: const TextStyle(
              fontSize: 12,
              color: StyleMateTheme.muted,
            ),
          ),
          trailing: const Icon(
            Icons.chevron_right,
            color: StyleMateTheme.primary,
          ),
          minTileHeight: 56,
          onTap: onTap,
        ),
      ),
    );
  }
}
