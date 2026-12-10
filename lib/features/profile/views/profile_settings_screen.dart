import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/profile/views/profile_edit_screen.dart';

/// Ajustes del perfil: identidad y acciones de la cuenta, como los ajustes de
/// una aplicación real. Editar perfil y cerrar sesión viven aquí.
///
/// TASK-189: misma estructura y acciones, presentación Old Money (crema,
/// dorado y marrón oscuro) con Playfair en los títulos.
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
        backgroundColor: _oldMoneyCream,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: _oldMoneyGold.withValues(alpha: 0.55)),
        ),
        title: const Text(
          '¿Cerrar sesión?',
          style: TextStyle(
            fontFamily: StyleMateTypography.fontDisplay,
            fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
            color: _oldMoneyText,
          ),
        ),
        content: const Text(
          'Volverás al inicio de sesión y no podrás volver a estas pantallas '
          'con Atrás.',
          style: TextStyle(color: _oldMoneyText, height: 1.4),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: TextButton.styleFrom(foregroundColor: _oldMoneyMuted),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: _oldMoneyWine),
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
        widget.viewModel.data ??
        widget.viewModel.sessionRepository.currentProfile;
    final nombre = perfil?.name ?? 'Sin nombre';
    final iniciales = _iniciales(nombre);
    return Scaffold(
      backgroundColor: _oldMoneyBackground,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 412),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: <Widget>[
                Row(
                  children: <Widget>[
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: IconButton(
                        key: const ValueKey<String>('ajustes-volver'),
                        tooltip: 'Volver',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.arrow_back,
                          color: _oldMoneyText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Expanded(
                      child: Text(
                        'Ajustes',
                        style: TextStyle(
                          fontFamily: StyleMateTypography.fontDisplay,
                          fontFamilyFallback:
                              StyleMateTypography.fontFamilyFallback,
                          fontSize: 26,
                          fontWeight: FontWeight.w600,
                          color: _oldMoneyText,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: _oldMoneyCard(),
                  child: Column(
                    children: <Widget>[
                      Container(
                        key: const ValueKey<String>('ajustes-avatar'),
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: StyleMateColors.oldMoneyGoldSoft,
                          border: Border.all(color: _oldMoneyGold, width: 2),
                        ),
                        child: ClipOval(
                          child: widget.fotoPerfil != null
                              ? Image.memory(
                                  widget.fotoPerfil!,
                                  fit: BoxFit.cover,
                                  semanticLabel: 'Foto de perfil',
                                )
                              : Center(
                                  child: Text(
                                    iniciales,
                                    style: const TextStyle(
                                      fontFamily:
                                          StyleMateTypography.fontDisplay,
                                      fontFamilyFallback: StyleMateTypography
                                          .fontFamilyFallback,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w600,
                                      color: _oldMoneyText,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        nombre,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: StyleMateTypography.fontDisplay,
                          fontFamilyFallback:
                              StyleMateTypography.fontFamilyFallback,
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: _oldMoneyText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        perfil?.email ?? 'Sin correo',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: _oldMoneyMuted,
                        ),
                      ),
                    ],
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
                  colorIcono: _oldMoneyWine,
                  onTap: _signingOut ? null : _confirmSignOut,
                ),
                if (_signingOut) ...<Widget>[
                  const SizedBox(height: 20),
                  const Center(
                    child: CircularProgressIndicator(color: _oldMoneyGold),
                  ),
                ],
                const SizedBox(height: 32),
                const Text(
                  'StyleMate v${ProfileSettingsScreen.version}',
                  key: ValueKey<String>('ajustes-version'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: _oldMoneyMuted),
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
    Color? colorIcono,
  }) {
    return Container(
      decoration: _oldMoneyCard(radius: 16),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: ListTile(
          key: ValueKey<String>(clave),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 6,
          ),
          leading: Icon(icono, color: colorIcono ?? _oldMoneyGold),
          title: Text(
            titulo,
            style: const TextStyle(
              fontFamily: StyleMateTypography.fontDisplay,
              fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: _oldMoneyText,
            ),
          ),
          subtitle: Text(
            subtitulo,
            style: const TextStyle(fontSize: 12, color: _oldMoneyMuted),
          ),
          trailing: const Icon(Icons.chevron_right, color: _oldMoneyGold),
          minTileHeight: 64,
          onTap: onTap,
        ),
      ),
    );
  }

  /// Hasta dos iniciales; «?» cuando no hay nombre real.
  static String _iniciales(String nombre) {
    final limpio = nombre.trim();
    if (limpio.isEmpty || limpio == 'Sin nombre') {
      return '?';
    }
    final partes = limpio
        .split(RegExp(r'\s+'))
        .where((parte) => parte.isNotEmpty)
        .toList(growable: false);
    if (partes.isEmpty) {
      return '?';
    }
    final primera = partes.first.characters.first.toUpperCase();
    if (partes.length == 1) {
      return primera;
    }
    return primera + partes[1].characters.first.toUpperCase();
  }
}

// Paleta Old Money de la vista (TASK-189): aliases de los tokens existentes.
const Color _oldMoneyBackground = StyleMateColors.oldMoneyBackground;
const Color _oldMoneyCream = StyleMateColors.oldMoneyCream;
const Color _oldMoneyGold = StyleMateColors.oldMoneyGold;
const Color _oldMoneyText = StyleMateColors.oldMoneyText;
const Color _oldMoneyMuted = StyleMateColors.oldMoneyMuted;
const Color _oldMoneyWine = Color(0xFF7A2E2E);

BoxDecoration _oldMoneyCard({double radius = 18}) => BoxDecoration(
  color: _oldMoneyCream,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: _oldMoneyGold.withValues(alpha: 0.55)),
);
