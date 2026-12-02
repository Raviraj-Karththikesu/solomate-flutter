import 'package:flutter/foundation.dart';

import '../../application/use_cases/login_use_case.dart';
import '../../domain/entities/login_result.dart';

enum LoginSubmissionStatus {
  idle,
  loading,
  invalidInput,
  success,
  failure,
  unavailable,
}

class LoginViewModel extends ChangeNotifier {
  LoginViewModel({this.loginUseCase});

  final LoginUseCase? loginUseCase;

  String _identifier = '';
  String _password = '';

  String? _identifierError;
  String? _passwordError;
  String? _message;

  bool _passwordVisible = false;

  LoginSubmissionStatus _status = LoginSubmissionStatus.idle;

  String get identifier => _identifier;
  String get password => _password;

  String? get identifierError => _identifierError;
  String? get passwordError => _passwordError;
  String? get message => _message;

  bool get passwordVisible => _passwordVisible;
  bool get isLoading => _status == LoginSubmissionStatus.loading;

  LoginSubmissionStatus get status => _status;

  LoginFailureReason? _failureReason;

  /// Why the last live sign-in failed, or null.
  LoginFailureReason? get failureReason => _failureReason;

  void updateIdentifier(String value) {
    _identifier = value;
    _identifierError = null;
    _message = null;
    _status = LoginSubmissionStatus.idle;
    notifyListeners();
  }

  void updatePassword(String value) {
    _password = value;
    _passwordError = null;
    _message = null;
    _status = LoginSubmissionStatus.idle;
    notifyListeners();
  }

  void togglePasswordVisibility() {
    _passwordVisible = !_passwordVisible;
    notifyListeners();
  }

  String? validateIdentifier(String value) {
    final identifier = value.trim();

    if (identifier.isEmpty) {
      return 'Enter your email or username';
    }

    if (identifier.contains('@') &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(identifier)) {
      return 'Enter a valid email address';
    }

    return null;
  }

  String? validatePassword(String value) {
    if (value.isEmpty) {
      return 'Enter your password';
    }

    return null;
  }

  Future<LoginSubmissionStatus> submit() async {
    if (isLoading) {
      return _status;
    }

    _identifierError = validateIdentifier(_identifier);
    _passwordError = validatePassword(_password);
    _message = null;

    if (_identifierError != null || _passwordError != null) {
      _status = LoginSubmissionStatus.invalidInput;
      notifyListeners();
      return _status;
    }

    if (loginUseCase == null) {
      _status = LoginSubmissionStatus.unavailable;
      _message = 'Live sign-in is not connected yet.';
      notifyListeners();
      return _status;
    }

    _status = LoginSubmissionStatus.loading;
    notifyListeners();

    try {
      final result = await loginUseCase!(
        identifier: _identifier.trim(),
        password: _password,
      );

      if (result.isSuccess) {
        _status = LoginSubmissionStatus.success;
        _failureReason = null;
      } else {
        _status = LoginSubmissionStatus.failure;
        _failureReason = result.failureReason ?? LoginFailureReason.unknown;
        _message = _failureMessage(_failureReason!);
      }
    } catch (_) {
      _failureReason = LoginFailureReason.unknown;
      _status = LoginSubmissionStatus.failure;
      _message = 'Unable to sign in. Please try again.';
    }

    notifyListeners();
    return _status;
  }

  String _failureMessage(LoginFailureReason reason) {
    return switch (reason) {
      LoginFailureReason.invalidCredentials =>
        'Email or username or password is incorrect.',
      LoginFailureReason.accountRestricted =>
        'This account is currently restricted.',
      LoginFailureReason.verificationRequired =>
        'Please verify your account before signing in.',
      LoginFailureReason.rateLimited =>
        'Too many attempts. Please try again later.',
      LoginFailureReason.offline => 'No internet connection. Please try again.',
      LoginFailureReason.unavailable =>
        'Sign-in is temporarily unavailable. Please try again later.',
      LoginFailureReason.unsupportedRole =>
        'This account cannot sign in to the traveler app.',
      LoginFailureReason.unknown => 'Unable to sign in. Please try again.',
    };
  }
}
