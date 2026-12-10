import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/config/supabase_bootstrap.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/core/widgets/stylemate_screen.dart';
import 'package:stylemate/data/repositories/auth_repository.dart';
import 'package:stylemate/features/auth/view_models/register_view_model.dart';
import 'package:stylemate/features/auth/views/login_screen.dart';
import 'package:stylemate/features/auth/widgets/auth_alerta.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_card.dart';
import 'package:stylemate/features/auth/widgets/auth_config_banner.dart';
import 'package:stylemate/features/auth/widgets/auth_success_panel.dart';
import 'package:stylemate/features/auth/widgets/auth_text_field.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';

/// Marrón Old Money del botón principal; solo presentación local.
const Color _oldMoneyBrown = Color(0xFF3E2723);

/// P02 — Registro de cuenta (RF-101 + RF-102).
///
/// Rediseño Old Money (TASK-181): fondo crema, marco dorado, monograma con
/// wordmark, tarjeta crema con borde dorado y botón marrón. `RegisterViewModel`,
/// `AuthRepository`, `AuthValidators`, `RegisterStatus`, `_subtitle`,
/// `_openLogin`, la confirmación y los estados reales no cambian.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, this.repository});

  /// Repositorio inyectable para pruebas; por defecto usa la API real.
  final AuthRepository? repository;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  late final RegisterViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = RegisterViewModel(repository: widget.repository);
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
    if (_viewModel.isLoading) {
      return;
    }
    await _viewModel.submit();
    if (mounted) {
      setState(() {});
    }
  }

  void _togglePasswordVisibility() {
    _viewModel.togglePasswordVisibility();
    setState(() {});
  }

  void _toggleConfirmPasswordVisibility() {
    _viewModel.toggleConfirmPasswordVisibility();
    setState(() {});
  }

  void _toggleTerms() {
    _viewModel.setTermsAccepted(!_viewModel.termsAccepted);
    setState(() {});
  }

  void _openLogin() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (context) => const LoginScreen()),
    );
  }

  String get _subtitle {
    switch (_viewModel.status) {
      case RegisterStatus.loading:
        return 'Estamos creando tu cuenta.';
      case RegisterStatus.failure:
        return 'No pudimos crear la cuenta. Revisa los datos o intenta de nuevo.';
      case RegisterStatus.duplicate:
        return 'Ese correo ya está registrado.';
      case RegisterStatus.success:
        return 'Tu cuenta está lista.';
      case RegisterStatus.idle:
        return 'Regístrate para guardar tus prendas y recibir recomendaciones '
            'a tu medida.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return Scaffold(
      // Fondo crema Old Money; el lienzo interior es transparente.
      backgroundColor: StyleMateColors.oldMoneyBackground,
      resizeToAvoidBottomInset: true,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          // Marco fino dorado alrededor de la página.
          Positioned.fill(
            child: IgnorePointer(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: StyleMateColors.oldMoneyGold.withValues(
                        alpha: 0.55,
                      ),
                      width: 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 360;
                final largeText =
                    MediaQuery.textScalerOf(context).scale(1.0) > 1.3;
                final showOrnaments = !compact && !largeText;
                final horizontal = compact ? 20.0 : 24.0;

                return Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    if (showOrnaments)
                      Positioned(
                        right: 20,
                        bottom: 24,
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
                    Positioned.fill(
                      child: StyleMateScreen(
                        backgroundColor: Colors.transparent,
                        maxWidth: 412,
                        padding: EdgeInsets.fromLTRB(
                          horizontal,
                          compact ? 20 : 26,
                          horizontal,
                          32,
                        ),
                        child: _motionAware(
                          reduceMotion: reduceMotion,
                          child: Theme(
                            data: _registerTheme(Theme.of(context)),
                            child: Semantics(
                              container: true,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  const SizedBox(height: 4),
                                  const Center(child: StyleMateLogo(width: 96)),
                                  const SizedBox(height: 10),
                                  const _StyleMateWordmark(),
                                  const SizedBox(height: 20),
                                  Text(
                                    'CREA TU ESTILO',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: StyleMateColors.oldMoneyGold,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 2.4,
                                          height: 1.4,
                                        ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Crear cuenta',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily:
                                          StyleMateTypography.fontDisplay,
                                      fontFamilyFallback: StyleMateTypography
                                          .fontFamilyFallback,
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
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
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
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Igual que en el login aprobado: desaparece con movimiento reducido.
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
  ThemeData _registerTheme(ThemeData base) {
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
      case RegisterStatus.loading:
        return _buildForm(loading: true);
      case RegisterStatus.success:
        return _buildSuccess();
      case RegisterStatus.failure:
        return _buildForm(showError: true);
      case RegisterStatus.duplicate:
        return _buildDuplicate();
      case RegisterStatus.idle:
        return _buildForm();
    }
  }

  Widget _buildForm({bool showError = false, bool loading = false}) {
    final fieldErrors = _viewModel.fieldErrors;
    final label = showError ? 'Reintentar' : 'Registrar cuenta';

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
                      'No se pudo completar el registro. Inténtalo de nuevo.',
                ),
                const SizedBox(height: 16),
              ],
              StyleMateTextField(
                controller: _viewModel.nameController,
                label: 'Nombre',
                hintText: 'Tu nombre',
                errorText: loading ? null : fieldErrors['name'],
                icon: Icons.person_outline,
                optional: true,
                helpText:
                    'Lo usamos para personalizar recomendaciones. '
                    'Puedes omitirlo.',
                enabled: !loading,
                textInputAction: TextInputAction.next,
                autofillHints: const <String>[AutofillHints.name],
                onChanged: (_) => _onFieldChanged(),
              ),
              const SizedBox(height: 14),
              StyleMateTextField(
                controller: _viewModel.emailController,
                label: 'Correo electrónico',
                hintText: 'tu@correo.com',
                errorText: loading ? null : fieldErrors['email'],
                icon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
                helpText: 'Lo usamos para enviarte el correo de verificación.',
                enabled: !loading,
                textInputAction: TextInputAction.next,
                autofillHints: const <String>[AutofillHints.email],
                onChanged: (_) => _onFieldChanged(),
              ),
              const SizedBox(height: 14),
              StyleMateTextField(
                controller: _viewModel.passwordController,
                label: 'Contraseña',
                hintText: 'Mínimo 8 caracteres',
                errorText: loading ? null : fieldErrors['password'],
                icon: Icons.lock_outline,
                helpText: 'Mínimo 8 caracteres. No la compartas con nadie.',
                obscureText: _viewModel.isObscurePassword,
                enabled: !loading,
                textInputAction: TextInputAction.next,
                autofillHints: const <String>[AutofillHints.newPassword],
                onChanged: (_) => _onFieldChanged(),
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
                    onPressed: loading ? null : _togglePasswordVisibility,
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
              const SizedBox(height: 14),
              StyleMateTextField(
                controller: _viewModel.confirmPasswordController,
                label: 'Confirmar contraseña',
                hintText: 'Repite la contraseña',
                errorText: loading ? null : fieldErrors['confirmPassword'],
                icon: Icons.lock_outline,
                helpText: 'Repite la contraseña para confirmarla.',
                obscureText: _viewModel.isObscureConfirmPassword,
                enabled: !loading,
                textInputAction: TextInputAction.done,
                autofillHints: const <String>[AutofillHints.newPassword],
                onChanged: (_) => _onFieldChanged(),
                onFieldSubmitted: (_) => _submit(),
                suffixIcon: SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton(
                    icon: Icon(
                      _viewModel.isObscureConfirmPassword
                          ? Icons.visibility
                          : Icons.visibility_off,
                      color: _oldMoneyBrown,
                    ),
                    onPressed: loading
                        ? null
                        : _toggleConfirmPasswordVisibility,
                    tooltip: _viewModel.isObscureConfirmPassword
                        ? 'Mostrar confirmación'
                        : 'Ocultar confirmación',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              AuthCard(
                error: (fieldErrors['terms'] ?? '').isNotEmpty,
                child: _buildConsent(enabled: !loading),
              ),
              const SizedBox(height: 16),
              StyleMateButton(
                label: label,
                loadingLabel: label,
                semanticLabel: loading ? 'Cargando' : label,
                onPressed: _viewModel.isFormValid && !loading ? _submit : null,
                enabled: _viewModel.isFormValid && !loading,
                isLoading: loading,
                expand: true,
                backgroundColor: _oldMoneyBrown,
                foregroundColor: Colors.white,
              ),
              if (loading) ...<Widget>[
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
        _buildLinkToLogin(loading: loading),
      ],
    );
  }

  /// Consentimiento explícito, nunca premarcado (decisión D-02 de Fase 2).
  Widget _buildConsent({required bool enabled}) {
    final error = _viewModel.fieldErrors['terms'];
    final hasError = error != null && error.isNotEmpty;
    final accepted = _viewModel.termsAccepted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          checked: accepted,
          label: 'Acepto los Términos de Uso y la Política de Privacidad.',
          child: InkWell(
            onTap: enabled ? _toggleTerms : null,
            borderRadius: BorderRadius.circular(6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: accepted
                            ? StyleMateColors.oldMoneyGold
                            : StyleMateColors.oldMoneyCream,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: hasError
                              ? StyleMateTheme.error
                              : StyleMateColors.oldMoneyGold,
                          width: 1.5,
                        ),
                      ),
                      child: accepted
                          ? const Icon(
                              Icons.check,
                              size: 16,
                              color: StyleMateColors.oldMoneyCream,
                            )
                          : null,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Acepto los Términos de Uso y la Política de Privacidad.',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: StyleMateColors.oldMoneyText,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6, left: 34),
          child: Text(
            hasError ? error : 'La aceptación es obligatoria.',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: hasError
                  ? StyleMateTheme.error
                  : StyleMateColors.oldMoneyMuted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLinkToLogin({bool loading = false}) {
    return Align(
      alignment: Alignment.center,
      child: TextButton(
        onPressed: loading ? null : _openLogin,
        style: TextButton.styleFrom(
          foregroundColor: _oldMoneyBrown,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          textStyle: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: _oldMoneyBrown, fontWeight: FontWeight.w600),
        ),
        child: const Text(
          '¿Ya tienes cuenta? Inicia sesión',
          textAlign: TextAlign.center,
          softWrap: true,
        ),
      ),
    );
  }

  Widget _buildSuccess() {
    return AuthSuccessPanel(
      title: 'Cuenta creada',
      message: _viewModel.successMessage ?? '',
      actionLabel: 'Ir al inicio de sesión',
      onAction: () {
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        } else {
          _openLogin();
        }
      },
    );
  }

  Widget _buildDuplicate() {
    void toLogin() {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      } else {
        _openLogin();
      }
    }

    return AuthCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AuthAlerta(
            message:
                _viewModel.duplicateMessage ?? 'Ese correo ya está registrado.',
          ),
          const SizedBox(height: 16),
          StyleMateButton(
            label: 'Iniciar sesión',
            semanticLabel: 'Iniciar sesión',
            onPressed: toLogin,
            expand: true,
            backgroundColor: _oldMoneyBrown,
            foregroundColor: Colors.white,
          ),
        ],
      ),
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
