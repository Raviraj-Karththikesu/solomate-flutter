import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../view_models/forgot_password_view_model.dart';

/// Password recovery request. Live when [onRequestCode] is supplied;
/// otherwise a UI preview that sends nothing.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    this.viewModel,
    this.onBack,
    this.onPreviewContinue,
    this.onRequestCode,
  });

  final ForgotPasswordViewModel? viewModel;
  final VoidCallback? onBack;

  /// Preview: continue after confirmation. Live: continue after [onRequestCode].
  final VoidCallback? onPreviewContinue;

  /// Live recovery request for an email address. Returns null on success or
  /// a user-facing error.
  final Future<String?> Function(String email)? onRequestCode;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  static const _navy = Color(0xFF0B1231);
  static const _green = Color(0xFF087B50);
  static const _deepGreen = Color(0xFF005D3D);
  static const _cream = Color(0xFFFAF8F1);
  static const _paleGreen = Color(0xFFEAF7EA);

  late final ForgotPasswordViewModel _model;
  late final bool _ownsModel;

  @override
  void initState() {
    super.initState();
    _ownsModel = widget.viewModel == null;
    _model = widget.viewModel ?? ForgotPasswordViewModel();
  }

  @override
  void dispose() {
    if (_ownsModel) _model.dispose();
    super.dispose();
  }

  bool _busy = false;

  void _showMessage(String message) {
    SoloNotice.of(context)
      ..hide()
      ..show(NoticeMessage(content: Text(message)));
  }

  Future<void> _submit() async {
    if (_busy) return;
    final result = _model.submit();

    if (result == ForgotPasswordSubmissionStatus.invalidInput) {
      return;
    }

    if (!mounted) return;

    final requestCode = widget.onRequestCode;
    if (requestCode != null) {
      final email = _model.contact.trim();
      if (!email.contains('@')) {
        // Recovery codes are delivered by email only.
        _showMessage('Enter the email address of your account.');
        return;
      }
      setState(() => _busy = true);
      final error = await requestCode(email);
      if (!mounted) return;
      setState(() => _busy = false);
      if (error != null) {
        _showMessage(error);
        return;
      }
      widget.onPreviewContinue?.call();
      return;
    }

    final continuePreview = widget.onPreviewContinue;

    if (continuePreview == null) {
      SoloNotice.of(context).show(
        const NoticeMessage(kind: NoticeKind.error, content: Text('Recovery preview is not connected yet.')),
      );
      return;
    }

    showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Frontend Preview'),
        content: const Text(
          'No reset email or OTP will be sent. '
          'Continue to the Recovery OTP preview?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const AppText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const AppText('Continue Preview'),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed == true && mounted) {
        continuePreview();
      }
    });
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
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 88,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 52,
                                  ),
                                  child: Image.asset(
                                    'assets/branding/logo/solomate_logo_transparent.png',
                                    fit: BoxFit.contain,
                                    semanticLabel: 'SoloMate',
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            const Text(
                                              'SoloMate',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                  ),
                                ),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: IconButton(
                                    tooltip: 'Back',
                                    onPressed: widget.onBack,
                                    icon: const Icon(
                                      Icons.arrow_back_ios_new_rounded,
                                      color: _navy,
                                      size: 19,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: AspectRatio(
                              aspectRatio: 1.5,
                              child: Image.asset(
                                'assets/authentication/forgot_lighthouse_transparent.png',
                                fit: BoxFit.contain,
                                semanticLabel: 'Lighthouse at sunset',
                                errorBuilder: (context, error, stackTrace) =>
                                    const ColoredBox(
                                      color: _paleGreen,
                                      child: Center(
                                        child: Icon(
                                          Icons.lightbulb_outline,
                                          color: _green,
                                          size: 60,
                                        ),
                                      ),
                                    ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 22),
                            child: AppText(
                              'Forgot Password?',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _navy,
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 33),
                            child: AppText(
                              "No worries! Enter your registered email or mobile number and we'll send you a password reset link / OTP.",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _navy,
                                fontSize: 16,
                                height: 1.45,
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 23),
                            child: TextFormField(
                              key: const Key('forgot_contact'),
                              onChanged: _model.updateContact,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _submit(),
                              decoration: InputDecoration(
                                hint: AppText('Email or Mobile Number'),
                                hintStyle: const TextStyle(
                                  fontSize: 15,
                                  color: _navy,
                                ),
                                errorText: _model.contactError,
                                prefixIcon: const Icon(
                                  Icons.mail_outline,
                                  color: _green,
                                ),
                                filled: true,
                                fillColor: Colors.white,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                  horizontal: 14,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(28),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFD7DBDD),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(28),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFD7DBDD),
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(28),
                                  borderSide: const BorderSide(
                                    color: _green,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 23),
                            child: SizedBox(
                              height: 54,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(30),
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [_green, _deepGreen],
                                  ),
                                ),
                                child: TextButton(
                                  key: const Key('forgot_send'),
                                  onPressed: _busy ? null : _submit,
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AppText(
                                        'Send Reset Link',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      SizedBox(width: 12),
                                      Icon(Icons.arrow_forward, size: 21),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 23),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: _paleGreen,
                                borderRadius: BorderRadius.circular(19),
                              ),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 17,
                                  vertical: 17,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline_rounded,
                                      color: _green,
                                      size: 27,
                                    ),
                                    SizedBox(width: 14),
                                    Expanded(
                                      child: AppText(
                                        'You will receive a link or OTP to reset your password.',
                                        style: TextStyle(
                                          color: _navy,
                                          fontSize: 14,
                                          height: 1.45,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 24),
                        child: Image.asset(
                          'assets/authentication/bottom_landscape_transparent.png',
                          width: double.infinity,
                          fit: BoxFit.fitWidth,
                          alignment: Alignment.bottomCenter,
                          excludeFromSemantics: true,
                          errorBuilder: (context, error, stackTrace) =>
                              const SizedBox(height: 130),
                        ),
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
