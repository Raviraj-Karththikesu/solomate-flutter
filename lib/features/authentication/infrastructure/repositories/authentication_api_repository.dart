import '../../../../core/auth/session_models.dart';
import '../../../../core/auth/session_store.dart';
import '../../../../core/errors/api_failure.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_transport.dart';
import '../../domain/entities/login_result.dart';
import '../../domain/repositories/authentication_repository.dart';

/// Signs in through `POST /api/auth/login` and hands the validated grant
/// to the application [SessionStore]. Tokens never leave this boundary.
final class AuthenticationApiRepository implements AuthenticationRepository {
  AuthenticationApiRepository({
    required ApiClient publicApi,
    required SessionStore session,
  }) : _api = publicApi,
       _session = session; // ignore: prefer_initializing_formals

  final ApiClient _api;
  final SessionStore _session;

  @override
  Future<LoginResult> login({
    required String identifier,
    required String password,
  }) async {
    final attempt = _session.beginAuthentication();

    final Object? body;
    try {
      body = await _api.request(
        ApiMethod.post,
        const ['auth', 'login'],
        body: {'email': identifier, 'password': password},
      );
    } on ApiFailure catch (failure) {
      return LoginResult.failure(_reasonFor(failure));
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

  static LoginFailureReason _reasonFor(ApiFailure failure) {
    return switch (failure.kind) {
      ApiErrorKind.unauthorized ||
      ApiErrorKind.validation => LoginFailureReason.invalidCredentials,
      ApiErrorKind.forbidden => LoginFailureReason.accountRestricted,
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
