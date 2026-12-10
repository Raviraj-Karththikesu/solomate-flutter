import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../core/errors/api_failure.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_transport.dart';
import '../../../../shared/state/loadable.dart';

/// `POST /api/auth/change-password` over the shared protected client.
final class ChangePasswordRepository {
  const ChangePasswordRepository(this._api);

  final ApiClient _api;

  Future<void> change({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _api.request(
      ApiMethod.post,
      const ['auth', 'change-password'],
      body: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
        'confirmPassword': newPassword,
      },
    );
  }
}

/// Change Password from Profile. Checks are repeated on the server; the form
/// only avoids obvious round trips. Passwords are never logged or kept.
final class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, required this.onChange});

  /// Performs the change; throws on failure (normally [ChangePasswordRepository.change]).
  final Future<void> Function({
    required String currentPassword,
    required String newPassword,
  })
  onChange;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

final class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _show = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _validate() {
    if (_current.text.isEmpty) return 'Enter your current password.';
    if (_next.text.length < 8) {
      return 'Your new password needs at least 8 characters.';
    }
    if (_next.text.length > 128) return 'That password is too long.';
    if (_next.text == _current.text) {
      return 'Choose a password different from your current one.';
    }
    if (_next.text != _confirm.text) return 'The new passwords do not match.';

    return null;
  }

  Future<void> _submit() async {
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    String? failure;

    try {
      await widget.onChange(
        currentPassword: _current.text,
        newPassword: _next.text,
      );
    } on Object catch (error) {
      failure = switch (failureOf(error).kind) {
        ApiErrorKind.invalidRequest => 'The request could not be prepared.',
        ApiErrorKind.rateLimited =>
          'Too many attempts. Please wait a while and try again.',
        ApiErrorKind.transport ||
        ApiErrorKind.timeout => 'You appear to be offline. Try again.',
        ApiErrorKind.unauthorized =>
          'Your session has ended. Please sign in again.',
        _ =>
          'Your password was not changed. Check that your current password '
              'is correct and that the new one is not too common.',
      };
    }

    if (!mounted) return;

    if (failure != null) {
      setState(() {
        _busy = false;
        _error = failure;
      });
      return;
    }

    SoloNotice.of(context).show(
      const NoticeMessage(kind: NoticeKind.success, 
        content: Text(
          'Password changed. Your other devices have been signed out.',
        ),
      ),
    );
    Navigator.of(context).pop();
  }

  Widget _field(
    String label,
    TextEditingController controller,
    Key key, {
    TextInputAction action = TextInputAction.next,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: key,
        controller: controller,
        obscureText: !_show,
        enabled: !_busy,
        textInputAction: action,
        autocorrect: false,
        enableSuggestions: false,
        onSubmitted: action == TextInputAction.done ? (_) => _submit() : null,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const AppText('Change Password')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Use at least 8 characters. Changing your password signs you '
              'out of your other devices.',
            ),
            const SizedBox(height: 16),
            _field('Current password', _current, const Key('change_current')),
            _field('New password', _next, const Key('change_new')),
            _field(
              'Confirm new password',
              _confirm,
              const Key('change_confirm'),
              action: TextInputAction.done,
            ),
            CheckboxListTile(
              key: const Key('change_show'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const AppText('Show passwords'),
              value: _show,
              onChanged: _busy
                  ? null
                  : (v) => setState(() => _show = v ?? false),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  _error!,
                  key: const Key('change_error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton(
              key: const Key('change_submit'),
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const AppText('Change password'),
            ),
          ],
        ),
      ),
    );
  }
}
