import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/config/supabase_bootstrap.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_card.dart';
import 'package:stylemate/core/widgets/stylemate_header.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/data/services/supabase_auth_gateway.dart';
import 'package:stylemate/features/auth/view_models/recovery_view_model.dart';
import 'package:stylemate/features/auth/widgets/auth_alerta.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_config_banner.dart';
import 'package:stylemate/features/auth/widgets/auth_header.dart';
import 'package:stylemate/features/auth/widgets/auth_success_panel.dart';
import 'package:stylemate/features/auth/widgets/auth_text_field.dart';
import 'package:stylemate/features/session/views/auth_gate.dart';

/// P09 — Solicitar recuperación (RF-112, TASK-006).
///
/// Reutiliza los componentes de P02/P03. La confirmación es neutral: no revela
/// si el correo pertenece a una cuenta. El enlace lo envía Supabase Auth a
/// través del puerto inyectable; esta vista no guarda contraseñas.
class RecoveryRequestScreen extends StatefulWidget {
  const RecoveryRequestScreen({super.key, this.gateway, this.onBackToLogin});

  /// Puerto inyectable para pruebas; por defecto usa el SDK real.
  final SupabaseAuthGateway? gateway;

  /// Destino «Volver al inicio de sesión»; si falta se usa la ruta del gate.
  final VoidCallback? onBackToLogin;

  @override
  State<RecoveryRequestScreen> createState() => _RecoveryRequestScreenState();
}

class _RecoveryRequestScreenState extends State<RecoveryRequestScreen> {
  late final RecoveryViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = RecoveryViewModel(gateway: widget.gateway);
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    _viewModel.validateEmail();
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _requestLink() async {
    await _viewModel.requestLink();
    if (mounted) {
      setState(() {});
    }
  }

  void _requestAnother() {
    _viewModel.prepareNewRequest();
    setState(() {});
  }

  void _backToLogin() {
    final callback = widget.onBackToLogin;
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
      case RecoveryStatus.sending:
        return 'Enviando enlace…';
      case RecoveryStatus.sent:
        return 'Revisa tu correo';
      default:
        return 'Ingresa tu correo y te enviaremos un enlace para crear una '
            'contraseña nueva.';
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
            title: 'Restablece tu contraseña',
            subtitle: _subtitle,
            showLogo: true,
          ),
          if (SupabaseBootstrap.needsAttention) ...<Widget>[
            const AuthConfigBanner(),
            const SizedBox(height: 20),
          ],
          _buildContent(),
        ],
      ),
    );
  }

  Widget _buildContent() {
    switch (_viewModel.status) {
      case RecoveryStatus.sending:
        return _buildSending();
      case RecoveryStatus.sent:
        return _buildSent();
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
                _viewModel.errorMessage ?? RecoveryViewModel.sendErrorMessage,
          ),
          const SizedBox(height: 12),
          Text(
            RecoveryViewModel.limitNote,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: StyleMateTheme.muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
        ],
        StyleMateCard(
          child: StyleMateTextField(
            controller: _viewModel.emailController,
            label: 'Correo electrónico',
            hintText: 'tu@correo.com',
            errorText: _viewModel.fieldErrors['email'],
            icon: Icons.mail_outline,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            helpText: 'Usa el correo con el que ingresas a StyleMate.',
            onChanged: (_) => _onFieldChanged(),
            onFieldSubmitted: (_) => _requestLink(),
          ),
        ),
        const SizedBox(height: 20),
        StyleMateButton(
          label: 'Enviar enlace',
          onPressed: _requestLink,
          enabled: true,
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.center,
          child: TextButton(
            onPressed: _backToLogin,
            style: TextButton.styleFrom(
              foregroundColor: StyleMateTheme.primaryDark,
              minimumSize: const Size(0, 44),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Volver al inicio de sesión'),
          ),
        ),
      ],
    );
  }

  Widget _buildSending() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StyleMateCard(
          child: StyleMateTextField(
            controller: _viewModel.emailController,
            label: 'Correo electrónico',
            hintText: 'tu@correo.com',
            icon: Icons.mail_outline,
            enabled: false,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'No cierres esta pantalla mientras se envía el correo.',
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
          label: 'Enviando enlace…',
          onPressed: null,
          isLoading: true,
          enabled: false,
        ),
      ],
    );
  }

  Widget _buildSent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthSuccessPanel(
          title: 'Revisa tu correo',
          message:
              '${_viewModel.sentMessage}\n\nSi no lo recibes, revisa la carpeta '
              'de spam y espera unos minutos antes de intentarlo de nuevo.',
          actionLabel: 'Solicitar otro enlace',
          onAction: _requestAnother,
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.center,
          child: TextButton(
            onPressed: _backToLogin,
            style: TextButton.styleFrom(
              foregroundColor: StyleMateTheme.primaryDark,
              minimumSize: const Size(0, 44),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Volver al inicio de sesión'),
          ),
        ),
      ],
    );
  }
}
