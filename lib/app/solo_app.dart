import 'package:flutter/material.dart';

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

class _SoloAppState extends State<SoloApp> {
  final SoloServices _services = SoloServices.disabled();

  @override
  void dispose() {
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
          onGenerateRoute: SoloRouter(_services.session).onGenerateRoute,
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
  return LoginScreen(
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
