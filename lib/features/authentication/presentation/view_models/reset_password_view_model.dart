import 'package:flutter/foundation.dart';

enum ResetPasswordSubmissionStatus { invalidInput, unavailable }

enum PasswordStrength { empty, weak, fair, good, strong }

class ResetPasswordViewModel extends ChangeNotifier {
  // Mirrors the backend policy (AuthSecurityPolicy / PasswordPolicyService).
  static const int minPasswordLength = 15;
  static const int maxPasswordLength = 128;

  String get password => _password;
  String get confirmPassword => _confirmPassword;

  String _password = '';
  String _confirmPassword = '';

  bool showErrors = false;
  bool passwordVisible = false;
  bool confirmPasswordVisible = false;

  int get passwordLength => _password.runes.length;

  bool get hasMinimumLength => passwordLength >= minPasswordLength;

  bool get hasValidLength =>
      hasMinimumLength && passwordLength <= maxPasswordLength;

  bool get hasNumber => RegExp(r'[0-9]').hasMatch(_password);

  bool get hasSpecialCharacter => RegExp(r'[^a-zA-Z0-9\s]').hasMatch(_password);

  bool get hasMixedCase =>
      RegExp(r'[A-Z]').hasMatch(_password) &&
      RegExp(r'[a-z]').hasMatch(_password);

  bool get passwordsMatch =>
      _password.isNotEmpty && _password == _confirmPassword;

  void updatePassword(String value) {
    _password = value;
    notifyListeners();
  }

  void updateConfirmPassword(String value) {
    _confirmPassword = value;
    notifyListeners();
  }

  void togglePasswordVisibility() {
    passwordVisible = !passwordVisible;
    notifyListeners();
  }

  void toggleConfirmPasswordVisibility() {
    confirmPasswordVisible = !confirmPasswordVisible;
    notifyListeners();
  }

  PasswordStrength get strength {
    if (_password.isEmpty) {
      return PasswordStrength.empty;
    }

    if (!hasValidLength) {
      return PasswordStrength.weak;
    }

    int score = 2;

    if (hasMixedCase) score++;
    if (hasNumber) score++;
    if (hasSpecialCharacter) score++;
    if (passwordLength >= 12) score++;

    if (score >= 5) return PasswordStrength.strong;
    if (score >= 3) return PasswordStrength.good;

    return PasswordStrength.fair;
  }

  String? get passwordError {
    if (!showErrors) return null;

    if (_password.isEmpty) {
      return 'Enter your new password';
    }

    if (!hasMinimumLength) {
      return 'Use at least $minPasswordLength characters';
    }

    if (passwordLength > maxPasswordLength) {
      return 'Use no more than $maxPasswordLength characters';
    }

    return null;
  }

  String? get confirmPasswordError {
    if (!showErrors) return null;

    if (_confirmPassword.isEmpty) {
      return 'Confirm your new password';
    }

    if (!passwordsMatch) {
      return 'Passwords do not match';
    }

    return null;
  }

  ResetPasswordSubmissionStatus submit() {
    showErrors = true;
    notifyListeners();

    if (passwordError != null || confirmPasswordError != null) {
      return ResetPasswordSubmissionStatus.invalidInput;
    }

    return ResetPasswordSubmissionStatus.unavailable;
  }

  @override
  void dispose() {
    _password = '';
    _confirmPassword = '';
    super.dispose();
  }
}
