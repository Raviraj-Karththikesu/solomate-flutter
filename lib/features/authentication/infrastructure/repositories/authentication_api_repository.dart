import '../../../../core/auth/session_models.dart';
import '../../../../core/auth/session_store.dart';
import '../../../../core/errors/api_failure.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_transport.dart';
import '../../domain/entities/auth_flow_models.dart';
import '../../domain/entities/login_result.dart';
import '../../domain/repositories/authentication_repository.dart';

/// Traveler authentication over `/api/auth/*`: login (the validated grant is
/// handed to the application [SessionStore]; tokens never leave this
/// boundary), registration with email OTP, and password recovery.
final class AuthenticationApiRepository implements AuthenticationRepository {
  AuthenticationApiRepository({
    required ApiClient publicApi,
    required SessionStore session,
  }) : _api = publicApi,
       _session = session; // ignore: prefer_initializing_formals

  final ApiClient _api;
  final SessionStore _session;

  Future<bool>? _refresh;
  String? _refreshToken;

  @override
  Future<LoginResult> login({
    required String identifier,
    required String password,
  }) async {
    return _signIn(
      const ['auth', 'login'],
      {'email': identifier, 'password': password},
      _reasonFor,
    );
  }

  @override
  Future<LoginResult> loginWithGoogle({required String idToken}) {
    return _signIn(const ['auth', 'google'], {'idToken': idToken}, (failure) {
      return switch (failure.kind) {
        // 401: Google's token was not accepted. 403: provider, administrator
        // or restricted accounts cannot sign in this way.
        ApiErrorKind.unauthorized ||
        ApiErrorKind.validation => LoginFailureReason.googleRejected,
        ApiErrorKind.forbidden => LoginFailureReason.googleNotAllowed,
        _ => _reasonFor(failure),
      };
    });
  }

  Future<LoginResult> _signIn(
    List<String> path,
    Map<String, Object?> requestBody,
    LoginFailureReason Function(ApiFailure failure) reasonFor,
  ) async {
    final attempt = _session.beginAuthentication();

    final Object? body;
    try {
      body = await _api.request(ApiMethod.post, path, body: requestBody);
    } on ApiFailure catch (failure) {
      return LoginResult.failure(reasonFor(failure));
    }

    final grant = parseGrant(body);
    if (grant == null) {
      return const LoginResult.failure(LoginFailureReason.unknown);
    }
    if (grant.identity.role != SoloRoles.traveler) {
      return const LoginResult.failure(LoginFailureReason.unsupportedRole);
    }
    if (!grant.identity.isEmailVerified) {
      return const LoginResult.failure(LoginFailureReason.verificationRequired);
    }

    return _session.acceptAuthentication(attempt, grant)
        ? const LoginResult.success()
        : const LoginResult.failure(LoginFailureReason.unknown);
  }

  @override
  Future<AuthFlowResult<OtpChallenge>> register({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
  }) {
    return _challenge(
      const ['auth', 'register'],
      {
        'fullName': fullName,
        'email': email,
        'password': password,
        'confirmPassword': confirmPassword,
      },
      invalid:
          'We could not create this account. Check your details, use a '
          'stronger password, or sign in if you already have an account.',
    );
  }

  @override
  Future<AuthFlowResult<void>> verifyEmail({
    required String challengeId,
    required String code,
  }) {
    return _send(
      const ['auth', 'verify-email'],
      {'challengeId': challengeId, 'code': code},
      (_) {},
      invalid: _invalidCode,
    );
  }

  @override
  Future<AuthFlowResult<OtpChallenge>> resendOtp({
    required String challengeId,
  }) {
    return _challenge(
      const ['auth', 'resend-otp'],
      {'challengeId': challengeId},
      invalid: 'A new code cannot be sent yet. Please wait and try again.',
    );
  }

  @override
  Future<bool> refreshSession() {
    final refreshToken = _session.refreshTokenForRotation();
    if (refreshToken == null) {
      return Future.value(false);
    }
    // A refresh token works once. The server treats a second use as theft and
    // ends the session, so callers asking at the same time share one request.
    final running = _refresh;
    if (running != null && _refreshToken == refreshToken) {
      return running;
    }
    _refreshToken = refreshToken;
    late final Future<bool> started;
    started = _rotate(refreshToken).whenComplete(() {
      if (identical(_refresh, started)) _refresh = null;
    });
    return _refresh = started;
  }

  Future<bool> _rotate(String refreshToken) async {
    final generation = _session.generation;

    final Object? body;
    try {
      body = await _api.request(
        ApiMethod.post,
        const ['auth', 'refresh'],
        body: {'refreshToken': refreshToken},
      );
    } on ApiFailure catch (failure) {
      // A rejected token cannot be retried safely; transient errors keep the
      // session until it expires.
      if (failure.kind == ApiErrorKind.unauthorized &&
          _session.generation == generation) {
        _session.clear();
      }
      return false;
    }

    final grant = parseGrant(body);
    if (grant == null ||
        _session.generation != generation ||
        !_session.rotateAuthentication(grant)) {
      if (_session.generation == generation) {
        _session.clear();
      }
      return false;
    }
    return true;
  }

  @override
  Future<void> logout() async {
    final accessToken = _session.accessTokenForRequest();
    final refreshToken = _session.refreshTokenForRotation();
    _session.clear();
    if (accessToken == null || refreshToken == null) {
      return;
    }
    try {
      await _api.request(
        ApiMethod.post,
        const ['auth', 'logout'],
        body: {'refreshToken': refreshToken},
        bearerToken: accessToken,
      );
    } on ApiFailure {
      // Signed out locally either way; the server session expires on its own.
    }
  }

  @override
  Future<AuthFlowResult<OtpChallenge>> resendVerification({
    required String email,
  }) {
    return _challenge(
      const ['auth', 'resend-verification'],
      {'email': email},
      invalid: 'Enter the email address you registered with.',
    );
  }

  @override
  Future<AuthFlowResult<OtpChallenge>> forgotPassword({required String email}) {
    return _challenge(
      const ['auth', 'forgot-password'],
      {'email': email},
      invalid: 'Enter the email address of your account.',
    );
  }

  @override
  Future<AuthFlowResult<String>> verifyRecoveryOtp({
    required String challengeId,
    required String code,
  }) {
    return _send(
      const ['auth', 'verify-recovery-otp'],
      {'challengeId': challengeId, 'code': code},
      (body) {
        final token = body is Map<String, Object?> ? body['resetToken'] : null;
        return token is String && token.isNotEmpty ? token : null;
      },
      invalid: _invalidCode,
    );
  }

  @override
  Future<AuthFlowResult<void>> resetPassword({
    required String resetToken,
    required String newPassword,
    required String confirmPassword,
  }) {
    return _send(
      const ['auth', 'reset-password'],
      {
        'resetToken': resetToken,
        'newPassword': newPassword,
        'confirmPassword': confirmPassword,
      },
      (_) {},
      invalid:
          'This password cannot be used. Choose a longer, less common '
          'password.',
      unauthorized:
          'This reset session has expired. Start password recovery again.',
    );
  }

  static const _invalidCode =
      'That code is incorrect or has expired. Check the latest email or '
      'request a new code.';

  Future<AuthFlowResult<OtpChallenge>> _challenge(
    List<String> route,
    Map<String, Object?> body, {
    required String invalid,
  }) {
    return _send(route, body, parseChallenge, invalid: invalid);
  }

  /// Posts [body] and converts the response with [parse]. A parse result of
  /// null is treated as a malformed response, except for `void` steps.
  Future<AuthFlowResult<T>> _send<T>(
    List<String> route,
    Map<String, Object?> body,
    T? Function(Object? body) parse, {
    required String invalid,
    String? unauthorized,
  }) async {
    final Object? response;
    try {
      response = await _api.request(ApiMethod.post, route, body: body);
    } on ApiFailure catch (failure) {
      return AuthFlowResult.failure(switch (failure.kind) {
        ApiErrorKind.validation || ApiErrorKind.conflict => invalid,
        ApiErrorKind.unauthorized => unauthorized ?? invalid,
        ApiErrorKind.rateLimited =>
          'Too many attempts. Please wait a moment and try again.',
        ApiErrorKind.transport ||
        ApiErrorKind.timeout => 'No internet connection. Please try again.',
        ApiErrorKind.unavailable || ApiErrorKind.server =>
          'This service is temporarily unavailable. '
              'Please try again later.',
        _ => 'Something went wrong. Please try again.',
      });
    }

    final value = parse(response);
    if (value == null && null is! T) {
      return const AuthFlowResult.failure(
        'The service returned an unexpected response.',
      );
    }
    return AuthFlowResult.success(value as T);
  }

  /// Maps `OtpChallengeResponseDto` / `PasswordRecoveryChallengeResponseDto`.
  static OtpChallenge? parseChallenge(Object? body) {
    if (body is! Map<String, Object?>) {
      return null;
    }
    final id = body['challengeId'];
    final expires = _utc(body['expiresAt']);
    final resend = _utc(body['resendAvailableAt']);
    final masked = body['destinationMasked'];
    if (id is! String || id.isEmpty || expires == null || resend == null) {
      return null;
    }
    return OtpChallenge(
      challengeId: id,
      usesEmailLink: body['usesEmailLink'] == true,
      destinationMasked: masked is String ? masked : '',
      expiresAt: expires,
      resendAvailableAt: resend,
    );
  }

  static LoginFailureReason _reasonFor(ApiFailure failure) {
    return switch (failure.kind) {
      ApiErrorKind.unauthorized ||
      ApiErrorKind.validation => LoginFailureReason.invalidCredentials,
      // The backend answers 403 for an unverified email; restricted and
      // deactivated accounts get 401 like wrong credentials.
      ApiErrorKind.forbidden => LoginFailureReason.verificationRequired,
      ApiErrorKind.rateLimited => LoginFailureReason.rateLimited,
      ApiErrorKind.transport ||
      ApiErrorKind.timeout => LoginFailureReason.offline,
      ApiErrorKind.unavailable => LoginFailureReason.unavailable,
      ApiErrorKind.server when failure.statusCode == 503 =>
        LoginFailureReason.unavailable,
      _ => LoginFailureReason.unknown,
    };
  }

  /// Maps the backend `AuthResponseDto` to a [SessionGrant], or null when
  /// the payload is not a well-formed bearer session.
  static SessionGrant? parseGrant(Object? body) {
    if (body is! Map<String, Object?>) {
      return null;
    }

    final userId = body['userId'];
    final fullName = body['fullName'];
    final email = body['email'];
    final role = body['role'];
    final verified = body['isEmailVerified'];
    final accessToken = body['accessToken'];
    final refreshToken = body['refreshToken'];
    final tokenType = body['tokenType'];
    final accessExpiry = _utc(body['accessTokenExpiresAt']);
    final refreshExpiry = _utc(body['refreshTokenExpiresAt']);

    if (userId is! String ||
        fullName is! String ||
        email is! String ||
        role is! String ||
        verified is! bool ||
        accessToken is! String ||
        refreshToken is! String ||
        tokenType != 'Bearer' ||
        accessExpiry == null ||
        refreshExpiry == null) {
      return null;
    }

    return SessionGrant(
      identity: TravelerIdentity(
        userId: userId,
        fullName: fullName,
        email: email,
        role: role,
        isEmailVerified: verified,
      ),
      accessToken: accessToken,
      refreshToken: refreshToken,
      accessTokenExpiresAt: accessExpiry,
      refreshTokenExpiresAt: refreshExpiry,
    );
  }

  static DateTime? _utc(Object? value) {
    if (value is! String) {
      return null;
    }
    final parsed = DateTime.tryParse(value);
    return parsed?.toUtc();
  }
}
