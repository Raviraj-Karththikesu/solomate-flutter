import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// What asking Google for an ID token produced.
enum GoogleTokenOutcome {
  /// Google issued an ID token.
  token,

  /// The traveler closed or declined the Google sheet.
  cancelled,

  /// This platform (for example the browser build) cannot use Google sign-in yet.
  unsupported,

  /// Google or the device failed.
  failed,
}

final class GoogleTokenResult {
  const GoogleTokenResult.token(String this.idToken)
    : outcome = GoogleTokenOutcome.token;

  const GoogleTokenResult.none(this.outcome) : idToken = null;

  final GoogleTokenOutcome outcome;
  final String? idToken;
}

/// Source of a Google ID token for the backend to verify. The app never sees a
/// Google password and never decides whether the token is genuine.
abstract interface class GoogleIdTokenProvider {
  /// False when no Google OAuth client ID was supplied to this build.
  bool get isConfigured;

  Future<GoogleTokenResult> requestIdToken();
}

/// Build-time Google settings, supplied with `--dart-define`:
/// `GOOGLE_CLIENT_ID` (the Web OAuth client ID, which is also the audience the
/// backend accepts) and optionally `GOOGLE_IOS_CLIENT_ID`.
abstract final class GoogleSignInConfig {
  static const clientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
  static const iosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');

  static bool get isConfigured => clientId.trim().isNotEmpty;
}

/// Uses the platform Google account picker (Android and iOS).
final class PlatformGoogleIdTokenProvider implements GoogleIdTokenProvider {
  PlatformGoogleIdTokenProvider({String? clientId, String? iosClientId})
    : _clientId = (clientId ?? GoogleSignInConfig.clientId).trim(),
      _iosClientId = (iosClientId ?? GoogleSignInConfig.iosClientId).trim();

  final String _clientId;
  final String _iosClientId;
  Future<void>? _initialized;

  @override
  bool get isConfigured => _clientId.isNotEmpty;

  Future<void> _init() => _initialized ??= GoogleSignIn.instance.initialize(
    serverClientId: _clientId,
    clientId: _iosClientId.isEmpty ? null : _iosClientId,
  );

  @override
  Future<GoogleTokenResult> requestIdToken() async {
    if (!isConfigured) {
      return const GoogleTokenResult.none(GoogleTokenOutcome.failed);
    }

    // The browser build needs Google's own rendered button; not wired yet.
    if (kIsWeb) {
      return const GoogleTokenResult.none(GoogleTokenOutcome.unsupported);
    }

    try {
      await _init();
      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        return const GoogleTokenResult.none(GoogleTokenOutcome.unsupported);
      }

      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;

      return idToken == null || idToken.isEmpty
          ? const GoogleTokenResult.none(GoogleTokenOutcome.failed)
          : GoogleTokenResult.token(idToken);
    } on GoogleSignInException catch (error) {
      return GoogleTokenResult.none(
        error.code == GoogleSignInExceptionCode.canceled
            ? GoogleTokenOutcome.cancelled
            : GoogleTokenOutcome.failed,
      );
    } on Object {
      return const GoogleTokenResult.none(GoogleTokenOutcome.failed);
    }
  }
}
