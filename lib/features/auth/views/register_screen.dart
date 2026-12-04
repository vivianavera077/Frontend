import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/config/supabase_bootstrap.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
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

/// P02 — Registro de cuenta (RF-101 + RF-102).
///
/// Reconstrucción visual/estructural con la misma identidad de `P03` opción D
/// (`StyleMateScreen`, hero propio, marca agua `StyleMateLogo`, ornamento
/// registration-local y `AuthCard`). `RegisterViewModel`, `AuthRepository`,
/// `AuthValidators`, `RegisterStatus`, `_subtitle`, `_openLogin`, estados
/// éxito/duplicado/configuración y confirmación Supabase no cambian.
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
    return StyleMateScreen(
      maxWidth: 412,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 360;
          final largeText = MediaQuery.textScalerOf(context).scale(1.0) > 1.3;
          final showWatermark = !compact && !largeText;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildHero(
                context,
                compact: compact,
                showWatermark: showWatermark,
              ),
              if (SupabaseBootstrap.needsAttention) ...<Widget>[
                const SizedBox(height: 16),
                const AuthConfigBanner(),
              ],
              SizedBox(height: compact ? 16 : 20),
              _buildContent(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHero(
    BuildContext context, {
    required bool compact,
    required bool showWatermark,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final horizontalPadding = compact ? 16.0 : 20.0;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: DecoratedBox(
        decoration: const BoxDecoration(color: StyleMateTheme.secondary),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: <Widget>[
            Positioned.fill(
              child: ExcludeSemantics(
                child: CustomPaint(
                  painter: const _RegisterOrnamentPainter(),
                  isComplex: false,
                  willChange: false,
                ),
              ),
            ),
            if (showWatermark)
              Positioned(
                right: 8,
                bottom: 8,
                child: ExcludeSemantics(
                  child: Opacity(
                    opacity: 0.055,
                    child: Image.asset(
                      StyleMateLogo.assetPath,
                      width: 112,
                      height: 76,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                      excludeFromSemantics: true,
                      errorBuilder: (context, error, stackTrace) =>
                          const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                compact ? 16 : 20,
                showWatermark ? horizontalPadding + 108 : horizontalPadding,
                showWatermark ? 84 : (compact ? 16 : 20),
              ),
              child: Semantics(
                container: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    StyleMateLogo(width: compact ? 132 : 156),
                    SizedBox(height: compact ? 12 : 16),
                    Text(
                      'Crea tu estilo',
                      textAlign: TextAlign.center,
                      style: textTheme.labelMedium?.copyWith(
                        color: StyleMateTheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Crear cuenta',
                      textAlign: TextAlign.center,
                      style: textTheme.headlineMedium?.copyWith(
                        color: StyleMateTheme.contrast,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _subtitle,
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: StyleMateTheme.muted,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ExcludeSemantics(
                      child: Container(
                        height: 1,
                        margin: const EdgeInsets.symmetric(horizontal: 24),
                        color: StyleMateTheme.cardBorder,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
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
    return AuthCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (showError) ...<Widget>[
            AuthAlerta(
              message:
                  _viewModel.errorMessage ??
                  'No se pudo completar el registro. Inténtalo de nuevo.',
            ),
            const SizedBox(height: 20),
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
          const SizedBox(height: 16),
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
          const SizedBox(height: 16),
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
                  color: StyleMateTheme.primary,
                ),
                onPressed: loading ? null : _togglePasswordVisibility,
                tooltip: _viewModel.isObscurePassword
                    ? 'Mostrar contraseña'
                    : 'Ocultar contraseña',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              ),
            ),
          ),
          const SizedBox(height: 16),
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
                  color: StyleMateTheme.primary,
                ),
                onPressed: loading ? null : _toggleConfirmPasswordVisibility,
                tooltip: _viewModel.isObscureConfirmPassword
                    ? 'Mostrar confirmación'
                    : 'Ocultar confirmación',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _buildConsent(enabled: !loading),
          const SizedBox(height: 16),
          StyleMateButton(
            label: showError ? 'Reintentar' : 'Registrar cuenta',
            onPressed: _viewModel.isFormValid && !loading ? _submit : null,
            isLoading: loading,
            enabled: _viewModel.isFormValid && !loading,
            expand: true,
          ),
          const SizedBox(height: 12),
          _buildLinkToLogin(),
        ],
      ),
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
            borderRadius: BorderRadius.circular(8),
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
                            ? StyleMateTheme.primary
                            : StyleMateTheme.complementary,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: hasError
                              ? StyleMateTheme.primary
                              : (accepted
                                    ? StyleMateTheme.primary
                                    : StyleMateTheme.line),
                          width: 1.5,
                        ),
                      ),
                      child: accepted
                          ? const Icon(
                              Icons.check,
                              size: 16,
                              color: StyleMateTheme.complementary,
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
                          color: StyleMateTheme.contrast,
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
              color: hasError ? StyleMateTheme.contrast : StyleMateTheme.muted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLinkToLogin() {
    return Align(
      alignment: Alignment.center,
      child: TextButton(
        onPressed: _openLogin,
        style: TextButton.styleFrom(
          foregroundColor: StyleMateTheme.primaryDark,
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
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
    return AuthCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'Crear cuenta',
            style: TextStyle(
              fontSize: 28,
              height: 1.15,
              fontWeight: FontWeight.w600,
              color: StyleMateTheme.contrast,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 16),
          AuthAlerta(
            message:
                _viewModel.duplicateMessage ?? 'Ese correo ya está registrado.',
          ),
          const SizedBox(height: 20),
          StyleMateButton(
            label: 'Iniciar sesión',
            onPressed: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              } else {
                _openLogin();
              }
            },
          ),
        ],
      ),
    );
  }
}

/// Ornamento lavanda/morado propio de registro; no se comparte con login.
/// Mismos parámetros de dibujo que `_LoginOrnamentPainter` (alfa 0.12/0.055),
/// `ExcludeSemantics`, sin contenido informativo. Registration-local.
class _RegisterOrnamentPainter extends CustomPainter {
  const _RegisterOrnamentPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }

    final linePaint = Paint()
      ..color = StyleMateTheme.primary.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    final fillPaint = Paint()
      ..color = StyleMateTheme.primary.withValues(alpha: 0.055)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.drawArc(
      Rect.fromLTWH(
        -size.width * 0.18,
        -size.height * 0.24,
        size.width * 0.58,
        size.height * 0.66,
      ),
      0.25,
      2.7,
      false,
      linePaint,
    );
    canvas.drawArc(
      Rect.fromLTWH(
        size.width * 0.74,
        size.height * 0.58,
        size.width * 0.38,
        size.height * 0.46,
      ),
      3.2,
      2.5,
      false,
      linePaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.05, size.height * 0.76),
      Offset(size.width * 0.22, size.height * 0.76),
      linePaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.91, size.height * 0.14),
      3,
      fillPaint,
    );

    final ornament = Path()
      ..moveTo(size.width * 0.83, size.height * 0.79)
      ..lineTo(size.width * 0.86, size.height * 0.74)
      ..lineTo(size.width * 0.89, size.height * 0.79)
      ..lineTo(size.width * 0.86, size.height * 0.84)
      ..close();
    canvas.drawPath(ornament, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _RegisterOrnamentPainter oldDelegate) => false;
}
