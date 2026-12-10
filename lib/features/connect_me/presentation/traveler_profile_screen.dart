import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/theme/solo_tokens.dart';
import '../../../shared/state/loadable.dart';
import '../../../shared/widgets/loadable_view.dart';
import '../../../shared/widgets/profile_photo_avatar.dart';
import '../../../shared/widgets/solo_feedback_widgets.dart';
import '../domain/connect_models.dart';
import '../infrastructure/connect_me_api_repository.dart';
import 'chat_screen.dart';
import 'connect_widgets.dart';
import '../../../core/theme/solo_colors.dart';

/// CM-J01 to CM-J02, CM-J07, CM-J13: a traveler's approved profile, the match
/// score, sending a request, and block / report.
final class TravelerProfileScreen extends StatefulWidget {
  const TravelerProfileScreen({
    super.key,
    required this.travelerId,
    required this.repository,
    required this.myUserId,
  });

  final String travelerId;
  final ConnectMeApiRepository repository;
  final String myUserId;

  @override
  State<TravelerProfileScreen> createState() => _TravelerProfileScreenState();
}

final class _TravelerProfileScreenState extends State<TravelerProfileScreen> {
  late final Loadable<TravelerProfile> _profile = Loadable(
    () => widget.repository.traveler(widget.travelerId),
  );
  bool _busy = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    // While a request is pending the answer can arrive at any moment from the
    // other traveler, so the screen re-checks quietly until it changes.
    _poll = Timer.periodic(const Duration(seconds: 6), (_) {
      if (mounted &&
          !_busy &&
          !_profile.isLoading &&
          _profile.data?.connectionStatus == 'Pending') {
        _profile.load();
      }
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _profile.dispose();
    super.dispose();
  }

  void _toast(String message, {NoticeKind kind = NoticeKind.info}) {
    SoloNotice.of(context)
      ..hide()
      ..show(NoticeMessage(kind: kind, content: Text(message)));
  }

  String _explain(ApiFailure failure) => switch (failure.kind) {
    ApiErrorKind.conflict => 'A request already exists, or you cannot connect with this traveler right now.',
    ApiErrorKind.forbidden => 'This is not allowed for this traveler.',
    ApiErrorKind.notFound => 'This traveler is no longer available.',
    _ => failure.userMessage,
  };

  Future<bool> _confirm(String title, String body, String action) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const AppText('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(action),
          ),
        ],
      ),
    );

    return confirmed == true;
  }

  Future<void> _send(TravelerProfile profile) async {
    if (!await showSendRequestDialog(context, profile.fullName)) return;

    setState(() => _busy = true);
    try {
      await widget.repository.sendRequest(profile.userId);
      if (!mounted) return;
      await _profile.load();
      if (!mounted) return;
      await showRequestSentDialog(context, profile.fullName);
    } on Object catch (error) {
      if (mounted) _toast(_explain(failureOf(error)), kind: NoticeKind.error);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _openChat(TravelerProfile profile) async {
    setState(() => _busy = true);

    try {
      final connections = await widget.repository.connections();
      final match = connections
          .where((item) => item.travelerId == profile.userId)
          .firstOrNull;
      if (!mounted) return;

      if (match == null) {
        _toast('No active connection with ${profile.fullName} yet.');
      } else {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ChatScreen(
              connectionId: match.connectionId,
              travelerId: profile.userId,
              title: profile.fullName,
              repository: widget.repository,
              myUserId: widget.myUserId,
            ),
          ),
        );
      }
    } on Object catch (error) {
      if (mounted) _toast(_explain(failureOf(error)), kind: NoticeKind.error);
    }

    if (mounted) setState(() => _busy = false);
  }

  Future<void> _block(TravelerProfile profile) async {
    if (!await _confirm(
      'Block ${profile.fullName}?',
      'You will no longer see each other, and neither of you can send requests or messages.',
      'Block',
    )) {
      return;
    }

    try {
      await widget.repository.block(profile.userId);
      if (!mounted) return;
      _toast('${profile.fullName} is blocked.');
      Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (mounted) _toast(_explain(failureOf(error)), kind: NoticeKind.error);
    }
  }

  Future<void> _report(TravelerProfile profile) async {
    var category = reportCategories.first;
    final details = TextEditingController();

    final send = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text('Report ${profile.fullName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(label: AppText('Reason')),
                items: [
                  for (final item in reportCategories)
                    DropdownMenuItem(value: item, child: Text(item)),
                ],
                onChanged: (value) =>
                    setLocal(() => category = value ?? category),
              ),
              const SizedBox(height: SoloSpacing.sm),
              TextField(
                controller: details,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(
                  label: AppText('What happened? (optional)'),
                ),
              ),
              const Text(
                'Reporting does not block this traveler. Reviewers see only this case.',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const AppText('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const AppText('Submit report'),
            ),
          ],
        ),
      ),
    );

    final text = details.text;
    details.dispose();
    if (send != true || !mounted) return;

    try {
      await widget.repository.report(
        travelerId: profile.userId,
        category: category,
        description: text,
      );
      if (mounted) _toast('Report submitted. Thank you.', kind: NoticeKind.success);
    } on Object catch (error) {
      if (mounted) _toast(_explain(failureOf(error)), kind: NoticeKind.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _profile,
      builder: (context, _) {
        final profile = _profile.data;

        return Scaffold(
          appBar: AppBar(
            title: const AppText('Traveler'),
            actions: [
              if (profile != null)
                PopupMenuButton<String>(
                  tooltip: 'More',
                  onSelected: (value) =>
                      value == 'block' ? _block(profile) : _report(profile),
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'block', child: AppText('Block')),
                    PopupMenuItem(value: 'report', child: AppText('Report')),
                  ],
                ),
            ],
          ),
          body: SafeArea(
            child: LoadableView<TravelerProfile>(
              source: _profile,
              builder: (context, profile) => _body(context, profile),
            ),
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, TravelerProfile profile) {
    final flag = flagFor(profile.country);

    return ListView(
      padding: const EdgeInsets.all(SoloDimensions.screenPadding),
      children: [
        SizedBox(
          height: 190,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 130,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.asset(
                    'assets/images/home/home_hero.jpg',
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    excludeFromSemantics: true,
                    errorBuilder: (context, error, stack) =>
                        ColoredBox(color: SoloColors.brand),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: SoloColors.surface,
                    shape: BoxShape.circle,
                  ),
                  child: TravelerAvatar(
                    name: profile.fullName,
                    radius: 46,
                    userId: profile.userId,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: SoloSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                profile.fullName,
                key: const Key('traveler_name'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            if (profile.emailVerified) ...[
              const SizedBox(width: 6),
              const Icon(Icons.verified, color: Colors.blue, size: 22),
            ],
          ],
        ),
        if (profile.country != null)
          Text(
            '$flag ${profile.country!}  |  Solo Traveler'.trim(),
            textAlign: TextAlign.center,
            style: TextStyle(color: SoloColors.textMuted),
          ),
        const SizedBox(height: SoloSpacing.sm),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: SoloSpacing.sm,
          children: [
            if (profile.matchPercentage != null)
              Chip(
                avatar: const Icon(Icons.favorite, size: 16),
                label: Text('${profile.matchPercentage}% interest match'),
              ),
            if (profile.emailVerified)
              const Chip(
                avatar: Icon(Icons.mark_email_read_outlined, size: 16),
                label: AppText('Email verified'),
              ),
          ],
        ),
        if (profile.bio != null && profile.bio!.trim().isNotEmpty) ...[
          const SizedBox(height: SoloSpacing.md),
          Text(
            'About ${profile.fullName.split(' ').first}',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: SoloSpacing.xs),
          Text(profile.bio!),
        ],
        const SizedBox(height: SoloSpacing.md),
        AppText('Interests', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: SoloSpacing.xs),
        if (profile.interests.isEmpty)
          const AppText('No interests shared yet.')
        else
          Wrap(
            spacing: SoloSpacing.sm,
            children: [
              for (final interest in profile.interests)
                Chip(label: Text(interest)),
            ],
          ),
        const SizedBox(height: SoloSpacing.sm),
        Text(
          'Email verified only means the email address was confirmed. It is not proof of identity or safety.',
          style: TextStyle(fontSize: 12, color: SoloColors.textMuted),
        ),
        const SizedBox(height: SoloSpacing.lg),
        _action(profile),
      ],
    );
  }

  Widget _action(TravelerProfile profile) {
    switch (profile.connectionStatus) {
      case 'Active':
        return SoloButton(
          label: 'Open chat',
          isLoading: _busy,
          onPressed: () => _openChat(profile),
        );
      case 'Pending':
        return const SoloButton(label: 'Request pending', onPressed: null);
      default:
        return SoloButton(
          label: 'Send Connection Request',
          isLoading: _busy,
          onPressed: () => _send(profile),
        );
    }
  }
}
