import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/authentication/presentation/view_models/registration_view_model.dart';

void main() {
  test('requires all registration fields', () {
    final model = RegistrationViewModel();
    expect(model.submit(), RegistrationSubmissionStatus.invalidInput);
    expect(model.fullNameError, isNotNull);
    expect(model.emailError, isNotNull);
    expect(model.mobileError, isNotNull);
    expect(model.passwordError, isNotNull);
    expect(model.termsError, isNotNull);
    model.dispose();
  });
  test('rejects mismatch and short password', () {
    final model = RegistrationViewModel();
    model.updatePassword('short');
    model.updateConfirmPassword('different');
    model.submit();
    expect(model.passwordError, isNotNull);
    expect(model.confirmPasswordError, 'Passwords do not match');
    model.dispose();
  });
  test('valid form never fakes account creation', () {
    final model = RegistrationViewModel();
    model.updateFullName('Test Traveler');
    model.updateEmail('traveler@example.com');
    model.updateMobile('771234567');
    model.updatePassword('Secure-Passphrase-123!');
    model.updateConfirmPassword('Secure-Passphrase-123!');
    model.setAcceptedTerms(true);
    expect(model.submit(), RegistrationSubmissionStatus.unavailable);
    model.dispose();
  });
}
