import 'package:flutter/material.dart';

import '../core/config/api_config.dart';
import '../features/authentication/application/session_keep_alive.dart';
import '../features/authentication/application/use_cases/login_use_case.dart';
import '../features/authentication/domain/entities/auth_flow_models.dart';
import '../features/authentication/infrastructure/repositories/authentication_api_repository.dart';
import '../shared/services/solo_services.dart';
import '../features/onboarding/presentation/onboarding_flow.dart';
import '../features/authentication/presentation/views/login_screen.dart';
import '../features/authentication/presentation/views/registration_screen.dart';
import '../features/authentication/presentation/views/otp_screen.dart';
import '../features/authentication/presentation/views/forgot_password_screen.dart';
import '../features/authentication/presentation/views/reset_password_screen.dart';
import 'solo_services_scope.dart';
import '../core/auth/solo_session_scope.dart';
import '../core/routing/solo_router.dart';
import '../core/theme/solo_theme.dart';

class SoloApp extends StatefulWidget {
  const SoloApp({super.key});

  @override
  State<SoloApp> createState() => _SoloAppState();
}

// Live API integration is opt-in at build time:
//   flutter run --dart-define=SOLOMATE_API_ORIGIN=https://localhost:7120
// Without it the app keeps the disabled services and sign-in stays disconnected.
SoloServices _createServices() {
  final config = ApiConfig.fromEnvironment();
  return config == null
      ? SoloServices.disabled()
      : SoloServices.forApprovedApi(config);
}

final bool _apiConfigured = ApiConfig.fromEnvironment() != null;

class _SoloAppState extends State<SoloApp> {
  final SoloServices _services = _createServices();
  SessionKeepAlive? _keepAlive;

  @override
  void initState() {
    super.initState();
    if (_apiConfigured) {
      _keepAlive = SessionKeepAlive(
        session: _services.session,
        repository: AuthenticationApiRepository(
          publicApi: _services.publicApi,
          session: _services.session,
        ),
      );
    }
  }

  @override
  void dispose() {
    _keepAlive?.dispose();
    _services.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SoloServicesScope(
      services: _services,
      child: SoloSessionScope(
        session: _services.session,
        child: MaterialApp(
          title: 'SoloMate',
          debugShowCheckedModeBanner: false,
          theme: SoloTheme.light,
          themeMode: ThemeMode.light,
          initialRoute: SoloRoutes.root,
          home: const _SoloMateLaunchScreen(),
          onGenerateRoute: SoloRouter(
            _services.session,
            featureBuilders: {SoloRoutes.home: (_) => const _SignedInHome()},
          ).onGenerateRoute,
        ),
      ),
    );
  }
}

class _SoloMateLaunchScreen extends StatelessWidget {
  const _SoloMateLaunchScreen();

  @override
  Widget build(BuildContext context) {
    return OnboardingFlow(
      onGetStarted: () {
        Navigator.of(context).pushReplacement<void, void>(
          MaterialPageRoute<void>(
            builder: (loginContext) => _buildAuthenticationEntry(loginContext),
          ),
        );
      },
    );
  }
}

/// Mutable state shared by the screens of one registration or recovery run.
final class _AuthFlowState {
  OtpChallenge? challenge;
  String? resetToken;
}

Widget _buildAuthenticationEntry(BuildContext loginContext) {
  final services = SoloServicesScope.of(loginContext);
  final repository = _apiConfigured
      ? AuthenticationApiRepository(
          publicApi: services.publicApi,
          session: services.session,
        )
      : null;

  void backToLogin(BuildContext context, String message) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    ScaffoldMessenger.of(loginContext)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // Email-verification OTP screen, used after registration and when an
  // unverified account tries to log in.
  Route<void> verifyEmailRoute(_AuthFlowState flow) {
    return MaterialPageRoute<void>(
      builder: (otpContext) {
        return OtpScreen(
          destination: flow.challenge?.destinationMasked,
          resendAvailableAt: () => flow.challenge?.resendAvailableAt,
          onBack: () {
            Navigator.of(otpContext).pop();
          },
          onVerify: repository == null
              ? null
              : (code) async {
                  final result = await repository.verifyEmail(
                    challengeId: flow.challenge!.challengeId,
                    code: code,
                  );
                  return result.message;
                },
          onResend: repository == null
              ? null
              : () async {
                  final result = await repository.resendOtp(
                    challengeId: flow.challenge!.challengeId,
                  );
                  if (result.value != null) {
                    flow.challenge = result.value;
                  }
                  return result.message;
                },
          onPreviewContinue: () {
            if (repository == null) {
              Navigator.of(otpContext).popUntil((route) => route.isFirst);
              return;
            }
            backToLogin(otpContext, 'Email verified. You can now log in.');
          },
        );
      },
    );
  }

  return LoginScreen(
    loginUseCase: repository == null ? null : LoginUseCase(repository),
    onVerificationRequired: repository == null
        ? null
        : (email) async {
            final flow = _AuthFlowState();
            final result = await repository.resendVerification(email: email);
            if (!loginContext.mounted) return;
            if (result.value == null) {
              ScaffoldMessenger.of(loginContext)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(result.message ?? 'Please try again.'),
                  ),
                );
              return;
            }
            flow.challenge = result.value;
            Navigator.of(loginContext).push(verifyEmailRoute(flow));
          },
    onSignedIn: () {
      Navigator.of(loginContext)
          .pushNamedAndRemoveUntil(SoloRoutes.home, (_) => false);
    },
    onForgotPassword: () {
      final flow = _AuthFlowState();
      Navigator.of(loginContext).push(
        MaterialPageRoute<void>(
          builder: (forgotContext) {
            return ForgotPasswordScreen(
              onBack: () {
                Navigator.of(forgotContext).pop();
              },
              onRequestCode: repository == null
                  ? null
                  : (email) async {
                      final result = await repository.forgotPassword(
                        email: email,
                      );
                      flow.challenge = result.value;
                      return result.message;
                    },
              onPreviewContinue: () {
                Navigator.of(forgotContext).push(
                  MaterialPageRoute<void>(
                    builder: (otpContext) {
                      return OtpScreen(
                        onBack: () {
                          Navigator.of(otpContext).pop();
                        },
                        resendAvailableAt: () =>
                            flow.challenge?.resendAvailableAt,
                        onResend: repository == null
                            ? null
                            : () async {
                                final result = await repository.resendOtp(
                                  challengeId: flow.challenge!.challengeId,
                                );
                                if (result.value != null) {
                                  flow.challenge = result.value;
                                }
                                return result.message;
                              },
                        onVerify: repository == null
                            ? null
                            : (code) async {
                                final result = await repository
                                    .verifyRecoveryOtp(
                                      challengeId: flow.challenge!.challengeId,
                                      code: code,
                                    );
                                flow.resetToken = result.value;
                                return result.message;
                              },
                        onPreviewContinue: () {
                          Navigator.of(otpContext).push(
                            MaterialPageRoute<void>(
                              builder: (resetContext) {
                                return ResetPasswordScreen(
                                  onBack: () {
                                    Navigator.of(resetContext).pop();
                                  },
                                  onReset: repository == null
                                      ? null
                                      : (password, confirm) async {
                                          final result = await repository
                                              .resetPassword(
                                                resetToken: flow.resetToken!,
                                                newPassword: password,
                                                confirmPassword: confirm,
                                              );
                                          return result.message;
                                        },
                                  onPreviewContinue: () {
                                    if (repository == null) {
                                      Navigator.of(resetContext)
                                          .popUntil((route) => route.isFirst);
                                      return;
                                    }
                                    backToLogin(
                                      resetContext,
                                      'Password changed. Log in with your '
                                      'new password.',
                                    );
                                  },
                                );
                              },
                            ),
                          );
                        },
                      );
                    },
                  ),
                );
              },
            );
          },
        ),
      );
    },
    onRegister: () {
      final flow = _AuthFlowState();
      Navigator.of(loginContext).push(
        MaterialPageRoute<void>(
          builder: (registerContext) {
            return RegistrationScreen(
              onLogin: () {
                Navigator.of(registerContext).pop();
              },
              onRegister: repository == null
                  ? null
                  : ({
                      required fullName,
                      required email,
                      required password,
                      required confirmPassword,
                    }) async {
                      final result = await repository.register(
                        fullName: fullName,
                        email: email,
                        password: password,
                        confirmPassword: confirmPassword,
                      );
                      flow.challenge = result.value;
                      return result.message;
                    },
              onRegistrationValidated: () {
                Navigator.of(registerContext).push(verifyEmailRoute(flow));
              },
            );
          },
        ),
      );
    },
  );
}

/// Temporary signed-in landing page until the Home dashboard is routed.
/// Shows the live session identity and lets the traveler sign out locally.
class _SignedInHome extends StatelessWidget {
  const _SignedInHome();

  @override
  Widget build(BuildContext context) {
    final session = SoloSessionScope.of(context);
    final identity = session.identity;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('SoloMate'),
        actions: [
          TextButton(
            key: const Key('home_sign_out'),
            onPressed: () {
              final navigator = Navigator.of(context);
              if (_apiConfigured) {
                // Clears locally at once and revokes the session on the server.
                final services = SoloServicesScope.of(context);
                AuthenticationApiRepository(
                  publicApi: services.publicApi,
                  session: services.session,
                ).logout();
              } else {
                session.clear();
              }
              navigator.pushNamedAndRemoveUntil(SoloRoutes.root, (_) => false);
            },
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Welcome, ${identity?.fullName ?? 'traveler'}',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(
                  'You are signed in as ${identity?.email ?? ''}.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
