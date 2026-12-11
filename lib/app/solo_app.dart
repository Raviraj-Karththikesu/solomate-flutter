import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import '../core/localization/app_language.dart';

import '../core/auth/session_vault.dart';
import '../core/location/location_access.dart';
import '../core/network/offline_banner.dart';
import '../core/config/api_config.dart';
import '../features/onboarding/presentation/permissions_screen.dart';
import '../features/authentication/application/session_keep_alive.dart';
import '../features/authentication/application/use_cases/google_login_use_case.dart';
import '../features/authentication/infrastructure/google_id_token_provider.dart';
import '../features/authentication/application/use_cases/login_use_case.dart';
import '../features/authentication/domain/entities/auth_flow_models.dart';
import '../features/authentication/infrastructure/repositories/authentication_api_repository.dart';
import '../shared/widgets/api_image.dart';
import '../shared/services/solo_services.dart';
import '../features/onboarding/presentation/onboarding_flow.dart';
import '../features/authentication/presentation/views/login_screen.dart';
import '../features/authentication/presentation/views/registration_screen.dart';
import '../features/authentication/presentation/views/otp_screen.dart';
import '../features/authentication/presentation/views/forgot_password_screen.dart';
import '../features/authentication/presentation/views/reset_password_screen.dart';
import 'solo_services_scope.dart';
import 'solo_shell.dart';
import '../core/auth/solo_session_scope.dart';
import '../core/routing/solo_router.dart';
import '../core/theme/solo_colors.dart';
import '../core/theme/solo_theme.dart';
import '../core/theme/theme_controller.dart';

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

/// Saved sign-in and one-time flags (encrypted on the device).
final SessionVault _vault = createDeviceSessionVault();
const _onboardingSeenFlag = 'onboarding-seen';
const _permissionsAskedFlag = 'permissions-asked';

/// What the launch screen needs to decide where to go.
final class _Startup {
  const _Startup({required this.signedIn, required this.onboardingSeen});
  final bool signedIn;
  final bool onboardingSeen;
}

/// Opens the signed-in app, showing the one-time permissions screen first.
Future<void> _enterSignedInApp(NavigatorState navigator) async {
  if (await _vault.readFlag(_permissionsAskedFlag)) {
    navigator.pushNamedAndRemoveUntil(SoloRoutes.home, (_) => false);
    return;
  }
  navigator.pushAndRemoveUntil<void>(
    MaterialPageRoute<void>(
      builder: (permissionsContext) => PermissionsScreen(
        onDone: () {
          _vault.writeFlag(_permissionsAskedFlag);
          Navigator.of(
            permissionsContext,
          ).pushNamedAndRemoveUntil(SoloRoutes.home, (_) => false);
        },
      ),
    ),
    (_) => false,
  );
}

class _SoloAppState extends State<SoloApp> {
  final SoloServices _services = _createServices();
  final ThemeController _theme = ThemeController();
  final AppLanguageController _language = AppLanguageController();
  SessionKeepAlive? _keepAlive;
  SessionVaultSync? _vaultSync;
  late final Future<_Startup> _startup = _start();

  @override
  void initState() {
    super.initState();
    if (_apiConfigured) {
      final repository = AuthenticationApiRepository(
        publicApi: _services.publicApi,
        session: _services.session,
      );
      // Expired access tokens are renewed on demand before a request.
      _services.session.renew = repository.refreshSession;
      _keepAlive = SessionKeepAlive(
        session: _services.session,
        repository: repository,
      );
    }
  }

  /// Restores the sign-in saved on this device, renewing it if needed.
  Future<_Startup> _start() async {
    final onboardingSeen = await _vault.readFlag(_onboardingSeenFlag);
    if (_apiConfigured) {
      final saved = await _vault.readSession();
      final restored = saved != null && _services.session.restore(saved);
      // From here on, every sign-in, renewal and sign-out is mirrored.
      _vaultSync = SessionVaultSync(_services.session, _vault);
      if (restored && _services.session.accessTokenForRequest() == null) {
        // Offline is fine: the session stays and renews on the next request.
        await _services.session.freshAccessToken().timeout(
          const Duration(seconds: 8),
          onTimeout: () => null,
        );
      }
    }
    return _Startup(
      signedIn: _services.session.isAuthenticated,
      onboardingSeen: onboardingSeen,
    );
  }

  @override
  void dispose() {
    _vaultSync?.dispose();
    _keepAlive?.dispose();
    _theme.dispose();
    _language.dispose();
    _services.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ApiImageAuth.token = _services.session.accessTokenForRequest;
    return SoloServicesScope(
      services: _services,
      child: SoloSessionScope(
        session: _services.session,
        child: AppLanguageScope(
          controller: _language,
          child: ListenableBuilder(
          listenable: Listenable.merge([_theme, _language]),
          builder: (context, _) => MaterialApp(
            title: 'SoloMate',
            locale: _language.value,
            supportedLocales: AppLanguageController.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            debugShowCheckedModeBanner: false,
            theme: SoloTheme.light,
            darkTheme: SoloTheme.dark,
            // Onboarding and sign-in keep the light illustrated design; the
            // traveler's Light/Dark/System choice applies once signed in.
            themeMode: _services.session.isAuthenticated
                ? _theme.mode
                : ThemeMode.light,
            builder: (context, child) => SoloColorsScope(
              child: SoloNoticeHost(
                child: OfflineBanner(child: child ?? const SizedBox.shrink()),
              ),
            ),
            navigatorKey: soloNavigatorKey,
            initialRoute: SoloRoutes.root,
            home: _SoloMateLaunchScreen(startup: _startup),
            onGenerateRoute: SoloRouter(
              _services.session,
              onSessionEnded: _sessionEnded,
              featureBuilders: {
                for (final route in SoloRoutes.protectedRoutes.keys)
                  route: (context) => SoloShell(
                    initialRoute: route,
                    themeController: _theme,
                    onSignOut: () {
                      _theme.setMode(ThemeMode.system);
                      _signOut(context);
                    },
                  ),
              },
            ).onGenerateRoute,
          ),
          ),
        ),
      ),
    );
  }
}

/// Signed in on this device → straight into the app. Otherwise onboarding
/// the first time, and the sign-in screen after that.
class _SoloMateLaunchScreen extends StatefulWidget {
  const _SoloMateLaunchScreen({required this.startup});

  final Future<_Startup> startup;

  @override
  State<_SoloMateLaunchScreen> createState() => _SoloMateLaunchScreenState();
}

class _SoloMateLaunchScreenState extends State<_SoloMateLaunchScreen> {
  bool _showOnboarding = false;

  @override
  void initState() {
    super.initState();
    widget.startup.then((startup) {
      if (!mounted) return;
      if (startup.signedIn) {
        _enterSignedInApp(Navigator.of(context));
      } else if (startup.onboardingSeen) {
        _openSignIn();
      } else {
        setState(() => _showOnboarding = true);
      }
    });
  }

  void _openSignIn() {
    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (loginContext) => _buildAuthenticationEntry(loginContext),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_showOnboarding) {
      return const SoloSplashScreen();
    }
    return OnboardingFlow(
      onGetStarted: () {
        _vault.writeFlag(_onboardingSeenFlag);
        _openSignIn();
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
    SoloNotice.of(loginContext)
      ..hide()
      ..show(NoticeMessage(content: Text(message)));
  }

  Widget emailLinkScreen(
    BuildContext context,
    _AuthFlowState flow, {
    required bool recovery,
  }) {
    return Scaffold(
      appBar: AppBar(title: const AppText('Check your email')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              recovery
                  ? 'If your account is eligible, open the link in your latest SoloMate email and choose a new password.'
                  : 'Open the link in your latest SoloMate email and select Verify email.',
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
              child: const AppText('Return to login'),
            ),
            TextButton(
              onPressed: () async {
                final result = await repository!.resendOtp(
                  challengeId: flow.challenge!.challengeId,
                );
                if (!context.mounted) return;
                if (result.value != null) flow.challenge = result.value;
                SoloNotice.of(context).show(
                  NoticeMessage(
                    content: Text(
                      result.message ?? 'Check your email for the latest link.',
                    ),
                  ),
                );
              },
              child: const AppText('Resend link'),
            ),
          ],
        ),
      ),
    );
  }

  // Email-verification OTP screen, used after registration and when an
  // unverified account tries to log in.
  Route<void> verifyEmailRoute(_AuthFlowState flow) {
    return MaterialPageRoute<void>(
      builder: (otpContext) {
        if (flow.challenge?.usesEmailLink == true) {
          return emailLinkScreen(otpContext, flow, recovery: false);
        }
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
    googleLoginUseCase: repository == null
        ? null
        : GoogleLoginUseCase(repository, PlatformGoogleIdTokenProvider()),
    onVerificationRequired: repository == null
        ? null
        : (email) async {
            final flow = _AuthFlowState();
            final result = await repository.resendVerification(email: email);
            if (!loginContext.mounted) return;
            if (result.value == null) {
              SoloNotice.of(loginContext)
                ..hide()
                ..show(
                  NoticeMessage(kind: NoticeKind.error, 
                    content: Text(result.message ?? 'Please try again.'),
                  ),
                );
              return;
            }
            flow.challenge = result.value;
            Navigator.of(loginContext).push(verifyEmailRoute(flow));
          },
    onSignedIn: () {
      _enterSignedInApp(Navigator.of(loginContext));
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
                      if (flow.challenge?.usesEmailLink == true) {
                        return emailLinkScreen(
                          otpContext,
                          flow,
                          recovery: true,
                        );
                      }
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

/// The session ended on its own (expired, revoked or account suspended):
/// back to sign-in with a short explanation, instead of a dead end.
void _sessionEnded(BuildContext context) {
  final navigator = Navigator.of(context);
  final messenger = SoloNotice.maybeOf(context);
  messenger?.clear();
  navigator.pushAndRemoveUntil<void>(
    MaterialPageRoute<void>(
      builder: (loginContext) => _buildAuthenticationEntry(loginContext),
    ),
    (_) => false,
  );
  messenger
    ?..hide()
    ..show(
      const NoticeMessage(kind: NoticeKind.warning, 
        content: Text('You have been signed out. Please sign in again.'),
      ),
    );
}

/// Ends the traveler session and returns straight to sign-in (a returning
/// traveler has already seen onboarding). With a connected backend the session
/// is also revoked on the server; the local session is cleared at once either way.
void _signOut(BuildContext context) {
  final services = SoloServicesScope.of(context);
  final navigator = Navigator.of(context);
  SoloNotice.maybeOf(context)?.clear();

  if (_apiConfigured) {
    AuthenticationApiRepository(
      publicApi: services.publicApi,
      session: services.session,
    ).logout();
  } else {
    services.session.clear();
  }

  navigator.pushAndRemoveUntil<void>(
    MaterialPageRoute<void>(
      builder: (loginContext) => _buildAuthenticationEntry(loginContext),
    ),
    (_) => false,
  );
}
