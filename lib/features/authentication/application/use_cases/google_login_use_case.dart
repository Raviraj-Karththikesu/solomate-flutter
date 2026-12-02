import '../../domain/entities/login_result.dart';
import '../../domain/repositories/authentication_repository.dart';
import '../../infrastructure/google_id_token_provider.dart';

/// Signs in with a Google account: asks Google for an ID token, then lets the
/// backend verify it and issue the normal SoloMate session.
class GoogleLoginUseCase {
  const GoogleLoginUseCase(this._repository, this._tokens);

  final AuthenticationRepository _repository;
  final GoogleIdTokenProvider _tokens;

  /// False when this build has no Google client ID; the button then explains it.
  bool get isConfigured => _tokens.isConfigured;

  Future<LoginResult> call() async {
    if (!_tokens.isConfigured) {
      return const LoginResult.failure(LoginFailureReason.googleNotConfigured);
    }

    final result = await _tokens.requestIdToken();

    switch (result.outcome) {
      case GoogleTokenOutcome.token:
        return _repository.loginWithGoogle(idToken: result.idToken!);
      case GoogleTokenOutcome.cancelled:
        return const LoginResult.failure(LoginFailureReason.googleCancelled);
      case GoogleTokenOutcome.unsupported:
        return const LoginResult.failure(LoginFailureReason.googleUnsupported);
      case GoogleTokenOutcome.failed:
        return const LoginResult.failure(LoginFailureReason.googleRejected);
    }
  }
}
