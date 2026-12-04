import 'package:flutter/widgets.dart';
import 'package:stylemate/data/models/auth_models.dart';
import 'package:stylemate/data/repositories/auth_repository.dart';
import 'package:stylemate/data/services/auth_error_messages.dart';
import 'package:stylemate/features/auth/validation/auth_validators.dart';

/// Estados del flujo de registro (RF-101 + RF-102).
enum RegisterStatus { idle, loading, success, failure, duplicate }

/// ViewModel del registro (MVVM): gestiona el formulario, validación en vivo,
/// envío único, preservación de entradas y estados del flujo.
class RegisterViewModel extends ChangeNotifier {
  RegisterViewModel({AuthRepository? repository})
    : _repository = repository ?? ApiAuthRepository();

  final AuthRepository _repository;

  final TextEditingController nameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPasswordController =
      TextEditingController();

  bool termsAccepted = false;

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  RegisterStatus status = RegisterStatus.idle;
  final Map<String, String> fieldErrors = <String, String>{};
  bool _isValid = false;
  String? successMessage;
  String? duplicateMessage;
  String? errorMessage;

  bool get isLoading => status == RegisterStatus.loading;
  bool get isFormValid => _isValid;
  bool get isObscurePassword => _obscurePassword;
  bool get isObscureConfirmPassword => _obscureConfirmPassword;

  void togglePasswordVisibility() {
    _obscurePassword = !_obscurePassword;
    notifyListeners();
  }

  void toggleConfirmPasswordVisibility() {
    _obscureConfirmPassword = !_obscureConfirmPassword;
    notifyListeners();
  }

  void setTermsAccepted(bool accepted) {
    termsAccepted = accepted;
    validate();
    notifyListeners();
  }

  bool _hasText(String value) {
    return value.trim().isNotEmpty;
  }

  /// Ejecuta la validación completa; rellena los errores por campo.
  /// Devuelve `true` solo si el formulario es válido.
  bool validate() {
    final errors = <String, String>{};

    final nameError = AuthValidators.validateName(nameController.text);
    if (nameError != null) {
      errors['name'] = nameError;
    }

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

    final confirmError = AuthValidators.validateConfirmPassword(
      passwordController.text,
      confirmPasswordController.text,
    );
    if (confirmError != null) {
      errors['confirmPassword'] = confirmError;
    }

    final termsError = AuthValidators.validateTermsAccepted(termsAccepted);
    if (termsError != null) {
      errors['terms'] = termsError;
    }

    fieldErrors
      ..clear()
      ..addAll(errors);

    _isValid = errors.isEmpty && termsAccepted;
    return _isValid;
  }

  /// Envía el registro solo con datos válidos (RF-102: sin petición inválida).
  /// Evita doble envío y conserva las entradas ante fallos (RF-101).
  Future<void> submit() async {
    if (status == RegisterStatus.loading) {
      return;
    }
    if (!validate()) {
      return;
    }

    status = RegisterStatus.loading;
    errorMessage = null;
    notifyListeners();

    final result = await _repository.register(
      payload: RegistrationPayload(
        name: _hasText(nameController.text) ? nameController.text.trim() : null,
        email: AuthValidators.normalizeEmail(emailController.text),
        password: passwordController.text,
        termsAccepted: termsAccepted,
      ),
    );

    switch (result.type) {
      case AuthResultType.success:
        status = RegisterStatus.success;
        successMessage =
            'Tu cuenta está creada. Ya puedes iniciar sesión con '
            '${result.email}.';
        break;
      case AuthResultType.pendingVerification:
        status = RegisterStatus.success;
        successMessage =
            'Enviamos un correo de verificación a ${result.email}. '
            'Sigue el enlace para activar tu cuenta.';
        break;
      case AuthResultType.duplicate:
        status = RegisterStatus.duplicate;
        duplicateMessage =
            'Ese correo ya está registrado. Inicia sesión o restablece tu '
            'contraseña.';
        break;
      case AuthResultType.unavailable:
      case AuthResultType.invalidData:
        status = RegisterStatus.failure;
        errorMessage = result.errorMessage ?? AuthErrorMessages.generic;
        break;
      case AuthResultType.failure:
        status = RegisterStatus.failure;
        errorMessage = null;
        break;
    }

    notifyListeners();
  }

  void reset() {
    nameController.clear();
    emailController.clear();
    passwordController.clear();
    confirmPasswordController.clear();
    termsAccepted = false;
    status = RegisterStatus.idle;
    fieldErrors.clear();
    _isValid = false;
    successMessage = null;
    duplicateMessage = null;
    errorMessage = null;
    notifyListeners();
  }
}
