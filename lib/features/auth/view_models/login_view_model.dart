import 'package:flutter/widgets.dart';
import 'package:stylemate/data/models/auth_models.dart';
import 'package:stylemate/data/repositories/auth_repository.dart';
import 'package:stylemate/data/services/auth_error_messages.dart';
import 'package:stylemate/features/auth/validation/auth_validators.dart';

/// Estados del flujo de inicio de sesión (RF-103).
enum LoginStatus { idle, loading, success, failure }

/// ViewModel del inicio de sesión (MVVM): gestiona visibilidad de contraseña,
/// validación, envío único, carga y mensaje neutro de error.
class LoginViewModel extends ChangeNotifier {
  LoginViewModel({AuthRepository? repository})
    : _repository = repository ?? ApiAuthRepository();

  final AuthRepository _repository;

  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  bool _obscurePassword = true;
  LoginStatus status = LoginStatus.idle;
  String? errorMessage;
  final Map<String, String> fieldErrors = <String, String>{};
  bool _isValid = false;

  bool get isLoading => status == LoginStatus.loading;
  bool get isObscurePassword => _obscurePassword;
  bool get isFormValid => _isValid;

  void togglePasswordVisibility() {
    _obscurePassword = !_obscurePassword;
    notifyListeners();
  }

  /// Valida el formulario de inicio de sesión.
  /// La contraseña se valida con la política de mín. 8 caracteres (RF-102);
  /// las credenciales que no superan el flujo se responden con mensaje neutro (RF-103, CP-03).
  bool validate() {
    final errors = <String, String>{};

    final emailError = AuthValidators.validateEmail(emailController.text);
    if (emailError != null) {
      errors['email'] = emailError;
    }

    final passwordError = AuthValidators.validatePassword(
      passwordController.text,
    );
    if (passwordError != null) {
      errors['password'] = passwordError;
    }

    fieldErrors
      ..clear()
      ..addAll(errors);

    _isValid = errors.isEmpty;
    return _isValid;
  }

  /// Inicia sesión con la API (JWT de Supabase); ante credenciales inválidas
  /// muestra mensaje neutro.
  Future<void> submit() async {
    if (status == LoginStatus.loading) {
      return;
    }
    if (!validate()) {
      return;
    }

    status = LoginStatus.loading;
    errorMessage = null;
    notifyListeners();

    final result = await _repository.login(
      email: AuthValidators.normalizeEmail(emailController.text),
      password: passwordController.text,
    );

    if (result.type == AuthResultType.success) {
      status = LoginStatus.success;
      errorMessage = null;
    } else {
      status = LoginStatus.failure;
      errorMessage = _failureMessage(result);
    }

    notifyListeners();
  }

  /// Mensaje mostrado ante fallo. Se mantiene neutro para credenciales y se
  /// explica cuando el problema real es configuración, red o servicio.
  String _failureMessage(AuthResult result) {
    switch (result.type) {
      case AuthResultType.unavailable:
      case AuthResultType.invalidData:
        return result.errorMessage ?? AuthErrorMessages.generic;
      default:
        return 'Correo o contraseña incorrectos.';
    }
  }

  void reset() {
    emailController.clear();
    passwordController.clear();
    status = LoginStatus.idle;
    errorMessage = null;
    fieldErrors.clear();
    _isValid = false;
    notifyListeners();
  }
}
