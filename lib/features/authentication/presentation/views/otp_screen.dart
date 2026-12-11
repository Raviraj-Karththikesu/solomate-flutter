import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../view_models/otp_view_model.dart';

/// OTP entry. Live when [onVerify] is supplied; otherwise a UI preview.
class OtpScreen extends StatefulWidget {
  const OtpScreen({
    super.key,
    this.viewModel,
    this.onBack,
    this.onPreviewContinue,
    this.onVerify,
    this.onResend,
    this.destination,
    this.resendAvailableAt,
  });

  final OtpViewModel? viewModel;
  final VoidCallback? onBack;

  /// Preview: continue after confirmation. Live: continue after [onVerify].
  final VoidCallback? onPreviewContinue;

  /// Live verification. Returns null on success or a user-facing error.
  final Future<String?> Function(String code)? onVerify;

  /// Live resend. Returns null on success or a user-facing error.
  final Future<String?> Function()? onResend;

  /// Where the code was sent (masked), shown when known.
  final String? destination;

  /// When the server next accepts a resend. Read on open and after every
  /// successful resend, so callers return the latest challenge's value.
  final DateTime? Function()? resendAvailableAt;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  static const _navy = Color(0xFF0B1231);
  static const _green = Color(0xFF087B50);
  static const _deepGreen = Color(0xFF005D3D);
  static const _cream = Color(0xFFFAF8F1);

  late final OtpViewModel _model;
  late final bool _ownsModel;
  final _digits = List.generate(6, (_) => TextEditingController());
  final _focus = List.generate(6, (_) => FocusNode());

  @override
  void initState() {
    super.initState();
    _ownsModel = widget.viewModel == null;
    _model = widget.viewModel ?? OtpViewModel();
    _startCooldown();
  }

  Timer? _cooldownTimer;
  int _cooldownSeconds = 0;

  void _startCooldown() {
    _cooldownTimer?.cancel();
    final availableAt = widget.resendAvailableAt?.call();
    int remaining() => availableAt == null
        ? 0
        : (availableAt.difference(DateTime.now().toUtc()).inMilliseconds / 1000)
              .ceil()
              .clamp(0, 3600);
    _cooldownSeconds = remaining();
    if (_cooldownSeconds == 0) return;
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _cooldownSeconds = remaining());
      if (_cooldownSeconds == 0) timer.cancel();
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    for (final controller in _digits) {
      controller.dispose();
    }
    for (final node in _focus) {
      node.dispose();
    }
    if (_ownsModel) _model.dispose();
    super.dispose();
  }

  void _digitChanged(int index, String value) {
    final sanitized = value.replaceAll(RegExp(r'\D'), '');
    if (sanitized.length > 1) {
      _digits[index].text = sanitized.substring(sanitized.length - 1);
    }
    _model.updateCode(_digits.map((item) => item.text).join());
    if (sanitized.isNotEmpty && index < 5) {
      _focus[index + 1].requestFocus();
    } else if (sanitized.isEmpty && index > 0) {
      _focus[index - 1].requestFocus();
    }
  }

  bool _busy = false;

  void _showMessage(String message) {
    SoloNotice.of(context)
      ..hide()
      ..show(NoticeMessage(content: Text(message)));
  }

  Future<void> _resend() async {
    final resend = widget.onResend;
    if (resend == null || _busy || _cooldownSeconds > 0) return;
    setState(() => _busy = true);
    final error = await resend();
    if (!mounted) return;
    setState(() => _busy = false);
    if (error == null) {
      for (final digit in _digits) {
        digit.clear();
      }
      _model.updateCode('');
      _startCooldown();
    }
    _showMessage(error ?? 'A new code has been sent.');
  }

  Future<void> _verify() async {
    if (_busy) return;
    final status = _model.submit();

    if (status != OtpSubmissionStatus.unavailable || !mounted) {
      return;
    }

    final verify = widget.onVerify;
    if (verify != null) {
      setState(() => _busy = true);
      final error = await verify(_model.code);
      if (!mounted) return;
      setState(() => _busy = false);
      if (error != null) {
        _showMessage(error);
        return;
      }
      widget.onPreviewContinue?.call();
      return;
    }

    if (widget.onPreviewContinue == null) {
      SoloNotice.of(context).show(
        const NoticeMessage(kind: NoticeKind.error, content: Text('OTP verification is not connected yet.')),
      );
      return;
    }

    showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Preview verification'),
        content: const Text(
          'This is a UI preview only. No real OTP has been verified. '
          'Continue to the next screen?',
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
        widget.onPreviewContinue?.call();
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
                                    horizontal: 50,
                                  ),
                                  child: Image.asset(
                                    'assets/branding/logo/solomate_logo_transparent.png',
                                    fit: BoxFit.contain,
                                    semanticLabel: 'SoloMate',
                                    errorBuilder: (context, error, stack) =>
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
                            padding: const EdgeInsets.symmetric(horizontal: 23),
                            child: AspectRatio(
                              aspectRatio: 2,
                              child: Image.asset(
                                'assets/authentication/otp_train_transparent.png',
                                width: double.infinity,
                                fit: BoxFit.contain,
                                alignment: Alignment.center,
                                filterQuality: FilterQuality.high,
                                errorBuilder: (context, error, stackTrace) =>
                                    const ColoredBox(
                                      color: Color(0xFFFAF8F1),
                                      child: Center(
                                        child: Icon(
                                          Icons.train,
                                          size: 64,
                                          color: _green,
                                        ),
                                      ),
                                    ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 27),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 20),
                            child: AppText(
                              'Verify Your Account',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _navy,
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 37),
                            child: Text(
                              widget.destination?.isNotEmpty == true
                                  ? 'Enter the 6-digit OTP sent to\n${widget.destination}.'
                                  : widget.onVerify != null
                                  ? 'Enter the 6-digit OTP sent to your email.'
                                  : 'Enter the 6-digit OTP sent to your\nmobile number / email.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: _navy,
                                fontSize: 16,
                                height: 1.5,
                              ),
                            ),
                          ),
                          const SizedBox(height: 32),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 19),
                            child: Row(
                              children: List.generate(
                                6,
                                (index) => Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      right: index == 5 ? 0 : 6,
                                    ),
                                    child: TextField(
                                      key: Key('otp_digit_$index'),
                                      controller: _digits[index],
                                      focusNode: _focus[index],
                                      keyboardType: TextInputType.number,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w700,
                                        color: _navy,
                                      ),
                                      maxLength: 1,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                      ],
                                      onChanged: (text) =>
                                          _digitChanged(index, text),
                                      decoration: InputDecoration(
                                        counterText: '',
                                        isDense: true,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              vertical: 14,
                                            ),
                                        filled: true,
                                        fillColor: Colors.white,
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          borderSide: BorderSide(
                                            color: index == 0
                                                ? _green
                                                : const Color(0xFFD9DDDF),
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          borderSide: const BorderSide(
                                            color: _green,
                                            width: 1.8,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (_model.codeError != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                _model.codeError!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          const SizedBox(height: 22),
                          if (widget.onResend != null)
                            TextButton.icon(
                              key: const Key('otp_resend'),
                              onPressed: _busy || _cooldownSeconds > 0
                                  ? null
                                  : _resend,
                              icon: const Icon(
                                Icons.schedule_outlined,
                                size: 18,
                                color: _green,
                              ),
                              label: Text(
                                _cooldownSeconds > 0
                                    ? 'Resend OTP in ${_cooldownSeconds}s'
                                    : 'Resend OTP',
                                style: const TextStyle(
                                  color: _green,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            )
                          else ...[
                            const Text(
                              'OTP delivery requires connected authentication.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: _navy),
                            ),
                            const SizedBox(height: 16),
                            const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.schedule_outlined,
                                  size: 18,
                                  color: _green,
                                ),
                                SizedBox(width: 7),
                                AppText(
                                  'Resend OTP',
                                  style: TextStyle(
                                    color: _green,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                SizedBox(width: 5),
                                Text(
                                  '(unavailable)',
                                  style: TextStyle(color: _green, fontSize: 12),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 32),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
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
                                  key: const Key('otp_verify'),
                                  onPressed: _busy ? null : _verify,
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      AppText(
                                        'Verify',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      SizedBox(width: 12),
                                      Icon(Icons.arrow_forward, size: 22),
                                    ],
                                  ),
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
                          errorBuilder: (context, error, stack) =>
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
