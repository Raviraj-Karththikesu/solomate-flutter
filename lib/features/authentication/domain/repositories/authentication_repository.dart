import '../entities/auth_flow_models.dart';
import '../entities/login_result.dart';

abstract interface class AuthenticationRepository {
  Future<LoginResult> login({
    required String identifier,
    required String password,
  });

  /// Signs in (or creates / links a traveler account) with a Google ID token.
  /// The backend verifies the token; the app only forwards it.
  Future<LoginResult> loginWithGoogle({required String idToken});

  /// Creates an unverified traveler account and emails a verification code.
  Future<AuthFlowResult<OtpChallenge>> register({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
  });

  Future<AuthFlowResult<void>> verifyEmail({
    required String challengeId,
    required String code,
  });

  Future<AuthFlowResult<OtpChallenge>> resendOtp({required String challengeId});

  /// Re-requests a verification code by email for an account that registered
  /// but never verified. The response looks the same for unknown emails.
  Future<AuthFlowResult<OtpChallenge>> resendVerification({
    required String email,
  });

  /// Starts password recovery. The response is identical whether or not the
  /// account exists.
  Future<AuthFlowResult<OtpChallenge>> forgotPassword({required String email});

  /// Returns the short-lived reset token on success.
  Future<AuthFlowResult<String>> verifyRecoveryOtp({
    required String challengeId,
    required String code,
  });

  /// Rotates the current session's tokens. Returns false (and ends the
  /// session when the server rejects it) if the session cannot be renewed.
  Future<bool> refreshSession();

  /// Ends the session locally and revokes it on the server (best effort).
  Future<void> logout();

  Future<AuthFlowResult<void>> resetPassword({
    required String resetToken,
    required String newPassword,
    required String confirmPassword,
  });
}
