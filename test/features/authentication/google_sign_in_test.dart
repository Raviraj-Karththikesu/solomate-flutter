import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/auth/session_store.dart';
import 'package:solomate_flutter/core/config/api_config.dart';
import 'package:solomate_flutter/core/network/api_client.dart';
import 'package:solomate_flutter/core/network/api_transport.dart';
import 'package:solomate_flutter/features/authentication/application/use_cases/google_login_use_case.dart';
import 'package:solomate_flutter/features/authentication/domain/entities/login_result.dart';
import 'package:solomate_flutter/features/authentication/infrastructure/google_id_token_provider.dart';
import 'package:solomate_flutter/features/authentication/infrastructure/repositories/authentication_api_repository.dart';
import 'package:solomate_flutter/features/authentication/presentation/view_models/login_view_model.dart';
import 'package:solomate_flutter/features/authentication/presentation/views/login_screen.dart';

final class _Transport implements ApiTransport {
  _Transport(this.status, this.body);

  final int status;
  final Object? body;
  ApiRequest? last;

  @override
  Future<ApiResponse> send(ApiRequest request) async {
    last = request;
    return ApiResponse(
      statusCode: status,
      body: body == null ? '' : jsonEncode(body),
    );
  }
}

final class _Tokens implements GoogleIdTokenProvider {
  _Tokens({this.configured = true, GoogleTokenResult? result})
    : result = result ?? const GoogleTokenResult.token('google-id-token');

  final bool configured;
  final GoogleTokenResult result;
  int asked = 0;

  @override
  bool get isConfigured => configured;

  @override
  Future<GoogleTokenResult> requestIdToken() async {
    asked++;
    return result;
  }
}

Map<String, Object?> _grant({String role = 'TRAVELER'}) {
  final now = DateTime.now().toUtc();
  return {
    'userId': '00000000-0000-4000-8000-000000000001',
    'fullName': 'Gina Google',
    'email': 'gina@example.test',
    'role': role,
    'isEmailVerified': true,
    'accessToken': 'header.payload.signature',
    'refreshToken': 'r' * 43,
    'tokenType': 'Bearer',
    'accessTokenExpiresAt': now
        .add(const Duration(minutes: 15))
        .toIso8601String(),
    'refreshTokenExpiresAt': now.add(const Duration(days: 7)).toIso8601String(),
  };
}

({
  AuthenticationApiRepository repository,
  SessionStore session,
  _Transport transport,
})
_setup(int status, Object? body) {
  final transport = _Transport(status, body);
  final session = SessionStore();
  final repository = AuthenticationApiRepository(
    publicApi: ApiClient(
      config: ApiConfig('https://localhost:7120'),
      transport: transport,
    ),
    session: session,
  );
  return (repository: repository, session: session, transport: transport);
}

void main() {
  group('repository', () {
    test(
      'posts the ID token to /api/auth/google and starts a session',
      () async {
        final s = _setup(200, _grant());

        final result = await s.repository.loginWithGoogle(idToken: 'tok');

        expect(result.isSuccess, isTrue);
        expect(
          s.transport.last!.uri.toString(),
          'https://localhost:7120/api/auth/google',
        );
        expect(jsonDecode(s.transport.last!.body!), {'idToken': 'tok'});
        expect(s.session.isAuthenticated, isTrue);
      },
    );

    test('maps the backend answers to clear reasons', () async {
      Future<LoginFailureReason?> reason(int status) async => (await _setup(
        status,
        {'title': 'x'},
      ).repository.loginWithGoogle(idToken: 'tok')).failureReason;

      expect(await reason(401), LoginFailureReason.googleRejected);
      expect(await reason(403), LoginFailureReason.googleNotAllowed);
      expect(await reason(503), LoginFailureReason.unavailable);
      expect(await reason(429), LoginFailureReason.rateLimited);
    });

    test(
      'a provider or administrator session is not accepted by the app',
      () async {
        final s = _setup(200, _grant(role: 'SERVICE_PROVIDER'));

        final result = await s.repository.loginWithGoogle(idToken: 'tok');

        expect(result.failureReason, LoginFailureReason.unsupportedRole);
        expect(s.session.isAuthenticated, isFalse);
      },
    );
  });

  group('use case', () {
    test('without a client ID nothing is requested from Google', () async {
      final tokens = _Tokens(configured: false);
      final useCase = GoogleLoginUseCase(
        _setup(200, _grant()).repository,
        tokens,
      );

      expect(useCase.isConfigured, isFalse);
      expect(
        (await useCase()).failureReason,
        LoginFailureReason.googleNotConfigured,
      );
      expect(tokens.asked, 0);
    });

    test('maps Google outcomes without calling the backend', () async {
      Future<LoginFailureReason?> reason(GoogleTokenOutcome outcome) async {
        final s = _setup(200, _grant());
        final useCase = GoogleLoginUseCase(
          s.repository,
          _Tokens(result: GoogleTokenResult.none(outcome)),
        );
        final result = await useCase();
        expect(s.transport.last, isNull);
        return result.failureReason;
      }

      expect(
        await reason(GoogleTokenOutcome.cancelled),
        LoginFailureReason.googleCancelled,
      );
      expect(
        await reason(GoogleTokenOutcome.unsupported),
        LoginFailureReason.googleUnsupported,
      );
      expect(
        await reason(GoogleTokenOutcome.failed),
        LoginFailureReason.googleRejected,
      );
    });

    test('a token goes to the backend and signs in', () async {
      final s = _setup(200, _grant());
      final result = await GoogleLoginUseCase(s.repository, _Tokens())();

      expect(result.isSuccess, isTrue);
      expect(jsonDecode(s.transport.last!.body!), {
        'idToken': 'google-id-token',
      });
    });
  });

  group('view model', () {
    LoginViewModel model(GoogleIdTokenProvider tokens, {int status = 200}) =>
        LoginViewModel(
          googleLoginUseCase: GoogleLoginUseCase(
            _setup(
              status,
              status == 200 ? _grant() : {'title': 'x'},
            ).repository,
            tokens,
          ),
        );

    test('a cancelled Google sheet is not an error', () async {
      final vm = model(
        _Tokens(
          result: const GoogleTokenResult.none(GoogleTokenOutcome.cancelled),
        ),
      );

      await vm.submitGoogle();

      expect(vm.status, LoginSubmissionStatus.idle);
      expect(vm.message, isNull);
    });

    test('success and failures are reported', () async {
      final ok = model(_Tokens());
      expect(await ok.submitGoogle(), LoginSubmissionStatus.success);

      final refused = model(_Tokens(), status: 403);
      expect(await refused.submitGoogle(), LoginSubmissionStatus.failure);
      expect(refused.message, contains('cannot sign in with Google'));

      final unsupported = model(
        _Tokens(
          result: const GoogleTokenResult.none(GoogleTokenOutcome.unsupported),
        ),
      );
      await unsupported.submitGoogle();
      expect(unsupported.message, contains('not available on this device'));
    });

    test('availability follows the client ID', () {
      expect(model(_Tokens()).googleAvailable, isTrue);
      expect(model(_Tokens(configured: false)).googleAvailable, isFalse);
      expect(model(_Tokens(configured: false)).googleHint, isNotNull);
      expect(LoginViewModel().googleHint, isNull);
    });
  });

  group('login screen', () {
    Widget app({GoogleLoginUseCase? google, VoidCallback? onSignedIn}) =>
        MaterialApp(
          home: LoginScreen(googleLoginUseCase: google, onSignedIn: onSignedIn),
        );

    testWidgets('without a client ID the button is off and says why', (
      tester,
    ) async {
      final google = GoogleLoginUseCase(
        _setup(200, _grant()).repository,
        _Tokens(configured: false),
      );

      await tester.pumpWidget(app(google: google));
      final button = find.byKey(const Key('login_google'));
      await tester.ensureVisible(button);
      await tester.pump();

      expect(tester.widget<OutlinedButton>(button).onPressed, isNull);
      expect(find.byKey(const Key('login_google_hint')), findsOneWidget);
    });

    testWidgets('with a client ID the button signs in', (tester) async {
      var signedIn = 0;
      final s = _setup(200, _grant());
      final google = GoogleLoginUseCase(s.repository, _Tokens());

      await tester.pumpWidget(
        app(google: google, onSignedIn: () => signedIn++),
      );
      final button = find.byKey(const Key('login_google'));
      await tester.ensureVisible(button);
      await tester.pump();

      expect(tester.widget<OutlinedButton>(button).onPressed, isNotNull);
      expect(find.byKey(const Key('login_google_hint')), findsNothing);

      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(signedIn, 1);
      s.session.dispose(); // stops the session-expiry timer
    });

    testWidgets(
      'a screen with no Google wiring keeps the button off without a hint',
      (tester) async {
        await tester.pumpWidget(app());
        final button = find.byKey(const Key('login_google'));
        await tester.ensureVisible(button);
        await tester.pump();

        expect(tester.widget<OutlinedButton>(button).onPressed, isNull);
        expect(find.byKey(const Key('login_google_hint')), findsNothing);
      },
    );
  });
}
