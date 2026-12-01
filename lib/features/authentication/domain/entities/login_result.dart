enum LoginFailureReason {
  invalidCredentials,
  accountRestricted,
  verificationRequired,
  rateLimited,
  offline,
  unavailable,
  unsupportedRole,
  unknown,
}

class LoginResult {
  const LoginResult.success() : failureReason = null;

  const LoginResult.failure(LoginFailureReason reason) : failureReason = reason;

  final LoginFailureReason? failureReason;

  bool get isSuccess => failureReason == null;
}
