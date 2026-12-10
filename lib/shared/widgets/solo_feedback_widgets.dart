import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../core/errors/api_failure.dart';
import '../../core/theme/solo_palette.dart';
import '../../core/theme/solo_tokens.dart';
import '../../core/theme/solo_colors.dart';

/// Shared primary and secondary action button.
///
/// A missing callback or active loading state disables
/// the action. Feature owners control the business logic.
final class SoloButton extends StatelessWidget {
  const SoloButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.secondary = false,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool secondary;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final action = isLoading ? null : onPressed;

    final Widget content = isLoading
        ? const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel: 'Loading',
                ),
              ),
              SizedBox(width: SoloSpacing.sm),
              AppText('Loading...'),
            ],
          )
        : AppText(label, textAlign: TextAlign.center);

    if (secondary) {
      return OutlinedButton(onPressed: action, child: content);
    }

    return FilledButton(onPressed: action, child: content);
  }
}

/// Shared loading indicator.
final class SoloLoadingIndicator extends StatelessWidget {
  const SoloLoadingIndicator({super.key, this.message = 'Loading...'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(SoloSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(semanticsLabel: message),
            const SizedBox(height: SoloSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared empty state. An action is shown only when
/// a corresponding functional callback is supplied.
final class SoloEmptyState extends StatelessWidget {
  const SoloEmptyState({
    super.key,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return _SoloFeedback(
      icon: Icons.inbox_outlined,
      iconColor: SoloColors.textMuted,
      title: title,
      message: message,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }
}

/// Displays safe messages from the centralized API
/// failure contract, rather than raw server details.
final class SoloErrorState extends StatelessWidget {
  const SoloErrorState({super.key, required this.failure, this.onRetry});

  final ApiFailure failure;

  // Supply an action only when retry is safe.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final canRetry =
        failure.kind == ApiErrorKind.transport ||
        failure.kind == ApiErrorKind.timeout ||
        failure.kind == ApiErrorKind.server ||
        failure.kind == ApiErrorKind.unavailable;

    return _SoloFeedback(
      icon: Icons.error_outline,
      iconColor: SoloPalette.danger,
      title: 'Something went wrong',
      message: failure.userMessage,
      actionLabel: canRetry ? 'Try again' : null,
      onAction: canRetry ? onRetry : null,
    );
  }
}

final class _SoloFeedback extends StatelessWidget {
  const _SoloFeedback({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final label = actionLabel;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(SoloSpacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: iconColor, size: 40),
              const SizedBox(height: SoloSpacing.md),
              Semantics(
                header: true,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: SoloSpacing.sm),
              Text(
                message,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium,
              ),
              if (label != null &&
                  label.trim().isNotEmpty &&
                  onAction != null) ...[
                const SizedBox(height: SoloSpacing.lg),
                SoloButton(label: label, onPressed: onAction),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Explicit confirmation only.
/// Cancel, system back and dismissal return false.
Future<bool> showSoloConfirmationDialog({
  required BuildContext context,
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop(false);
            },
            child: Text(cancelLabel),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop(true);
            },
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );

  return result == true;
}
