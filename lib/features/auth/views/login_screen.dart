import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/config/supabase_bootstrap.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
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

/// P03 — Inicio de sesión (RF-103).
///
/// Reconstrucción visual TASK-098: un solo lienzo editorial continuo, sin
/// «hero» lavanda ni tarjeta blanca. `LoginViewModel`, `AuthRepository`,
/// `AuthValidators`, las acciones y la navegación permanecen intactos.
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
      backgroundColor: StyleMateColors.surfaceEditorial,
      resizeToAvoidBottomInset: true,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 360;
          final largeText = MediaQuery.textScalerOf(context).scale(1.0) > 1.3;
          // La filigrana y la línea de moda solo aparecen con espacio y sin
          // escalado grande: en 320 dp o con fuente ampliada no estorban.
          final showOrnaments = !compact && !largeText;
          final horizontal = compact ? 20.0 : 24.0;

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Positioned.fill(
                child: ExcludeSemantics(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: const _LoginBackdropPainter(),
                      isComplex: false,
                      willChange: false,
                    ),
                  ),
                ),
              ),
              if (showOrnaments)
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: const _FashionLineArtPainter(),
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
                                const StyleMateLogo(width: 124),
                                const SizedBox(height: 24),
                                Text(
                                  'Tu estilo empieza aquí',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.titleLarge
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
                                  style: Theme.of(context).textTheme.bodyMedium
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

  /// Estilo local del subárbol de login. No se toca `StyleMateField` ni el
  /// `ThemeData` global: solo se suavizan borde, foco, hint y error.
  ThemeData _loginTheme(ThemeData base) {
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
        if (showError) ...<Widget>[
          AuthAlerta(
            message:
                _viewModel.errorMessage ?? 'Correo o contraseña incorrectos.',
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
                color: StyleMateTheme.primary,
              ),
              onPressed: isLoading ? null : _togglePasswordVisibility,
              tooltip: _viewModel.isObscurePassword
                  ? 'Mostrar contraseña'
                  : 'Ocultar contraseña',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _buildLinkToRecovery(isLoading: isLoading),
        const SizedBox(height: 16),
        StyleMateButton(
          label: 'Iniciar sesión',
          loadingLabel: 'Iniciar sesión',
          semanticLabel: isLoading ? 'Cargando' : 'Iniciar sesión',
          onPressed: _viewModel.isFormValid ? _submit : null,
          enabled: canSubmit,
          isLoading: isLoading,
          expand: true,
          backgroundColor: StyleMateColors.smDeepPurple,
          foregroundColor: StyleMateColors.smWhite,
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
        const SizedBox(height: 10),
        _buildLinkToRegister(isLoading: isLoading),
      ],
    );
  }

  Widget _buildLinkToRegister({bool isLoading = false}) {
    return Align(
      alignment: Alignment.center,
      child: TextButton(
        onPressed: isLoading ? null : _openRegister,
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
          '¿No tienes cuenta? Crear cuenta',
          textAlign: TextAlign.center,
          softWrap: true,
        ),
      ),
    );
  }

  /// RF-112: enlace visible desde P03 hacia P09. Etiqueta y semántica actuales,
  /// ahora como enlace secundario discreto y con área táctil de 48 dp.
  Widget _buildLinkToRecovery({bool isLoading = false}) {
    return Semantics(
      button: true,
      enabled: !isLoading,
      label: '¿Olvidaste tu contraseña? Solicitar enlace de recuperación',
      child: TextButton(
        onPressed: isLoading ? null : _openRecovery,
        style: TextButton.styleFrom(
          foregroundColor: StyleMateTheme.primary,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: StyleMateTheme.primary,
            fontWeight: FontWeight.w500,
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

/// Lienzo continuo: transición orgánica rosa/lavanda/blanco cálido, curvas
/// suaves y una única mancha difusa. Sin paneles ni rectángulos decorativos.
class _LoginBackdropPainter extends CustomPainter {
  const _LoginBackdropPainter();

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
  bool shouldRepaint(covariant _LoginBackdropPainter oldDelegate) => false;
}

/// Ornamento original de moda en trazo de línea: percha, bolso, aretes y una
/// cinta editorial. Vive en los márgenes, no informa y no recibe foco.
class _FashionLineArtPainter extends CustomPainter {
  const _FashionLineArtPainter();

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

    // Percha, margen superior derecho.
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

    // Bolso de línea, margen inferior izquierdo.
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

    // Aretes y ritmo editorial en los márgenes.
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
  bool shouldRepaint(covariant _FashionLineArtPainter oldDelegate) => false;
}
