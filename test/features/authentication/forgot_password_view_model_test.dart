import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/authentication/presentation/view_models/forgot_password_view_model.dart';

void main() {
  test('empty contact is rejected', () {
    final model = ForgotPasswordViewModel();
    expect(model.submit(), ForgotPasswordSubmissionStatus.invalidInput);
    expect(model.contactError, 'Enter your email or mobile number');
    model.dispose();
  });

  test('invalid contact is rejected', () {
    final model = ForgotPasswordViewModel();
    model.updateContact('abc');
    expect(model.submit(), ForgotPasswordSubmissionStatus.invalidInput);
    model.dispose();
  });

  test('valid email never simulates reset delivery', () {
    final model = ForgotPasswordViewModel();
    model.updateContact('traveler@example.com');
    expect(model.submit(), ForgotPasswordSubmissionStatus.unavailable);
    model.dispose();
  });

  test('valid Sri Lankan mobile never simulates reset delivery', () {
    final model = ForgotPasswordViewModel();
    model.updateContact('+94771234567');
    expect(model.submit(), ForgotPasswordSubmissionStatus.unavailable);
    model.dispose();
  });
}
