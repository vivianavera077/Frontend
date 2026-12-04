import 'package:flutter/widgets.dart';
import 'package:stylemate/data/services/supabase_auth_gateway.dart';
import 'package:stylemate/features/auth/validation/auth_validators.dart';

/// Estados del flujo de recuperación de contraseña (RF-112, TASK-006).
///
/// P09 usa `idle`/`sending`/`sent`/`error`; P10 usa `idle`/`invalidLink`/
/// `updating`/`success`/`error`. Un mismo estado `error` se interpreta según la
/// pantalla que lo muestra, sin mezclar sus mensajes.
enum RecoveryStatus {
  idle,
  sending,
  sent,
  invalidLink,
  updating,
  success,
  error,
}

/// ViewModel de recuperación (MVVM): validación local, envío único, sesión
/// temporal y mensajes neutrales. La contraseña nunca se registra ni se envía
/// a otra parte que no sea el SDK de Supabase Auth.
class RecoveryViewModel extends ChangeNotifier {
  RecoveryViewModel({
    SupabaseAuthGateway? gateway,
    VoidCallback? onCompleted,
    bool linkValid = true,
  }) : _gateway = gateway ?? SupabaseSdkAuthGateway(),
       // ignore: prefer_initializing_formals
       _onCompleted = onCompleted,
       _status = linkValid ? RecoveryStatus.idle : RecoveryStatus.invalidLink,
       _errorMessage = linkValid ? null : invalidLinkMessage;

  final SupabaseAuthGateway _gateway;
  final VoidCallback? _onCompleted;

  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPasswordController =
      TextEditingController();

  RecoveryStatus _status;
  RecoveryStatus get status => _status;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  final Map<String, String> fieldErrors = <String, String>{};

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  bool get isSending => _status == RecoveryStatus.sending;
  bool get isUpdating => _status == RecoveryStatus.updating;
  bool get isBusy => isSending || isUpdating;
  bool get isObscurePassword => _obscurePassword;
  bool get isObscureConfirmPassword => _obscureConfirmPassword;

  String get normalizedEmail =>
      AuthValidators.normalizeEmail(emailController.text);

  /// Confirmación neutral (D-02): idéntica exista o no la cuenta.
  String get sentMessage =>
      'Si existe una cuenta con $normalizedEmail, te enviamos un enlace '
      'para restablecer la contraseña.';

  static const String sendErrorMessage =
      'No pudimos enviar el enlace en este momento. Espera unos minutos y '
      'vuelve a intentarlo.';
  static const String limitNote =
      'Por seguridad, el envío tiene un límite por hora.';
  static const String updateErrorMessage =
      'No pudimos guardar la contraseña. Comprueba tu conexión e inténtalo '
      'de nuevo.';
  static const String invalidLinkMessage =
      'Este enlace caducó o ya se usó. Solicita otro para crear una '
      'contraseña nueva.';

  void togglePasswordVisibility() {
    _obscurePassword = !_obscurePassword;
    notifyListeners();
  }

  void toggleConfirmPasswordVisibility() {
    _obscureConfirmPassword = !_obscureConfirmPassword;
    notifyListeners();
  }

  /// Valida el correo sin enviar nada; conserva lo escrito ante un error.
  bool validateEmail() {
    final error = AuthValidators.validateEmail(emailController.text);
    if (error == null) {
      fieldErrors.remove('email');
    } else {
      fieldErrors['email'] = error;
    }
    return error == null;
  }

  /// Valida longitud mínima y confirmación exacta reutilizando RF-102.
  bool validateNewPassword() {
    final errors = <String, String>{};
    final passwordError = AuthValidators.validatePassword(
      passwordController.text,
    );
    if (passwordError != null) {
      errors['password'] = passwordError;
    }
    final confirmError = AuthValidators.validateConfirmPassword(
      passwordController.text,
      confirmPasswordController.text,
    );
    if (confirmError != null) {
      errors['confirmPassword'] = confirmError;
    }
    fieldErrors
      ..clear()
      ..addAll(errors);
    return errors.isEmpty;
  }

  /// P09 — solicita el enlace. El botón se bloquea durante el envío y el
  /// mensaje es neutral incluso si el servicio falla.
  Future<void> requestLink() async {
    if (_status == RecoveryStatus.sending) {
      return;
    }
    if (!validateEmail()) {
      _status = RecoveryStatus.idle;
      notifyListeners();
      return;
    }

    _status = RecoveryStatus.sending;
    _errorMessage = null;
    notifyListeners();

    try {
      await _gateway.sendPasswordReset(normalizedEmail);
      _status = RecoveryStatus.sent;
    } on AuthGatewayException {
      _status = RecoveryStatus.error;
      _errorMessage = sendErrorMessage;
    }
    notifyListeners();
  }

  /// P10 — guarda la contraseña con la sesión temporal, la cierra y avisa al
  /// gate para volver a login. Nunca reintenta automáticamente.
  Future<void> submitNewPassword() async {
    if (_status == RecoveryStatus.updating ||
        _status == RecoveryStatus.invalidLink) {
      return;
    }
    if (!validateNewPassword()) {
      if (_status != RecoveryStatus.idle) {
        _status = RecoveryStatus.idle;
      }
      notifyListeners();
      return;
    }

    _status = RecoveryStatus.updating;
    _errorMessage = null;
    notifyListeners();

    try {
      await _gateway.updatePassword(passwordController.text);
      await _gateway.signOut();
      _status = RecoveryStatus.success;
      _clearSecrets();
      _onCompleted?.call();
    } on AuthGatewayException catch (error) {
      if (_isInvalidLinkError(error)) {
        _status = RecoveryStatus.invalidLink;
        _errorMessage = invalidLinkMessage;
      } else {
        _status = RecoveryStatus.error;
        _errorMessage = updateErrorMessage;
      }
      _clearSecrets();
    }
    notifyListeners();
  }

  /// Marca el enlace como no disponible cuando el callback del deep link no
  /// entregó una sesión de recuperación. El SDK ya canjeó el enlace: aquí
  /// no se parsean tokens ni se lee la URL.
  void markLinkInvalid() {
    _status = RecoveryStatus.invalidLink;
    _errorMessage = invalidLinkMessage;
    _clearSecrets();
    notifyListeners();
  }

  /// «Solicitar otro enlace» desde el estado de éxito de P09.
  void prepareNewRequest() {
    _status = RecoveryStatus.idle;
    _errorMessage = null;
    fieldErrors.clear();
    notifyListeners();
  }

  bool _isInvalidLinkError(AuthGatewayException error) {
    final code = error.normalizedCode;
    return code == 'otp_expired' ||
        code == 'access_denied' ||
        code == 'invalid_token' ||
        code == 'bad_jwt' ||
        code == 'otp_disabled' ||
        error.statusCode == '403';
  }

  void _clearSecrets() {
    passwordController.clear();
    confirmPasswordController.clear();
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }
}
