import 'package:flutter/material.dart';

import '../core/config/api_config.dart';
import '../features/authentication/application/use_cases/login_use_case.dart';
import '../features/authentication/infrastructure/repositories/authentication_api_repository.dart';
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

class _SoloAppState extends State<SoloApp> {
  final SoloServices _services = _createServices();
  final ThemeController _theme = ThemeController();

  @override
  void dispose() {
    _theme.dispose();
    _services.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SoloServicesScope(
      services: _services,
      child: SoloSessionScope(
        session: _services.session,
        child: ListenableBuilder(
          listenable: _theme,
          builder: (context, _) => MaterialApp(
            title: 'SoloMate',
            debugShowCheckedModeBanner: false,
            theme: SoloTheme.light,
            darkTheme: SoloTheme.dark,
            themeMode: _theme.mode,
            initialRoute: SoloRoutes.root,
            home: const _SoloMateLaunchScreen(),
            onGenerateRoute: SoloRouter(
              _services.session,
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

Widget _buildAuthenticationEntry(BuildContext loginContext) {
  final services = SoloServicesScope.of(loginContext);

  return LoginScreen(
    loginUseCase: _apiConfigured
        ? LoginUseCase(
            AuthenticationApiRepository(
              publicApi: services.publicApi,
              session: services.session,
            ),
          )
        : null,
    onSignedIn: () {
      Navigator.of(loginContext)
          .pushNamedAndRemoveUntil(SoloRoutes.home, (_) => false);
    },
    onForgotPassword: () {
      Navigator.of(loginContext).push(
        MaterialPageRoute<void>(
          builder: (forgotContext) {
            return ForgotPasswordScreen(
              onBack: () {
                Navigator.of(forgotContext).pop();
              },
              onPreviewContinue: () {
                Navigator.of(forgotContext).push(
                  MaterialPageRoute<void>(
                    builder: (otpContext) {
                      return OtpScreen(
                        onBack: () {
                          Navigator.of(otpContext).pop();
                        },
                        onPreviewContinue: () {
                          Navigator.of(otpContext).push(
                            MaterialPageRoute<void>(
                              builder: (resetContext) {
                                return ResetPasswordScreen(
                                  onBack: () {
                                    Navigator.of(resetContext).pop();
                                  },
                                  onPreviewContinue: () {
                                    Navigator.of(resetContext)
                                        .popUntil((route) => route.isFirst);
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
      Navigator.of(loginContext).push(
        MaterialPageRoute<void>(
          builder: (registerContext) {
            return RegistrationScreen(
              onLogin: () {
                Navigator.of(registerContext).pop();
              },
              onRegistrationValidated: () {
                Navigator.of(registerContext).push(
                  MaterialPageRoute<void>(
                    builder: (otpContext) {
                      return OtpScreen(
                        onBack: () {
                          Navigator.of(otpContext).pop();
                        },
                        onPreviewContinue: () {
                          Navigator.of(otpContext)
                              .popUntil((route) => route.isFirst);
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
}

/// Ends the traveler session and returns straight to sign-in (a returning
/// traveler has already seen onboarding).
void _signOut(BuildContext context) {
  SoloSessionScope.of(context).clear();
  Navigator.of(context).pushAndRemoveUntil<void>(
    MaterialPageRoute<void>(
      builder: (loginContext) => _buildAuthenticationEntry(loginContext),
    ),
    (_) => false,
  );
}
