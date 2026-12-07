import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/authentication/presentation/view_models/registration_view_model.dart';
import 'package:solomate_flutter/features/authentication/presentation/view_models/reset_password_view_model.dart';

void main() {
  // Mirrors the backend password policy: 8 to 128 characters.
  const cases = <int, bool>{
    0: false,
    7: false,
    8: true,
    15: true,
    64: true,
    128: true,
    129: false,
  };

  group('Registration password boundaries', () {
    for (final entry in cases.entries) {
      test('Password length ${entry.key}', () {
        final model = RegistrationViewModel();
        addTearDown(model.dispose);

        final password = List.filled(entry.key, 'a').join();

        model.updateFullName('Test Traveler');
        model.updateEmail('traveler@example.com');
        model.updateMobile('771234567');
        model.updatePassword(password);
        model.updateConfirmPassword(password);
        model.setAcceptedTerms(true);

        final result = model.submit();

        expect(model.passwordError == null, entry.value);

        expect(
          result,
          entry.value
              ? RegistrationSubmissionStatus.unavailable
              : RegistrationSubmissionStatus.invalidInput,
        );
      });
    }
  });

  group('Reset password boundaries', () {
    for (final entry in cases.entries) {
      test('Password length ${entry.key}', () {
        final model = ResetPasswordViewModel();
        addTearDown(model.dispose);

        final password = List.filled(entry.key, 'a').join();

        model.updatePassword(password);
        model.updateConfirmPassword(password);

        final result = model.submit();

        expect(model.hasValidLength, entry.value);
        expect(model.passwordError == null, entry.value);

        expect(
          result,
          entry.value
              ? ResetPasswordSubmissionStatus.unavailable
              : ResetPasswordSubmissionStatus.invalidInput,
        );
      });
    }
  });

  test('Registration rejects mismatched valid-length passwords', () {
    final model = RegistrationViewModel();
    addTearDown(model.dispose);

    model.updateFullName('Test Traveler');
    model.updateEmail('traveler@example.com');
    model.updateMobile('771234567');
    model.updatePassword('Secure-Passphrase-123!');
    model.updateConfirmPassword('Different-Passphrase-123!');
    model.setAcceptedTerms(true);

    expect(model.submit(), RegistrationSubmissionStatus.invalidInput);
    expect(model.confirmPasswordError, 'Passwords do not match');
  });

  test('Reset rejects mismatched valid-length passwords', () {
    final model = ResetPasswordViewModel();
    addTearDown(model.dispose);

    model.updatePassword('Secure-Passphrase-123!');
    model.updateConfirmPassword('Different-Passphrase-123!');

    expect(model.submit(), ResetPasswordSubmissionStatus.invalidInput);
    expect(model.confirmPasswordError, 'Passwords do not match');
  });
}
