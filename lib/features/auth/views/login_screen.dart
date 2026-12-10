import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/config/supabase_bootstrap.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/data/repositories/auth_repository.dart';
import 'package:stylemate/features/auth/view_models/login_view_model.dart';
import 'package:stylemate/features/auth/views/register_screen.dart';
import 'package:stylemate/features/auth/widgets/auth_alerta.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_config_banner.dart';
import 'package:stylemate/features/auth/widgets/auth_success_panel.dart';
import 'package:stylemate/features/auth/widgets/auth_text_field.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';
import 'package:stylemate/features/session/views/auth_gate.dart';

/// Marrón Old Money del botón principal; solo presentación local.
const Color _oldMoneyBrown = Color(0xFF3E2723);

/// P03 — Inicio de sesión (RF-103).
///
/// Rediseño Old Money (TASK-182): fondo crema, monograma con wordmark, título
/// serif, tarjeta con borde dorado y botón marrón. `LoginViewModel`,
/// `AuthRepository`, `AuthValidators`, `_submit`, la visibilidad de contraseña,
/// la recuperación (RF-112) y la navegación al registro permanecen intactos.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.repository,
    this.onAuthenticated,
    this.onRecoveryRequested,
  });

  /// Repositorio inyectable para pruebas; por defecto usa la API real.
  final AuthRepository? repository;

  /// Confirmación del inicio de sesión correcto (RF-103 → P05). El gate la usa
  /// para abrir el shell privado; si no se entrega, se conserva el panel de
  /// éxito del prototipo aprobado.
  final VoidCallback? onAuthenticated;

  /// Apertura opcional de P09 (RF-112). Si no se entrega, se navega por el
  /// nombre de ruta registrado en `main.dart` (`/recovery-request`). Inyectable
  /// para pruebas; no altera el inicio de sesión ni `onAuthenticated`.
  final VoidCallback? onRecoveryRequested;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final LoginViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = LoginViewModel(repository: widget.repository);
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    _viewModel.validate();
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _submit() async {
    if (_viewModel.isLoading || !_viewModel.isFormValid) {
      return;
    }
    final submission = _viewModel.submit();
    if (mounted) {
      setState(() {});
    }
    await submission;
    if (!mounted) {
      return;
    }
    setState(() {});
    if (_viewModel.status == LoginStatus.success) {
      widget.onAuthenticated?.call();
    }
  }

  void _togglePasswordVisibility() {
    _viewModel.togglePasswordVisibility();
    setState(() {});
  }

  void _openRegister() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (context) => const RegisterScreen()),
    );
  }

  String get _subtitle =>
      'Organiza tu armario, crea outfits y recibe sugerencias con estilo.';

  /// RF-112: abre P09 sin tocar la sesión ni el callback de autenticación.
  void _openRecovery() {
    final callback = widget.onRecoveryRequested;
    if (callback != null) {
      callback();
      return;
    }
    Navigator.of(context).pushNamed(SessionRoutes.recoveryRequest);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return Scaffold(
      // Fondo crema Old Money; el lienzo interior es transparente.
      backgroundColor: StyleMateColors.oldMoneyBackground,
      resizeToAvoidBottomInset: true,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 360;
          final largeText = MediaQuery.textScalerOf(context).scale(1.0) > 1.3;
          // La filigrana solo aparece con espacio y sin escalado grande: en
          // 320 dp o con fuente ampliada no estorba.
          final showOrnaments = !compact && !largeText;
          final horizontal = compact ? 20.0 : 24.0;

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              if (showOrnaments)
                Positioned(
                  right: 12,
                  bottom: 18,
                  child: ExcludeSemantics(
                    child: Opacity(
                      opacity: 0.06,
                      child: Image.asset(
                        StyleMateLogo.assetPath,
                        width: 116,
                        height: 78,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                        excludeFromSemantics: true,
                        errorBuilder: (context, error, stackTrace) =>
                            const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
              SafeArea(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    horizontal,
                    compact ? 24 : 32,
                    horizontal,
                    32,
                  ),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 412),
                      child: _motionAware(
                        reduceMotion: reduceMotion,
                        child: Theme(
                          data: _loginTheme(Theme.of(context)),
                          child: Semantics(
                            container: true,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                const SizedBox(height: 8),
                                const Center(child: StyleMateLogo(width: 96)),
                                const SizedBox(height: 10),
                                const _StyleMateWordmark(),
                                const SizedBox(height: 20),
                                const Text(
                                  'Tu estilo empieza aquí',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: StyleMateTypography.fontDisplay,
                                    fontFamilyFallback:
                                        StyleMateTypography.fontFamilyFallback,
                                    fontSize: 32,
                                    fontWeight: FontWeight.w600,
                                    height: 1.15,
                                    color: StyleMateColors.oldMoneyText,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _subtitle,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: StyleMateColors.oldMoneyMuted,
                                        height: 1.45,
                                      ),
                                ),
                                if (SupabaseBootstrap
                                    .needsAttention) ...<Widget>[
                                  const SizedBox(height: 16),
                                  const AuthConfigBanner(),
                                ],
                                const SizedBox(height: 22),
                                _buildContent(),
                                const SizedBox(height: 24),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Transición de entrada mínima: desaparece por completo si el sistema pide
  /// movimiento reducido (`MediaQuery.disableAnimations`).
  Widget _motionAware({required bool reduceMotion, required Widget child}) {
    if (reduceMotion) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: StyleMateTheme.motionStandard,
      builder: (context, value, child) =>
          Opacity(opacity: value, alwaysIncludeSemantics: true, child: child),
      child: child,
    );
  }

  /// Estilo local de campos Old Money: borde dorado suave, texto #2C2C2C y
  /// estados de error en rojo. No se tocan los componentes compartidos de
  /// `core/` ni el `ThemeData` global.
  ThemeData _loginTheme(ThemeData base) {
    final edge = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(
        color: StyleMateColors.oldMoneyGold.withValues(alpha: 0.55),
        width: 1,
      ),
    );
    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        bodyLarge: base.textTheme.bodyLarge?.copyWith(
          color: StyleMateColors.oldMoneyText,
        ),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(
          color: StyleMateColors.oldMoneyText,
        ),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        hintStyle: base.textTheme.bodyMedium?.copyWith(
          color: StyleMateColors.oldMoneyMuted,
        ),
        errorStyle: base.textTheme.bodySmall?.copyWith(
          color: StyleMateTheme.error,
          fontWeight: FontWeight.w500,
        ),
        prefixIconColor: StyleMateColors.oldMoneyGold,
        suffixIconColor: _oldMoneyBrown,
        border: edge,
        enabledBorder: edge,
        focusedBorder: edge.copyWith(
          borderSide: const BorderSide(color: _oldMoneyBrown, width: 1.6),
        ),
        errorBorder: edge.copyWith(
          borderSide: BorderSide(
            color: StyleMateTheme.error,
            width: StyleMateTheme.borderWidth,
          ),
        ),
        focusedErrorBorder: edge.copyWith(
          borderSide: BorderSide(
            color: StyleMateTheme.error,
            width: StyleMateTheme.focusWidth,
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    switch (_viewModel.status) {
      case LoginStatus.loading:
        return _buildForm(loading: true);
      case LoginStatus.success:
        return _buildSuccess();
      case LoginStatus.failure:
        return _buildForm(showError: true);
      case LoginStatus.idle:
        return _buildForm();
    }
  }

  Widget _buildForm({bool showError = false, bool loading = false}) {
    final isLoading = loading || _viewModel.isLoading;
    final canSubmit = _viewModel.isFormValid && !isLoading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
          decoration: BoxDecoration(
            color: StyleMateColors.oldMoneyCream,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: StyleMateColors.oldMoneyGold.withValues(alpha: 0.7),
              width: 1,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: StyleMateColors.oldMoneyText.withValues(alpha: 0.04),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (showError) ...<Widget>[
                AuthAlerta(
                  message:
                      _viewModel.errorMessage ??
                      'Correo o contraseña incorrectos.',
                ),
                const SizedBox(height: 16),
              ],
              StyleMateTextField(
                controller: _viewModel.emailController,
                label: 'Correo electrónico',
                hintText: 'Ingresa tu correo',
                errorText: _viewModel.fieldErrors['email'],
                icon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const <String>[AutofillHints.email],
                enabled: !isLoading,
                onChanged: (_) => _onFieldChanged(),
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 14),
              StyleMateTextField(
                controller: _viewModel.passwordController,
                label: 'Contraseña',
                hintText: 'Ingresa tu contraseña',
                errorText: _viewModel.fieldErrors['password'],
                icon: Icons.lock_outline,
                obscureText: _viewModel.isObscurePassword,
                textInputAction: TextInputAction.done,
                autofillHints: const <String>[AutofillHints.password],
                enabled: !isLoading,
                onChanged: (_) => _onFieldChanged(),
                onFieldSubmitted: (_) => _submit(),
                suffixIcon: SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton(
                    icon: Icon(
                      _viewModel.isObscurePassword
                          ? Icons.visibility
                          : Icons.visibility_off,
                      color: _oldMoneyBrown,
                    ),
                    onPressed: isLoading ? null : _togglePasswordVisibility,
                    tooltip: _viewModel.isObscurePassword
                        ? 'Mostrar contraseña'
                        : 'Ocultar contraseña',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              _buildLinkToRecovery(isLoading: isLoading),
              const SizedBox(height: 12),
              StyleMateButton(
                label: 'Iniciar sesión',
                loadingLabel: 'Iniciar sesión',
                semanticLabel: isLoading ? 'Cargando' : 'Iniciar sesión',
                onPressed: _viewModel.isFormValid ? _submit : null,
                enabled: canSubmit,
                isLoading: isLoading,
                expand: true,
                backgroundColor: _oldMoneyBrown,
                foregroundColor: Colors.white,
              ),
              if (isLoading) ...<Widget>[
                const SizedBox(height: 8),
                Semantics(
                  container: true,
                  liveRegion: true,
                  label: 'Cargando',
                  child: const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        _buildLinkToRegister(isLoading: isLoading),
      ],
    );
  }

  Widget _buildLinkToRegister({bool isLoading = false}) {
    final baseStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: StyleMateColors.oldMoneyText,
      fontWeight: FontWeight.w500,
    );

    return Align(
      alignment: Alignment.center,
      child: TextButton(
        onPressed: isLoading ? null : _openRegister,
        style: TextButton.styleFrom(
          foregroundColor: StyleMateColors.oldMoneyText,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        child: Text.rich(
          TextSpan(
            children: <InlineSpan>[
              TextSpan(text: '¿No tienes cuenta? ', style: baseStyle),
              TextSpan(
                text: 'Crear cuenta',
                style: baseStyle?.copyWith(
                  color: StyleMateColors.oldMoneyGold,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          softWrap: true,
        ),
      ),
    );
  }

  /// RF-112: enlace visible desde P03 hacia P09, alineado a la derecha, en
  /// dorado subrayado y con área táctil de 48 dp. La acción es la misma.
  Widget _buildLinkToRecovery({bool isLoading = false}) {
    return Align(
      alignment: Alignment.centerRight,
      child: Semantics(
        button: true,
        enabled: !isLoading,
        label: '¿Olvidaste tu contraseña? Solicitar enlace de recuperación',
        child: TextButton(
          onPressed: isLoading ? null : _openRecovery,
          style: TextButton.styleFrom(
            foregroundColor: StyleMateColors.oldMoneyGold,
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: StyleMateColors.oldMoneyGold,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationColor: StyleMateColors.oldMoneyGold,
            ),
          ),
          child: const ExcludeSemantics(
            child: Text(
              '¿Olvidaste tu contraseña?',
              textAlign: TextAlign.center,
              softWrap: true,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSuccess() {
    // Con `onAuthenticated` el gate ya abrió el shell privado. Este panel se
    // conserva como estado de éxito del prototipo cuando no hay gate (P05).
    return AuthSuccessPanel(
      title: 'Sesión iniciada',
      message: 'Ya puedes continuar con tu armario.',
      actionLabel: 'Volver al formulario',
      onAction: () {
        _viewModel.reset();
        setState(() {});
      },
    );
  }
}

/// Wordmark «StyleMate» en serif: «Style» oscuro y «Mate» dorado.
class _StyleMateWordmark extends StatelessWidget {
  const _StyleMateWordmark();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Text.rich(
        const TextSpan(
          children: <InlineSpan>[
            TextSpan(
              text: 'Style',
              style: TextStyle(color: StyleMateColors.oldMoneyText),
            ),
            TextSpan(
              text: 'Mate',
              style: TextStyle(color: StyleMateColors.oldMoneyGold),
            ),
          ],
        ),
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontFamily: StyleMateTypography.fontDisplay,
          fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
          fontSize: 26,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
          height: 1.15,
        ),
      ),
    );
  }
}
