/// A server-issued one-time-code challenge (email verification or recovery).
final class OtpChallenge {
  const OtpChallenge({
    required this.challengeId,
    this.usesEmailLink = false,
    required this.destinationMasked,
    required this.expiresAt,
    required this.resendAvailableAt,
  });

  final String challengeId;
  final bool usesEmailLink;

  /// Masked email such as `t***@example.com`; empty for recovery, which
  /// never confirms whether an account exists.
  final String destinationMasked;
  final DateTime expiresAt;
  final DateTime resendAvailableAt;
}

/// Outcome of an authentication flow step: a value, or a user-facing message.
final class AuthFlowResult<T> {
  const AuthFlowResult.success(T this.value) : message = null;

  const AuthFlowResult.failure(String this.message) : value = null;

  final T? value;
  final String? message;

  bool get isSuccess => message == null;
}
