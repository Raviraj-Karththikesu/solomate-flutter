import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../widgets/google_logo.dart';

import '../../application/use_cases/google_login_use_case.dart';
import '../../application/use_cases/login_use_case.dart';
import '../../domain/entities/login_result.dart';
import '../view_models/login_view_model.dart';

// Feature-only visual implementation. No shared theme, routes, assets,
// pubspec, or authentication-session infrastructure is changed.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.viewModel,
    this.onForgotPassword,
    this.onRegister,
    this.onSignedIn,
    this.onVerificationRequired,
    this.loginUseCase,
    this.googleLoginUseCase,
  });

  final LoginViewModel? viewModel;
  final VoidCallback? onForgotPassword;
  final VoidCallback? onRegister;

  /// Called after the session store accepted a live traveler session.
  final VoidCallback? onSignedIn;

  /// Offered when live sign-in fails because the email is not verified yet.
  final void Function(String email)? onVerificationRequired;

  /// Used when [viewModel] is not supplied; null keeps sign-in disconnected.
  final LoginUseCase? loginUseCase;

  /// Enables "Continue with Google" when this build has a Google client ID.
  final GoogleLoginUseCase? googleLoginUseCase;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _navy = Color(0xFF0B1231);
  static const _green = Color(0xFF087B50);
  static const _deepGreen = Color(0xFF005D3D);
  static const _cream = Color(0xFFFAF8F1);

  late final LoginViewModel _viewModel;
  late final bool _ownsViewModel;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel =
        widget.viewModel ??
        LoginViewModel(
          loginUseCase: widget.loginUseCase,
          googleLoginUseCase: widget.googleLoginUseCase,
        );
  }

  @override
  void dispose() {
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  Future<void> _submitGoogle() async {
    final status = await _viewModel.submitGoogle();
    if (!mounted) return;
    if (status == LoginSubmissionStatus.success) {
      widget.onSignedIn?.call();
    }
  }

  Future<void> _submit() async {
    final status = await _viewModel.submit();
    if (!mounted) return;
    if (status == LoginSubmissionStatus.success) {
      widget.onSignedIn?.call();
      return;
    }
    final verify = widget.onVerificationRequired;
    if (status == LoginSubmissionStatus.failure &&
        _viewModel.failureReason == LoginFailureReason.verificationRequired &&
        verify != null) {
      final email = _viewModel.identifier.trim();
      SoloNotice.of(context)
        ..hide()
        ..show(
          NoticeMessage(kind: NoticeKind.warning, 
            content: Text(
              _viewModel.message ?? 'Please verify your email first.',
            ),
            action: NoticeAction(
              label: 'Verify email',
              onPressed: () { if (mounted) verify(email); },
            ),
          ),
        );
      return;
    }
    if (status == LoginSubmissionStatus.failure ||
        status == LoginSubmissionStatus.unavailable) {
      SoloNotice.of(context).show(
        NoticeMessage(kind: NoticeKind.error, content: Text(_viewModel.message ?? 'Unable to sign in.')),
      );
    }
  }

  InputDecoration _fieldDecoration({
    required String hint,
    required IconData icon,
    String? error,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: appText(context, hint),
      hintStyle: const TextStyle(color: Color(0xFF404657), fontSize: 15),
      prefixIcon: Icon(icon, color: _green, size: 22),
      suffixIcon: suffix,
      errorText: error,
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: const BorderSide(color: Color(0xFFD5D9DD)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: const BorderSide(color: _green, width: 1.5),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: const BorderSide(color: Color(0xFFD5D9DD)),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _viewModel,
          builder: (context, _) => LayoutBuilder(
            builder: (context, constraints) {
              final heroHeight = (constraints.maxHeight * 0.15)
                  .clamp(70.0, 130.0)
                  .toDouble();

              return SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 440,
                      minHeight: constraints.maxHeight,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 10),
                            const SizedBox(
                              height: 110,
                              child: _SoloMateBrand(),
                            ),
                            const SizedBox(height: 7),
                            SizedBox(
                              height: heroHeight,
                              child: const _MountainHero(),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const AppText(
                                    'Welcome Back',
                                    style: TextStyle(
                                      fontSize: 26,
                                      height: 1.12,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.9,
                                      color: _navy,
                                    ),
                                  ),
                                  const SizedBox(height: 9),
                                  const AppText(
                                    'Continue your solo travel journey',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: _navy,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    key: const Key('login_identifier'),
                                    enabled: !_viewModel.isLoading,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    autofillHints: const [
                                      AutofillHints.username,
                                    ],
                                    onChanged: _viewModel.updateIdentifier,
                                    decoration: _fieldDecoration(
                                      hint: 'Email or Username',
                                      icon: Icons.mail_outline_rounded,
                                      error: _viewModel.identifierError,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextFormField(
                                    key: const Key('login_password'),
                                    enabled: !_viewModel.isLoading,
                                    obscureText: !_viewModel.passwordVisible,
                                    textInputAction: TextInputAction.done,
                                    autofillHints: const [
                                      AutofillHints.password,
                                    ],
                                    onChanged: _viewModel.updatePassword,
                                    onFieldSubmitted: (_) {
                                      if (!_viewModel.isLoading) _submit();
                                    },
                                    decoration: _fieldDecoration(
                                      hint: 'Password',
                                      icon: Icons.lock_outline_rounded,
                                      error: _viewModel.passwordError,
                                      suffix: IconButton(
                                        key: const Key('login_visibility'),
                                        tooltip: _viewModel.passwordVisible
                                            ? 'Hide password'
                                            : 'Show password',
                                        onPressed: _viewModel.isLoading
                                            ? null
                                            : _viewModel
                                                  .togglePasswordVisibility,
                                        icon: Icon(
                                          _viewModel.passwordVisible
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                          color: _navy,
                                          size: 22,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: widget.onForgotPassword,
                                      style: TextButton.styleFrom(
                                        foregroundColor: _deepGreen,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 8,
                                        ),
                                      ),
                                      child: const AppText(
                                        'Forgot Password?',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    height: 54,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [_green, _deepGreen],
                                        ),
                                        borderRadius: BorderRadius.circular(30),
                                      ),
                                      child: FilledButton(
                                        key: const Key('login_submit'),
                                        onPressed: _viewModel.isLoading
                                            ? null
                                            : _submit,
                                        style: FilledButton.styleFrom(
                                          backgroundColor: Colors.transparent,
                                          disabledBackgroundColor:
                                              Colors.transparent,
                                          shadowColor: Colors.transparent,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              30,
                                            ),
                                          ),
                                        ),
                                        child: _viewModel.isLoading
                                            ? const SizedBox(
                                                width: 22,
                                                height: 22,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: Colors.white,
                                                    ),
                                              )
                                            : const Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  AppText(
                                                    'Log In',
                                                    style: TextStyle(
                                                      fontSize: 18,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                  SizedBox(width: 16),
                                                  Icon(
                                                    Icons.arrow_forward_rounded,
                                                  ),
                                                ],
                                              ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  const Row(
                                    children: [
                                      Expanded(
                                        child: Divider(
                                          color: Color(0xFFD9DDE0),
                                        ),
                                      ),
                                      Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        child: AppText(
                                          'or continue with',
                                          style: TextStyle(fontSize: 13),
                                        ),
                                      ),
                                      Expanded(
                                        child: Divider(
                                          color: Color(0xFFD9DDE0),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    height: 48,
                                    child: OutlinedButton(
                                      key: const Key('login_google'),
                                      // Live only when this build has a Google
                                      // client ID; the backend verifies the token.
                                      onPressed:
                                          _viewModel.googleAvailable &&
                                              !_viewModel.isLoading
                                          ? _submitGoogle
                                          : null,
                                      style: OutlinedButton.styleFrom(
                                        disabledForegroundColor: _navy,
                                        side: const BorderSide(
                                          color: Color(0xFFD5D9DD),
                                        ),
                                        backgroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            30,
                                          ),
                                        ),
                                      ),
                                      child: const FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            GoogleLogo(),
                                            SizedBox(width: 8),
                                            AppText(
                                              'Continue with Google',
                                              textAlign: TextAlign.center,
                                              maxLines: 1,
                                              softWrap: false,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (_viewModel.googleHint != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                        _viewModel.googleHint!,
                                        key: const Key('login_google_hint'),
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF5B6470),
                                        ),
                                      ),
                                    ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      const AppText(
                                        "Don't have an account?",
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: _navy,
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: widget.onRegister,
                                        style: TextButton.styleFrom(
                                          foregroundColor: _deepGreen,
                                        ),
                                        child: const AppText(
                                          'Register',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: _MountainFooter(),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// Asset registration in pubspec.yaml requires Project Lead approval.
// Assets are sourced from the user's supplied visual reference.
class _SoloMateBrand extends StatelessWidget {
  const _SoloMateBrand();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Image.asset(
        'assets/branding/logo/solomate_logo_transparent.png',
        width: 220,
        height: 110,
        fit: BoxFit.contain,
        semanticLabel: 'SoloMate',
        errorBuilder: (context, error, stackTrace) => const Text(
          'SoloMate',
          style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900),
        ),
      ),
    );
  }
}

class _MountainHero extends StatelessWidget {
  const _MountainHero();

  @override
  Widget build(BuildContext context) {
    // Transparent scenic hero preserves its natural proportions.
    // Keep the original image aspect ratio.
    return Image.asset(
      'assets/authentication/login_mountains_transparent.png',
      fit: BoxFit.contain,
      width: double.infinity,
      errorBuilder: (context, error, stackTrace) => const ColoredBox(
        color: Color(0xFFE0F1E7),
        child: Center(child: Icon(Icons.landscape, color: Color(0xFF087B50))),
      ),
    );
  }
}

class _MountainFooter extends StatelessWidget {
  const _MountainFooter();

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/authentication/bottom_landscape_transparent.png',
      width: double.infinity,
      fit: BoxFit.fitWidth,
      alignment: Alignment.bottomCenter,
      errorBuilder: (context, error, stackTrace) =>
          const ColoredBox(color: Color(0xFFCBF0DC)),
    );
  }
}
