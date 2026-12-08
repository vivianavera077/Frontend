import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';
import 'package:stylemate/core/widgets/stylemate_header.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/data/services/supabase_auth_gateway.dart';
import 'package:stylemate/features/auth/view_models/recovery_view_model.dart';
import 'package:stylemate/features/auth/widgets/auth_alerta.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_header.dart';
import 'package:stylemate/features/auth/widgets/auth_success_panel.dart';
import 'package:stylemate/features/auth/widgets/auth_text_field.dart';
import 'package:stylemate/features/session/views/auth_gate.dart';

/// P10 — Nueva contraseña (RF-112, TASK-006).
///
/// El SDK de Supabase Auth canjea el deep link (query/fragmento) y emite
/// `passwordRecovery`; esta vista NO parsea tokens ni lee la URL. La sesión
/// temporal solo permite `updateUser` y se cierra al terminar.
class RecoveryNewPasswordScreen extends StatefulWidget {
  const RecoveryNewPasswordScreen({
    super.key,
    this.gateway,
    this.onCompleted,
    this.linkValid = true,
  });

  /// Puerto inyectable para pruebas; por defecto usa el SDK real.
  final SupabaseAuthGateway? gateway;

  /// Aviso al gate de que la recuperación terminó y el destino es login.
  final VoidCallback? onCompleted;

  /// `false` cuando el callback del enlace no entregó sesión de recuperación.
  final bool linkValid;

  @override
  State<RecoveryNewPasswordScreen> createState() =>
      _RecoveryNewPasswordScreenState();
}

class _RecoveryNewPasswordScreenState extends State<RecoveryNewPasswordScreen> {
  late final RecoveryViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = RecoveryViewModel(
      gateway: widget.gateway,
      onCompleted: widget.onCompleted,
      linkValid: widget.linkValid,
    );
    if (!widget.linkValid) {
      _viewModel.markLinkInvalid();
    }
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    if (_viewModel.status == RecoveryStatus.idle ||
        _viewModel.status == RecoveryStatus.error) {
      _viewModel.validateNewPassword();
    }
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _submit() async {
    await _viewModel.submitNewPassword();
    if (mounted) {
      setState(() {});
    }
  }

  void _togglePassword() {
    _viewModel.togglePasswordVisibility();
    setState(() {});
  }

  void _toggleConfirmPassword() {
    _viewModel.toggleConfirmPasswordVisibility();
    setState(() {});
  }

  void _requestAnotherLink() {
    Navigator.pushNamedAndRemoveUntil(
      context,
      SessionRoutes.recoveryRequest,
      (_) => false,
    );
  }

  void _goToLogin() {
    final callback = widget.onCompleted;
    if (callback != null) {
      callback();
      return;
    }
    Navigator.pushNamedAndRemoveUntil(
      context,
      SessionRoutes.login,
      (_) => false,
    );
  }

  String get _subtitle {
    switch (_viewModel.status) {
      case RecoveryStatus.invalidLink:
        return 'Solicita otro enlace para continuar.';
      case RecoveryStatus.updating:
        return 'Guardando contraseña…';
      case RecoveryStatus.success:
        return 'Contraseña actualizada.';
      default:
        return 'Elige una contraseña nueva para tu cuenta.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return StyleMateScreen(
      maxWidth: 412,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 8),
          StyleMateHeader(
            kicker: 'Recupera tu cuenta',
            title: 'Crea una contraseña nueva',
            subtitle: _subtitle,
            showLogo: true,
          ),
          _buildContent(),
        ],
      ),
    );
  }

  Widget _buildContent() {
    switch (_viewModel.status) {
      case RecoveryStatus.invalidLink:
        return _buildInvalidLink();
      case RecoveryStatus.updating:
        return _buildUpdating();
      case RecoveryStatus.success:
        return AuthSuccessPanel(
          title: 'Contraseña actualizada',
          message: 'Ya puedes iniciar sesión con tu nueva contraseña.',
          actionLabel: 'Ir al inicio de sesión',
          onAction: _goToLogin,
        );
      default:
        return _buildForm(showError: _viewModel.status == RecoveryStatus.error);
    }
  }

  Widget _buildForm({bool showError = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showError) ...[
          AuthAlerta(
            message:
                _viewModel.errorMessage ?? RecoveryViewModel.updateErrorMessage,
          ),
          const SizedBox(height: 12),
          Text(
            'Si el enlace dejó de ser válido, solicita uno nuevo.',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: StyleMateTheme.muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
        ],
        Text(
          'Debe tener al menos 8 caracteres. Evita una contraseña que uses en '
          'otros sitios.',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: StyleMateTheme.muted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 16),
        StyleMateCard(
          child: StyleMateTextField(
            controller: _viewModel.passwordController,
            label: 'Nueva contraseña',
            hintText: 'Tu nueva contraseña',
            errorText: _viewModel.fieldErrors['password'],
            icon: Icons.lock_outline,
            obscureText: _viewModel.isObscurePassword,
            enabled: true,
            helpText: 'Mínimo 8 caracteres. No compartas tu contraseña.',
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            onChanged: (_) => _onFieldChanged(),
            suffixIcon: IconButton(
              icon: Icon(
                _viewModel.isObscurePassword
                    ? Icons.visibility
                    : Icons.visibility_off,
                color: StyleMateTheme.primary,
              ),
              onPressed: _togglePassword,
              tooltip: _viewModel.isObscurePassword
                  ? 'Mostrar contraseña'
                  : 'Ocultar contraseña',
            ),
          ),
        ),
        const SizedBox(height: 16),
        StyleMateCard(
          child: StyleMateTextField(
            controller: _viewModel.confirmPasswordController,
            label: 'Confirmar contraseña',
            hintText: 'Repite tu contraseña',
            errorText: _viewModel.fieldErrors['confirmPassword'],
            icon: Icons.lock_outline,
            obscureText: _viewModel.isObscureConfirmPassword,
            enabled: true,
            helpText: 'Repite la contraseña para confirmarla.',
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            onChanged: (_) => _onFieldChanged(),
            onFieldSubmitted: (_) => _submit(),
            suffixIcon: IconButton(
              icon: Icon(
                _viewModel.isObscureConfirmPassword
                    ? Icons.visibility
                    : Icons.visibility_off,
                color: StyleMateTheme.primary,
              ),
              onPressed: _toggleConfirmPassword,
              tooltip: _viewModel.isObscureConfirmPassword
                  ? 'Mostrar contraseña'
                  : 'Ocultar contraseña',
            ),
          ),
        ),
        const SizedBox(height: 20),
        StyleMateButton(
          label: 'Guardar contraseña',
          onPressed: _submit,
          enabled: true,
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.center,
          child: TextButton(
            onPressed: _requestAnotherLink,
            style: TextButton.styleFrom(
              foregroundColor: StyleMateTheme.primaryDark,
              minimumSize: const Size(0, 44),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Solicitar otro enlace'),
          ),
        ),
      ],
    );
  }

  Widget _buildUpdating() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StyleMateCard(
          child: StyleMateTextField(
            controller: _viewModel.passwordController,
            label: 'Nueva contraseña',
            icon: Icons.lock_outline,
            obscureText: true,
            enabled: false,
          ),
        ),
        const SizedBox(height: 16),
        StyleMateCard(
          child: StyleMateTextField(
            controller: _viewModel.confirmPasswordController,
            label: 'Confirmar contraseña',
            icon: Icons.lock_outline,
            obscureText: true,
            enabled: false,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'No cierres esta pantalla mientras se guarda.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: StyleMateTheme.muted,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 20),
        const StyleMateButton(
          label: 'Guardando contraseña…',
          onPressed: null,
          isLoading: true,
          enabled: false,
        ),
      ],
    );
  }

  Widget _buildInvalidLink() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(
          child: Icon(Icons.link_off, size: 56, color: StyleMateTheme.primary),
        ),
        const SizedBox(height: 20),
        const Text(
          'Enlace no disponible',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 28,
            height: 1.15,
            fontWeight: FontWeight.w600,
            color: StyleMateTheme.contrast,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 8),
        AuthAlerta(
          message:
              _viewModel.errorMessage ?? RecoveryViewModel.invalidLinkMessage,
        ),
        const SizedBox(height: 24),
        StyleMateButton(
          label: 'Solicitar otro enlace',
          onPressed: _requestAnotherLink,
        ),
      ],
    );
  }
}
