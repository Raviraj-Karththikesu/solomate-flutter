import 'package:flutter/foundation.dart';

enum ForgotPasswordSubmissionStatus { invalidInput, unavailable }

/// UI-only form state. Never creates a password-reset token or claims delivery.
class ForgotPasswordViewModel extends ChangeNotifier {
  String contact = '';
  bool showErrors = false;

  void updateContact(String value) {
    contact = value;
    notifyListeners();
  }

  String? get contactError {
    if (!showErrors) return null;
    final value = contact.trim();
    if (value.isEmpty) return 'Enter your email or mobile number';
    final emailValid = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value);
    final compact = value.replaceAll(RegExp(r'[\s-]'), '');
    final mobileValid = RegExp(r'^(?:\+94|0)?7\d{8}$').hasMatch(compact);
    if (!emailValid && !mobileValid) {
      return 'Enter a valid email or Sri Lankan mobile number';
    }
    return null;
  }

  ForgotPasswordSubmissionStatus submit() {
    showErrors = true;
    notifyListeners();
    return contactError == null
        ? ForgotPasswordSubmissionStatus.unavailable
        : ForgotPasswordSubmissionStatus.invalidInput;
  }
}
