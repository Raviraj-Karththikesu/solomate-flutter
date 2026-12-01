import 'package:flutter/foundation.dart';

enum RegistrationSubmissionStatus { invalidInput, unavailable }

/// Form validation for registration. `submit()` only validates; the screen
/// sends a valid form through its `onRegister` callback when connected.
class RegistrationViewModel extends ChangeNotifier {
  String fullName = '';
  String email = '';
  String mobile = '';
  String password = '';
  String confirmPassword = '';
  bool acceptedTerms = false;
  bool passwordVisible = false;
  bool confirmPasswordVisible = false;
  bool showErrors = false;

  void updateFullName(String value) {
    fullName = value;
    notifyListeners();
  }

  void updateEmail(String value) {
    email = value;
    notifyListeners();
  }

  void updateMobile(String value) {
    mobile = value;
    notifyListeners();
  }

  void updatePassword(String value) {
    password = value;
    notifyListeners();
  }

  void updateConfirmPassword(String value) {
    confirmPassword = value;
    notifyListeners();
  }

  void setAcceptedTerms(bool? value) {
    acceptedTerms = value ?? false;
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

  String? get fullNameError {
    if (!showErrors) return null;
    if (fullName.trim().isEmpty) return 'Enter your full name';
    if (fullName.trim().length < 2) return 'Enter a valid full name';
    return null;
  }

  String? get emailError {
    if (!showErrors) return null;
    final value = email.trim();
    if (value.isEmpty) return 'Enter your email address';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  String? get mobileError {
    if (!showErrors) return null;
    final digits = mobile.replaceAll(RegExp(r'\s'), '');
    if (!RegExp(r'^7\d{8}$').hasMatch(digits)) {
      return 'Enter 9 digits starting with 7';
    }
    return null;
  }

  String? get passwordError {
    if (!showErrors) return null;
    // Mirrors the backend policy (AuthSecurityPolicy / PasswordPolicyService).
    if (password.runes.length < 15 || password.runes.length > 128) {
      return 'Password must be 15-128 characters';
    }
    return null;
  }

  String? get confirmPasswordError {
    if (!showErrors) return null;
    if (confirmPassword.isEmpty) return 'Confirm your password';
    if (confirmPassword != password) return 'Passwords do not match';
    return null;
  }

  String? get termsError => showErrors && !acceptedTerms
      ? 'Accept the Terms & Conditions and Privacy Policy'
      : null;

  RegistrationSubmissionStatus submit() {
    showErrors = true;
    notifyListeners();
    if (fullNameError != null ||
        emailError != null ||
        mobileError != null ||
        passwordError != null ||
        confirmPasswordError != null ||
        termsError != null) {
      return RegistrationSubmissionStatus.invalidInput;
    }
    // Live registration is deliberately deferred until approved API integration.
    return RegistrationSubmissionStatus.unavailable;
  }
}
