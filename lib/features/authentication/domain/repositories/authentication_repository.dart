import '../entities/auth_flow_models.dart';
import '../entities/login_result.dart';

abstract interface class AuthenticationRepository {
  Future<LoginResult> login({
    required String identifier,
    required String password,
  });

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

  /// Starts password recovery. The response is identical whether or not the
  /// account exists.
  Future<AuthFlowResult<OtpChallenge>> forgotPassword({required String email});

  /// Returns the short-lived reset token on success.
  Future<AuthFlowResult<String>> verifyRecoveryOtp({
    required String challengeId,
    required String code,
  });

  Future<AuthFlowResult<void>> resetPassword({
    required String resetToken,
    required String newPassword,
    required String confirmPassword,
  });
}
