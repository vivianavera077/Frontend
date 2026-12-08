import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/config/supabase_bootstrap.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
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
/// Pantalla hermana de `LoginScreen` (TASK-100): mismo lienzo artístico,
/// filigrana, línea de moda, tokens y ritmo. `RegisterViewModel`,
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
      // TASK-147: mismo fondo editorial claro que el inicio de sesión. Sin
      // este Scaffold, el lienzo (translúcido) dejaba ver el negro de la
      // ventana detrás de la pantalla de registro.
      backgroundColor: StyleMateColors.surfaceEditorial,
      resizeToAvoidBottomInset: true,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned.fill(
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: const _RegisterBackdropPainter(),
                  isComplex: false,
                  willChange: false,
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
                      Positioned.fill(
                        child: ExcludeSemantics(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: const _RegisterFashionLineArtPainter(),
                              isComplex: false,
                              willChange: false,
                            ),
                          ),
                        ),
                      ),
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
                    Positioned.fill(
                      child: StyleMateScreen(
                        backgroundColor: Colors.transparent,
                        maxWidth: 412,
                        padding: EdgeInsets.fromLTRB(
                          horizontal,
                          compact ? 24 : 32,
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
                                  const SizedBox(height: 8),
                                  const StyleMateLogo(width: 124),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Crea tu estilo',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: StyleMateTheme.primary,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 0.6,
                                          height: 1.4,
                                        ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Crear cuenta',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(
                                          color: StyleMateTheme.contrast,
                                          fontWeight: FontWeight.w600,
                                          height: 1.3,
                                          letterSpacing: 0.2,
                                        ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    _subtitle,
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: StyleMateTheme.muted,
                                          height: 1.45,
                                        ),
                                  ),
                                  if (SupabaseBootstrap
                                      .needsAttention) ...<Widget>[
                                    const SizedBox(height: 16),
                                    const AuthConfigBanner(),
                                  ],
                                  const SizedBox(height: 28),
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

  /// Mismo estilo local de campos que el login aprobado; no se tocan los
  /// componentes compartidos de `core/` ni el `ThemeData` global.
  ThemeData _registerTheme(ThemeData base) {
    final edge = OutlineInputBorder(
      borderRadius: BorderRadius.circular(StyleMateTheme.radiusL14),
      borderSide: BorderSide(
        color: StyleMateTheme.cardBorder,
        width: StyleMateTheme.borderWidth,
      ),
    );
    return base.copyWith(
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        hintStyle: base.textTheme.bodyMedium?.copyWith(
          color: StyleMateColors.textTertiary,
        ),
        errorStyle: base.textTheme.bodySmall?.copyWith(
          color: StyleMateTheme.error,
          fontWeight: FontWeight.w500,
        ),
        prefixIconColor: StyleMateTheme.primary.withValues(alpha: 0.72),
        suffixIconColor: StyleMateTheme.primary,
        border: edge,
        enabledBorder: edge,
        focusedBorder: edge.copyWith(
          borderSide: BorderSide(
            color: StyleMateTheme.contrast,
            width: StyleMateTheme.focusWidth,
          ),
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
        const SizedBox(height: 12),
        // Superficie pequeña y puntual para el consentimiento legal; el
        // formulario vive directamente sobre el lienzo, sin tarjeta gigante.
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
          backgroundColor: StyleMateColors.smDeepPurple,
          foregroundColor: StyleMateColors.smWhite,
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
        const SizedBox(height: 10),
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

  Widget _buildLinkToLogin({bool loading = false}) {
    return Align(
      alignment: Alignment.center,
      child: TextButton(
        onPressed: loading ? null : _openLogin,
        style: TextButton.styleFrom(
          foregroundColor: StyleMateTheme.primary,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: StyleMateTheme.primary,
            fontWeight: FontWeight.w500,
          ),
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
            backgroundColor: StyleMateColors.smDeepPurple,
            foregroundColor: StyleMateColors.smWhite,
          ),
        ],
      ),
    );
  }
}

/// Lienzo idéntico al del login aprobado: transición orgánica
/// rosa/lavanda/blanco cálido, curvas suaves y una mancha difusa.
class _RegisterBackdropPainter extends CustomPainter {
  const _RegisterBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final width = size.width;
    final height = size.height;
    final Rect rect = Offset.zero & size;

    final wash = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          StyleMateColors.smLavender.withValues(alpha: 0.60),
          StyleMateColors.surfaceEditorial.withValues(alpha: 0.0),
          StyleMateColors.smPink.withValues(alpha: 0.13),
        ],
        stops: const <double>[0, 0.52, 1],
      ).createShader(rect);
    canvas.drawRect(rect, wash);

    final glow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.85, -0.75),
        radius: 0.9,
        colors: <Color>[
          StyleMateColors.smPink.withValues(alpha: 0.15),
          StyleMateColors.smPink.withValues(alpha: 0.0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, glow);

    final soft = Paint()
      ..color = StyleMateColors.smPrimary.withValues(alpha: 0.045)
      ..style = PaintingStyle.fill
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(width * 0.86, height * 0.86),
        width: width * 0.7,
        height: height * 0.22,
      ),
      soft,
    );

    final curve = Paint()
      ..color = StyleMateColors.smPrimary.withValues(alpha: 0.09)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    canvas.drawPath(
      Path()
        ..moveTo(-width * 0.05, height * 0.24)
        ..cubicTo(
          width * 0.24,
          height * 0.05,
          width * 0.52,
          height * 0.34,
          width * 1.05,
          height * 0.12,
        ),
      curve,
    );
    canvas.drawPath(
      Path()
        ..moveTo(-width * 0.08, height * 0.86)
        ..cubicTo(
          width * 0.30,
          height * 0.72,
          width * 0.58,
          height * 0.98,
          width * 1.08,
          height * 0.78,
        ),
      curve,
    );

    final corner = Paint()
      ..color = StyleMateColors.smLavender.withValues(alpha: 0.2)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(
      Path()
        ..moveTo(0, height)
        ..lineTo(0, height * 0.90)
        ..quadraticBezierTo(width * 0.30, height * 0.86, width * 0.44, height)
        ..close(),
      corner,
    );
  }

  @override
  bool shouldRepaint(covariant _RegisterBackdropPainter oldDelegate) => false;
}

/// Misma línea de moda del login aprobado: percha, bolso, aretes y cinta.
class _RegisterFashionLineArtPainter extends CustomPainter {
  const _RegisterFashionLineArtPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final width = size.width;
    final height = size.height;

    final ink = Paint()
      ..color = StyleMateColors.smDeepPurple.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final faint = Paint()
      ..color = StyleMateColors.smPrimary.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    final dot = Paint()
      ..color = StyleMateColors.smPink.withValues(alpha: 0.24)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.drawPath(
      Path()
        ..moveTo(width * 0.78, height * 0.08)
        ..cubicTo(
          width * 0.80,
          height * 0.045,
          width * 0.84,
          height * 0.045,
          width * 0.86,
          height * 0.08,
        )
        ..moveTo(width * 0.82, height * 0.075)
        ..lineTo(width * 0.70, height * 0.15)
        ..lineTo(width * 0.94, height * 0.15)
        ..close(),
      ink,
    );

    canvas.drawPath(
      Path()
        ..moveTo(width * 0.10, height * 0.84)
        ..lineTo(width * 0.24, height * 0.84)
        ..quadraticBezierTo(
          width * 0.25,
          height * 0.90,
          width * 0.22,
          height * 0.90,
        )
        ..lineTo(width * 0.12, height * 0.90)
        ..quadraticBezierTo(
          width * 0.09,
          height * 0.90,
          width * 0.10,
          height * 0.84,
        )
        ..moveTo(width * 0.135, height * 0.84)
        ..quadraticBezierTo(
          width * 0.14,
          height * 0.78,
          width * 0.17,
          height * 0.78,
        )
        ..quadraticBezierTo(
          width * 0.20,
          height * 0.78,
          width * 0.205,
          height * 0.84,
        ),
      ink,
    );

    canvas.drawCircle(Offset(width * 0.90, height * 0.30), 3.5, dot);
    canvas.drawCircle(Offset(width * 0.93, height * 0.34), 2, dot);
    canvas.drawLine(
      Offset(width * 0.06, height * 0.36),
      Offset(width * 0.14, height * 0.36),
      faint,
    );
    canvas.drawLine(
      Offset(width * 0.06, height * 0.39),
      Offset(width * 0.11, height * 0.39),
      faint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(width * 0.62, height * 0.62)
        ..cubicTo(
          width * 0.74,
          height * 0.56,
          width * 0.80,
          height * 0.68,
          width * 0.96,
          height * 0.60,
        ),
      faint,
    );
  }

  @override
  bool shouldRepaint(covariant _RegisterFashionLineArtPainter oldDelegate) =>
      false;
}
