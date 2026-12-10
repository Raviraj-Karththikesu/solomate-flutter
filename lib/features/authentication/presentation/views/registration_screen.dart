import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../widgets/google_logo.dart';

import 'package:flutter/services.dart';

import '../view_models/registration_view_model.dart';

/// Standalone feature UI; does not modify shared navigation or auth session.
class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({
    super.key,
    this.viewModel,
    this.onLogin,
    this.onRegistrationValidated,
    this.onRegister,
  });
  final RegistrationViewModel? viewModel;
  final VoidCallback? onLogin;

  /// Called after a valid form; when [onRegister] is set, only after it succeeds.
  final VoidCallback? onRegistrationValidated;

  /// Live registration. Returns null on success or a user-facing error.
  final Future<String?> Function({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
  })?
  onRegister;

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  static const _navy = Color(0xFF0B1231);
  static const _green = Color(0xFF087B50);
  static const _deepGreen = Color(0xFF005D3D);
  static const _cream = Color(0xFFFAF8F1);
  late final RegistrationViewModel _model;
  late final bool _ownsModel;

  @override
  void initState() {
    super.initState();
    _ownsModel = widget.viewModel == null;
    _model = widget.viewModel ?? RegistrationViewModel();
  }

  @override
  void dispose() {
    if (_ownsModel) _model.dispose();
    super.dispose();
  }

  InputDecoration _decoration(
    String hint,
    IconData icon, {
    String? error,
    Widget? suffix,
  }) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(26),
      borderSide: const BorderSide(color: Color(0xFFD7DBDD)),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 15, color: _navy),
      errorText: error,
      prefixIcon: Icon(icon, color: _green, size: 21),
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 14),
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(26),
        borderSide: const BorderSide(color: _green, width: 1.5),
      ),
    );
  }

  bool _busy = false;

  Future<void> _submit() async {
    if (_busy) return;
    final result = _model.submit();

    if (result == RegistrationSubmissionStatus.unavailable) {
      final register = widget.onRegister;
      if (register != null) {
        setState(() => _busy = true);
        final error = await register(
          fullName: _model.fullName.trim(),
          email: _model.email.trim(),
          password: _model.password,
          confirmPassword: _model.confirmPassword,
        );
        if (!mounted) return;
        setState(() => _busy = false);
        if (error != null) {
          SoloNotice.of(context)
            ..hide()
            ..show(NoticeMessage(kind: NoticeKind.error, content: Text(error)));
          return;
        }
      }

      final callback = widget.onRegistrationValidated;

      if (callback != null) {
        callback();
        return;
      }

      SoloNotice.of(context).show(
        const NoticeMessage(kind: NoticeKind.error, content: Text('Registration is not connected yet.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _model,
          builder: (context, _) => LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 440,
                    minHeight: constraints.maxHeight,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 88,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 48,
                              ),
                              child: Image.asset(
                                'assets/branding/logo/solomate_logo_transparent.png',
                                fit: BoxFit.contain,
                                semanticLabel: 'SoloMate',
                                errorBuilder: (context, error, stackTrace) =>
                                    const Center(child: Text('SoloMate')),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: IconButton(
                                tooltip: 'Back',
                                onPressed: () {
                                  Navigator.of(context).maybePop();
                                },
                                icon: const Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  color: _navy,
                                  size: 20,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 21),
                        child: Image.asset(
                          'assets/authentication/registration_traveler_transparent.png',
                          height: 165,
                          width: double.infinity,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) =>
                              const SizedBox(
                                height: 165,
                                child: ColoredBox(color: Color(0xFFE0F1E7)),
                              ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const AppText(
                              'Create Account',
                              style: TextStyle(
                                color: _navy,
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 3),
                            const AppText(
                              'Join SoloMate and start your solo travel journey',
                              style: TextStyle(color: _navy, fontSize: 16),
                            ),
                            const SizedBox(height: 15),
                            TextFormField(
                              key: const Key('registration_name'),
                              onChanged: _model.updateFullName,
                              textCapitalization: TextCapitalization.words,
                              autofillHints: const [AutofillHints.name],
                              decoration: _decoration(
                                'Full Name',
                                Icons.person_outline,
                                error: _model.fullNameError,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              key: const Key('registration_email'),
                              onChanged: _model.updateEmail,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              decoration: _decoration(
                                'Email Address',
                                Icons.mail_outline,
                                error: _model.emailError,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              key: const Key('registration_mobile'),
                              onChanged: _model.updateMobile,
                              keyboardType: TextInputType.phone,
                              maxLength: 9,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration:
                                  _decoration(
                                    'Mobile Number',
                                    Icons.phone_outlined,
                                    error: _model.mobileError,
                                  ).copyWith(
                                    counterText: '',
                                    prefixIcon: const SizedBox(
                                      width: 112,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SizedBox(width: 12),
                                          Icon(
                                            Icons.phone_outlined,
                                            color: _green,
                                            size: 19,
                                          ),
                                          SizedBox(width: 8),
                                          Text(
                                            '+94',
                                            style: TextStyle(
                                              color: _navy,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          Icon(
                                            Icons.keyboard_arrow_down,
                                            color: _green,
                                            size: 16,
                                          ),
                                          SizedBox(width: 6),
                                          SizedBox(
                                            height: 18,
                                            child: VerticalDivider(
                                              width: 1,
                                              thickness: 1,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    prefixIconConstraints: const BoxConstraints(
                                      minWidth: 112,
                                      minHeight: 40,
                                    ),
                                  ),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              key: const Key('registration_password'),
                              onChanged: _model.updatePassword,
                              obscureText: !_model.passwordVisible,
                              decoration: _decoration(
                                'Password',
                                Icons.lock_outline,
                                error: _model.passwordError,
                                suffix: IconButton(
                                  key: const Key(
                                    'registration_password_visibility',
                                  ),
                                  tooltip: 'Toggle password visibility',
                                  onPressed: _model.togglePasswordVisibility,
                                  icon: Icon(
                                    _model.passwordVisible
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: _navy,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              key: const Key('registration_confirm_password'),
                              onChanged: _model.updateConfirmPassword,
                              obscureText: !_model.confirmPasswordVisible,
                              decoration: _decoration(
                                'Confirm Password',
                                Icons.lock_outline,
                                error: _model.confirmPasswordError,
                                suffix: IconButton(
                                  key: const Key(
                                    'registration_confirm_visibility',
                                  ),
                                  tooltip: 'Toggle confirm password visibility',
                                  onPressed:
                                      _model.toggleConfirmPasswordVisibility,
                                  icon: Icon(
                                    _model.confirmPasswordVisible
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: _navy,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                Checkbox(
                                  key: const Key('registration_terms'),
                                  value: _model.acceptedTerms,
                                  activeColor: _green,
                                  onChanged: _model.setAcceptedTerms,
                                  visualDensity: VisualDensity.compact,
                                ),
                                Expanded(
                                  child: RichText(
                                    text: TextSpan(
                                      style: TextStyle(
                                        color: _navy,
                                        fontSize: 13,
                                        height: 1.4,
                                      ),
                                      children: [
                                        TextSpan(text: 'I agree to the '),
                                        TextSpan(
                                          text: 'Terms & Conditions',
                                          style: TextStyle(
                                            color: _green,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        TextSpan(text: ' and '),
                                        TextSpan(
                                          text: 'Privacy Policy',
                                          style: TextStyle(
                                            color: _green,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (_model.termsError != null)
                              Text(
                                _model.termsError!,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.red,
                                ),
                              ),
                            const SizedBox(height: 9),
                            SizedBox(
                              height: 54,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [_green, _deepGreen],
                                  ),
                                  borderRadius: BorderRadius.circular(28),
                                ),
                                child: FilledButton(
                                  key: const Key('registration_submit'),
                                  onPressed: _busy ? null : _submit,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AppText(
                                        'Register',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      SizedBox(width: 12),
                                      Icon(Icons.arrow_forward_rounded),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Row(
                              children: [
                                Expanded(child: Divider()),
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 8),
                                  child: AppText(
                                    'or continue with',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: _navy,
                                    ),
                                  ),
                                ),
                                Expanded(child: Divider()),
                              ],
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: null,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(46),
                                disabledForegroundColor: _navy,
                                side: const BorderSide(
                                  color: Color(0xFFD7DBDD),
                                ),
                              ),
                              icon: const GoogleLogo(),
                              label: const AppText('Continue with Google'),
                            ),
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const AppText(
                                  'Already have an account?',
                                  style: TextStyle(fontSize: 12, color: _navy),
                                ),
                                TextButton(
                                  onPressed: widget.onLogin,
                                  child: const AppText(
                                    'Log In',
                                    style: TextStyle(
                                      color: _deepGreen,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Image.asset(
                        'assets/authentication/bottom_landscape_transparent.png',
                        width: double.infinity,
                        height: 130,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) =>
                            const SizedBox(height: 130),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
