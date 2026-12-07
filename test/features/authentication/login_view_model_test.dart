import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/features/authentication/presentation/view_models/login_view_model.dart';

void main() {
  group('LoginViewModel validation', () {
    late LoginViewModel viewModel;

    setUp(() {
      viewModel = LoginViewModel();
    });

    tearDown(() {
      viewModel.dispose();
    });

    test('Initial state is idle', () {
      expect(viewModel.status, LoginSubmissionStatus.idle);
      expect(viewModel.isLoading, false);
    });

    test('Empty identifier is rejected', () {
      expect(viewModel.validateIdentifier(''), 'Enter your email or username');
    });

    test('Valid email is accepted', () {
      expect(viewModel.validateIdentifier('traveler@example.com'), isNull);
    });

    test('Valid username is accepted', () {
      expect(viewModel.validateIdentifier('traveler123'), isNull);
    });

    test('Invalid email is rejected', () {
      expect(
        viewModel.validateIdentifier('traveler@'),
        'Enter a valid email address',
      );
    });

    test('Empty password is rejected', () {
      expect(viewModel.validatePassword(''), 'Enter your password');
    });

    test('Password visibility can be toggled', () {
      expect(viewModel.passwordVisible, false);

      viewModel.togglePasswordVisibility();

      expect(viewModel.passwordVisible, true);

      viewModel.togglePasswordVisibility();

      expect(viewModel.passwordVisible, false);
    });

    test('Invalid submission is rejected', () async {
      final result = await viewModel.submit();

      expect(result, LoginSubmissionStatus.invalidInput);
      expect(viewModel.identifierError, isNotNull);
      expect(viewModel.passwordError, isNotNull);
    });

    test('Live login is unavailable without repository', () async {
      viewModel.updateIdentifier('traveler@example.com');
      viewModel.updatePassword('TestPassword123!');

      final result = await viewModel.submit();

      expect(result, LoginSubmissionStatus.unavailable);
      expect(viewModel.isLoading, false);
      expect(viewModel.message, isNotNull);
    });
  });
}
