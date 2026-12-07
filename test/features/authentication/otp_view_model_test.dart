import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/authentication/presentation/view_models/otp_view_model.dart';

void main() {
  test('empty OTP is invalid', () {
    final model = OtpViewModel();
    expect(model.submit(), OtpSubmissionStatus.invalidInput);
    expect(model.codeError, isNotNull);
    model.dispose();
  });

  test('non digits are stripped and code is capped at six', () {
    final model = OtpViewModel();
    model.updateCode('a12345678');
    expect(model.code, '123456');
    model.dispose();
  });

  test('six digits never simulate verification success', () {
    final model = OtpViewModel();
    model.updateCode('123456');
    expect(model.submit(), OtpSubmissionStatus.unavailable);
    model.dispose();
  });
}