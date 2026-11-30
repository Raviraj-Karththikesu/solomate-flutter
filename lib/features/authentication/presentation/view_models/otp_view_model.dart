import 'package:flutter/foundation.dart';

enum OtpSubmissionStatus { invalidInput, unavailable }

/// UI-only OTP entry model. Verification, expiry, attempts, and resend
/// policies are enforced by the approved server, not this preview.
class OtpViewModel extends ChangeNotifier {
  String code = '';
  bool showErrors = false;

  void updateCode(String value) {
    code = value.replaceAll(RegExp(r'\D'), '');
    if (code.length > 6) code = code.substring(0, 6);
    notifyListeners();
  }

  String? get codeError => showErrors && !RegExp(r'^\d{6}$').hasMatch(code)
      ? 'Enter the 6-digit OTP'
      : null;

  OtpSubmissionStatus submit() {
    showErrors = true;
    notifyListeners();
    return codeError == null
        ? OtpSubmissionStatus.unavailable
        : OtpSubmissionStatus.invalidInput;
  }
}
