import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../view_models/reset_password_view_model.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({
    super.key,
    this.viewModel,
    this.onBack,
    this.onPreviewContinue,
    this.onReset,
  });

  final ResetPasswordViewModel? viewModel;
  final VoidCallback? onBack;

  /// Preview: continue after confirmation. Live: continue after [onReset].
  final VoidCallback? onPreviewContinue;

  /// Live password reset. Returns null on success or a user-facing error.
  final Future<String?> Function(String password, String confirmPassword)?
  onReset;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  static const _navy = Color(0xFF0B1231);
  static const _green = Color(0xFF087B50);
  static const _deepGreen = Color(0xFF005D3D);
  static const _cream = Color(0xFFFAF8F1);
  static const _paleGreen = Color(0xFFE8F3E7);

  late final ResetPasswordViewModel _model;
  late final bool _ownsModel;

  @override
  void initState() {
    super.initState();
    _ownsModel = widget.viewModel == null;
    _model = widget.viewModel ?? ResetPasswordViewModel();
  }

  @override
  void dispose() {
    if (_ownsModel) _model.dispose();
    super.dispose();
  }

  bool _busy = false;

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();

    final result = _model.submit();

    if (result != ResetPasswordSubmissionStatus.unavailable || !mounted) {
      return;
    }

    final reset = widget.onReset;
    if (reset != null) {
      setState(() => _busy = true);
      final error = await reset(_model.password, _model.confirmPassword);
      if (!mounted) return;
      setState(() => _busy = false);
      if (error != null) {
        SoloNotice.of(context)
          ..hide()
          ..show(NoticeMessage(kind: NoticeKind.error, content: Text(error)));
        return;
      }
      widget.onPreviewContinue?.call();
      return;
    }

    final continuePreview = widget.onPreviewContinue;

    if (continuePreview == null) {
      SoloNotice.of(context)
        ..hide()
        ..show(
          const NoticeMessage(kind: NoticeKind.error, content: Text('Password reset is not connected yet.')),
        );
      return;
    }

    showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Frontend Preview'),
        content: const Text(
          'No password has been changed. '
          'Return to the Login preview?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const AppText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const AppText('Return to Login'),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed == true && mounted) {
        continuePreview();
      }
    });
  }

  String get _strengthLabel {
    return switch (_model.strength) {
      PasswordStrength.empty => 'Not entered',
      PasswordStrength.weak => 'Weak',
      PasswordStrength.fair => 'Fair',
      PasswordStrength.good => 'Good',
      PasswordStrength.strong => 'Strong',
    };
  }

  Color get _strengthColor {
    return switch (_model.strength) {
      PasswordStrength.empty => Colors.grey,
      PasswordStrength.weak => Colors.red,
      PasswordStrength.fair => Colors.orange,
      PasswordStrength.good => _green,
      PasswordStrength.strong => _deepGreen,
    };
  }

  Widget _passwordField({
    required String label,
    required Key fieldKey,
    required bool visible,
    required VoidCallback onToggle,
    required ValueChanged<String> onChanged,
    required String? error,
    required TextInputAction action,
  }) {
    return TextFormField(
      key: fieldKey,
      obscureText: !visible,
      onChanged: onChanged,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: action,
      autofillHints: const [AutofillHints.newPassword],
      onFieldSubmitted: action == TextInputAction.done
          ? (_) => _submit()
          : null,
      style: const TextStyle(color: _navy, fontSize: 15),
      decoration: InputDecoration(
        labelText: appText(context, label),
        labelStyle: const TextStyle(color: _navy, fontSize: 15),
        errorText: error,
        errorMaxLines: 2,
        prefixIcon: const Icon(Icons.lock_outline_rounded, color: _green),
        suffixIcon: IconButton(
          tooltip: visible ? 'Hide password' : 'Show password',
          onPressed: onToggle,
          icon: Icon(
            visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            color: _navy,
            size: 21,
          ),
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(30)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: Color(0xFFD7DBDD)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: _green, width: 1.5),
        ),
      ),
    );
  }

  Widget _requirement(String label, bool satisfied) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(
            satisfied
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked,
            color: satisfied ? _green : Colors.grey.shade600,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: _navy, fontSize: 14, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  Widget _strengthIndicator() {
    final active = _model.strength.index;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(
            4,
            (index) => Expanded(
              child: Container(
                margin: EdgeInsets.only(right: index == 3 ? 0 : 6),
                height: 5,
                decoration: BoxDecoration(
                  color: index < active
                      ? _strengthColor
                      : const Color(0xFFD2D5D3),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          children: [
            const AppText(
              'Password strength: ',
              style: TextStyle(color: _navy, fontSize: 14),
            ),
            Text(
              _strengthLabel,
              style: TextStyle(
                color: _strengthColor,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _model,
          builder: (context, _) {
            return LayoutBuilder(
              builder: (context, constraints) {
                final heroHeight = (constraints.maxHeight * 0.23)
                    .clamp(100.0, 210.0)
                    .toDouble();

                final footerHeight = (constraints.maxHeight * 0.12)
                    .clamp(60.0, 120.0)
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
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 8),

                              // Header and branding
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: SizedBox(
                                  height: 88,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 54,
                                        ),
                                        child: Image.asset(
                                          'assets/branding/logo/solomate_logo_transparent.png',
                                          fit: BoxFit.contain,
                                          semanticLabel: 'SoloMate',
                                        ),
                                      ),
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: Material(
                                          color: _cream,
                                          shape: const CircleBorder(),
                                          child: IconButton(
                                            tooltip: 'Back',
                                            onPressed:
                                                widget.onBack ??
                                                () {
                                                  Navigator.maybePop(context);
                                                },
                                            icon: const Icon(
                                              Icons.arrow_back_ios_new_rounded,
                                              color: _navy,
                                              size: 19,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              const SizedBox(height: 8),

                              // Reference mountain illustration
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: SizedBox(
                                  height: heroHeight,
                                  child: Image.asset(
                                    'assets/authentication/reset_password_mountain_transparent.png',
                                    width: double.infinity,
                                    fit: BoxFit.contain,
                                    filterQuality: FilterQuality.high,
                                    semanticLabel: 'Traveler overlooking green mountains with a lock symbol',
                                  ),
                                ),
                              ),

                              const SizedBox(height: 8),

                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const AppText(
                                      'Create a New Password',
                                      style: TextStyle(
                                        color: _navy,
                                        fontSize: 26,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: -0.7,
                                      ),
                                    ),

                                    const SizedBox(height: 8),

                                    const AppText(
                                      'Choose a new password that you have not used before.',
                                      style: TextStyle(
                                        color: _navy,
                                        fontSize: 14,
                                        height: 1.45,
                                      ),
                                    ),

                                    const SizedBox(height: 8),

                                    AutofillGroup(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          _passwordField(
                                            label: 'New Password',
                                            fieldKey: const Key(
                                              'reset_password',
                                            ),
                                            visible: _model.passwordVisible,
                                            onToggle:
                                                _model.togglePasswordVisibility,
                                            onChanged: _model.updatePassword,
                                            error: _model.passwordError,
                                            action: TextInputAction.next,
                                          ),

                                          const SizedBox(height: 8),

                                          _strengthIndicator(),

                                          const SizedBox(height: 10),

                                          _passwordField(
                                            label: 'Confirm Password',
                                            fieldKey: const Key(
                                              'reset_confirm_password',
                                            ),
                                            visible:
                                                _model.confirmPasswordVisible,
                                            onToggle: _model
                                                .toggleConfirmPasswordVisibility,
                                            onChanged:
                                                _model.updateConfirmPassword,
                                            error: _model.confirmPasswordError,
                                            action: TextInputAction.done,
                                          ),
                                        ],
                                      ),
                                    ),

                                    const SizedBox(height: 10),

                                    // Live password requirements
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _paleGreen,
                                        borderRadius: BorderRadius.circular(22),
                                      ),
                                      child: Column(
                                        children: [
                                          _requirement(
                                            '8-128 characters',
                                            _model.hasValidLength,
                                          ),
                                          _requirement(
                                            'One number (optional)',
                                            _model.hasNumber,
                                          ),
                                          _requirement(
                                            'Special character (optional)',
                                            _model.hasSpecialCharacter,
                                          ),
                                        ],
                                      ),
                                    ),

                                    const SizedBox(height: 8),

                                    // Reset password button
                                    SizedBox(
                                      height: 54,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            32,
                                          ),
                                          gradient: const LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [_green, _deepGreen],
                                          ),
                                        ),
                                        child: TextButton(
                                          key: const Key('reset_submit'),
                                          onPressed: _busy ? null : _submit,
                                          style: TextButton.styleFrom(
                                            foregroundColor: Colors.white,
                                          ),
                                          child: const Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              AppText(
                                                'Reset Password',
                                                style: TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              SizedBox(width: 14),
                                              Icon(
                                                Icons.arrow_forward_rounded,
                                                size: 23,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Image.asset(
                              'assets/authentication/bottom_landscape_transparent.png',
                              width: double.infinity,
                              height: footerHeight,
                              fit: BoxFit.cover,
                              alignment: Alignment.bottomCenter,
                              excludeFromSemantics: true,
                              errorBuilder: (context, error, stackTrace) =>
                                  SizedBox(height: footerHeight),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
