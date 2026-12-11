import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';

import '../../../shared/widgets/solo_hero_app_bar.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/theme/solo_palette.dart';
import '../../../core/theme/solo_tokens.dart';
import '../../../shared/state/loadable.dart';
import '../../../shared/widgets/loadable_view.dart';
import '../../../shared/widgets/solo_feedback_widgets.dart';
import '../domain/help_location.dart';
import '../domain/help_models.dart';
import '../infrastructure/help_me_api_repository.dart';
import 'help_me_widgets.dart';
import 'widgets/help_live_session.dart';
import 'widgets/help_tracking.dart' show helperNavigationActive;
import 'widgets/help_location_picker.dart';
import '../infrastructure/device_location.dart';
import '../../../shared/widgets/profile_photo_avatar.dart';
import '../../../core/theme/solo_colors.dart';

// Display backend timestamps in the device's local time.
String _formatHelpClock(DateTime value) {
  final local = value.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

String _explain(Object error) {
  final failure = failureOf(error);

  return switch (failure.code) {
    'ACTIVE_REQUEST_EXISTS' =>
      'You already have an active help request. Finish or cancel it first.',
    'VERSION_CONFLICT' || 'CONCURRENCY_CONFLICT' =>
      'This changed in the meantime. Pull down to refresh and try again.',
    'NO_ELIGIBLE_HELPERS' => 'No helper is available nearby right now.',
    'HELPER_NOT_ELIGIBLE' => 'Your availability or location may have expired. Update it and check your skills.',
    'OFFER_EXPIRED' => 'This offer has expired. Wait for a new offer.',
    'HELPING_MODE_DISABLED' => 'Turn on Helping Mode first.',
    'HELP_REQUEST_ALREADY_ASSIGNED' => 'Another helper has already accepted this request.',
    _ => switch (failure.kind) {
      ApiErrorKind.conflict => 'That is not possible right now. It may already have been answered or have expired.',
      ApiErrorKind.validation => 'Please check what you entered (details need 10 to 500 characters, and a location with consent).',
      _ => failure.userMessage,
    },
  };
}

/// The HelpMe tab: ask for help, or help others. HelpMe is for non-emergency
/// peer assistance only; there is no automatic emergency dispatch.
final class HelpMeTab extends StatelessWidget {
  const HelpMeTab({super.key, required this.repository, this.active = true, this.helperTabRequest});

  final bool active;
  final ValueNotifier<int>? helperTabRequest;

  final HelpMeApiRepository repository;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: (helperTabRequest?.value ?? 0) > 0 ? 1 : 0,
      child: Scaffold(
        appBar: soloHeroAppBar(
          title: 'HelpMe',
          subtitle:
              'A nearby SoloMate user to assist you, whenever you need it.',
          actions: [
            IconButton(
              tooltip: 'Emergency numbers',
              icon: const Icon(Icons.local_phone_outlined, color: Colors.white),
              onPressed: () => _showEmergency(context, repository),
            ),
          ],
          bottom: soloHeroTabBar(const [
            Tab(text: 'I need help'),
            Tab(text: 'I can help'),
          ]),
        ),
        body: _HelpTabJump(
          request: helperTabRequest,
          child: SafeArea(
          child: TabBarView(
            children: [
              _NeedHelpView(repository: repository, active: active),
              _HelperView(repository: repository, active: active),
            ],
          ),
          ),
        ),
      ),
    );
  }
}

// Keep the existing tab and helper state alive when a notification is opened.
final class _HelpTabJump extends StatefulWidget {
  const _HelpTabJump({required this.request, required this.child});
  final ValueNotifier<int>? request;
  final Widget child;

  @override
  State<_HelpTabJump> createState() => _HelpTabJumpState();
}

final class _HelpTabJumpState extends State<_HelpTabJump> {
  TabController? _controller;
  void _jump() => _controller?.animateTo(1);

  @override
  void initState() {
    super.initState();
    widget.request?.addListener(_jump);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller = DefaultTabController.maybeOf(context);
  }

  @override
  void didUpdateWidget(covariant _HelpTabJump oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.request != widget.request) {
      oldWidget.request?.removeListener(_jump);
      widget.request?.addListener(_jump);
    }
  }

  @override
  void dispose() {
    widget.request?.removeListener(_jump);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// H8: HelpMe never dispatches emergency services. The numbers shown come only
/// from the server's verified directory; none are invented here.
Future<void> _showEmergency(
  BuildContext context,
  HelpMeApiRepository repository,
) async {
  String message;

  try {
    final contacts = await repository.emergencyDirectory('LK');
    message = contacts.isEmpty
        ? 'No verified emergency numbers are available yet.'
        : contacts
              .map((c) => '${c['name'] ?? ''}: ${c['phoneNumber'] ?? ''}')
              .join('\n');
  } on Object {
    message = 'The verified emergency directory is not available yet. In an emergency, use your phone to call your local emergency services directly.';
  }

  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const AppText('Emergency'),
      content: Text(
        'HelpMe is for non-emergency help from other travelers. It does not contact emergency services.\n\n$message',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const AppText('Close'),
        ),
      ],
    ),
  );
}

// ---- Requester ----------------------------------------------------------------

final class _NeedHelpView extends StatefulWidget {
  const _NeedHelpView({required this.repository, required this.active});
  final bool active;

  final HelpMeApiRepository repository;

  @override
  State<_NeedHelpView> createState() => _NeedHelpViewState();
}

final class _NeedHelpViewState extends State<_NeedHelpView>
    with AutomaticKeepAliveClientMixin {
  late final Loadable<List<HelpRequest>> _requests = Loadable(
    widget.repository.myRequests,
  );
  late final Loadable<HelpCategories> _categories = Loadable(
    widget.repository.categories,
  );
  final Set<String> _dismissedOutcomes = <String>{};
  Timer? _poll;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _categories.load();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) {
      final active = _active;
      if (active != null && mounted && widget.active && !_requests.isLoading) _requests.load();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _requests.dispose();
    _categories.dispose();
    super.dispose();
  }

  HelpRequest? get _active =>
      _requests.data?.where((request) => request.isActive).firstOrNull;

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return LoadableView<List<HelpRequest>>(
      source: _requests,
      loadingMessage: 'Loading your requests...',
      builder: (context, requests) {
        final active = requests.where((r) => r.isActive).firstOrNull;
        final past = requests.where((r) => !r.isActive).toList();

        past.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        final outcome = past.firstOrNull;
        final showOutcome = active == null && outcome != null &&
            !_dismissedOutcomes.contains(outcome.requestId);
        return ListView(
          key: ValueKey(active != null ? 'active_${active.requestId}' : showOutcome ? 'outcome_${outcome!.requestId}' : 'request_form'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(SoloDimensions.screenPadding),
          children: [
            if (active != null)
              _ActiveRequestCard(
                key: ValueKey(active.requestId), active: widget.active,
                request: active, repository: widget.repository,
                onChanged: _requests.load,
              )
            else if (showOutcome)
              _RequestOutcome(
                key: ValueKey(outcome!.requestId), request: outcome!,
                repository: widget.repository,
                onDone: () => setState(() => _dismissedOutcomes.add(outcome!.requestId)),
              )
            else ...[
              _disclaimer(),
              const SizedBox(height: SoloSpacing.md),
              ListenableBuilder(
                listenable: _categories,
                builder: (context, _) {
                  final categories = _categories.data;
                  if (categories == null || categories.categories.isEmpty || categories.urgencies.isEmpty) {
                    if (!_categories.isLoading) {
                      return OutlinedButton.icon(onPressed: _categories.load, icon: const Icon(Icons.refresh), label: const AppText('Retry help categories'));
                    }
                    return const Padding(padding: EdgeInsets.all(SoloSpacing.lg), child: Center(child: CircularProgressIndicator()));
                  }
                  return _CreateRequestForm(categories: categories, repository: widget.repository, onCreated: _requests.load);
                },
              ),
              if (past.isNotEmpty) ...[
                const SizedBox(height: SoloSpacing.md),
                OutlinedButton.icon(
                  icon: const Icon(Icons.history), label: const AppText('My help history'),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => _RequestHistory(requests: past, repository: widget.repository))),
                ),
              ],
            ],
          ],
        );
      },
    );
  }

  Widget _disclaimer() {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 21, color: colors.onSecondaryContainer),
          const SizedBox(width: 10),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText('Non-emergency assistance', style: TextStyle(color: colors.onSecondaryContainer, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              AppText('HelpMe connects you with nearby travelers for non-emergency help. A reply is not guaranteed. In danger, call local emergency services.', style: TextStyle(color: colors.onSecondaryContainer, fontSize: 13)),
              const SizedBox(height: 4),
              Align(alignment: Alignment.centerLeft, child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: colors.onSecondaryContainer),
                onPressed: () => _showEmergency(context, widget.repository),
                icon: const Icon(Icons.local_phone_outlined, size: 18),
                label: const AppText('Emergency numbers'),
              )),
            ],
          )),
        ],
      ),
    );
  }
}

// Local section surface; uses the application's light/dark card theme.
final class _HelpSection extends StatelessWidget {
  const _HelpSection({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  );
}

final class _CreateRequestForm extends StatefulWidget {
  const _CreateRequestForm({
    required this.categories,
    required this.repository,
    required this.onCreated,
  });

  final HelpCategories categories;
  final HelpMeApiRepository repository;
  final Future<void> Function() onCreated;

  @override
  State<_CreateRequestForm> createState() => _CreateRequestFormState();
}

final class _CreateRequestFormState extends State<_CreateRequestForm> {
  final _details = TextEditingController();
  late String _category = widget.categories.categories.first;
  late String _urgency = widget.categories.urgencies.first;
  HelpLocation? _location;
  bool _consent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _details.text.trim();

    if (text.length < 10 || text.length > 500) {
      setState(
        () => _error = 'Describe what you need in 10 to 500 characters.',
      );
      return;
    }
    if (_location == null) {
      setState(() => _error = 'Choose where you are first.');
      return;
    }
    if (!_consent) {
      setState(
        () => _error =
            'Allow sharing the selected location so an assigned helper can reach you.',
      );
      return;
    }

    if (DateTime.now().toUtc().difference(_location!.capturedAt) >= const Duration(seconds: 90)) {
      setState(() => _error = 'Your location selection is old. Update GPS or choose the place again.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await widget.repository.create(
        categoryCode: _category,
        urgency: _urgency,
        details: text,
        location: _location!,
        shareLocation: _consent,
      );
      if (!mounted) return;
      SoloNotice.of(context).show(
        const NoticeMessage(kind: NoticeKind.success, content: AppText('Help request sent.')),
      );
      _details.clear();
      await widget.onCreated();
    } on Object catch (error) {
      if (mounted) setState(() => _error = _explain(error));
    }

    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final heading = theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText('How can we help?', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const AppText('Choose a category and describe the assistance you need.'),
        const SizedBox(height: 16),
        _HelpSection(children: [
          AppText('Help category', style: heading),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final code in widget.categories.categories)
              ChoiceChip(
                label: AppText(categoryLabel(code)), selected: _category == code,
                avatar: Icon(_helpCategoryIcon(code), size: 18),
                onSelected: _busy ? null : (selected) { if (selected) setState(() => _category = code); },
              ),
          ]),
          const SizedBox(height: 16),
          AppText('Urgency', style: heading),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final code in widget.categories.urgencies)
              ChoiceChip(label: AppText(categoryLabel(code)), selected: _urgency == code,
                onSelected: _busy ? null : (selected) { if (selected) setState(() => _urgency = code); }),
          ]),
          const SizedBox(height: 6),
          AppText('Urgent requests still use traveler assistance, not emergency dispatch.', style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
          const SizedBox(height: 16),
          TextField(
            key: const Key('help_details'),
            controller: _details,
            enabled: !_busy,
            minLines: 3,
            maxLines: 5,
            maxLength: 500,
            decoration: const InputDecoration(
              label: AppText('Describe what you need'),
              hintText: 'I am lost near the fort and need directions to the station.',
              alignLabelWithHint: true,
              helperText: 'At least 10 characters',
            ),
          ),
        ]),
        const SizedBox(height: 12),
        _HelpSection(children: [
          HelpLocationPicker(
            onChanged: (value) => setState(() { _location = value; _consent = false; }),
            onCleared: () => setState(() { _location = null; _consent = false; }),
          ),
          const SizedBox(height: 12),
          const Divider(),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _consent,
            title: AppText('Share selected location', style: heading),
            subtitle: const AppText('I agree to use this location for matching and share the selected point with my assigned helper. Other candidates see only an approximate area.'),
            onChanged: _busy ? null : (value) => setState(() => _consent = value ?? false),
          ),
        ]),
        const SizedBox(height: 12),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(_error!, style: TextStyle(color: colors.error)),
          ),
        if (!_busy && (_location == null || !_consent))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppText(_location == null ? 'Choose a location to continue.' : 'Allow location sharing to continue.', style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
          ),
        SizedBox(width: double.infinity, child: SoloButton(
          label: 'Find Nearby Helper', isLoading: _busy,
          onPressed: _location != null && _consent ? _submit : null,
        )),
      ],
    );
  }
}

final class _ActiveRequestCard extends StatefulWidget {
  const _ActiveRequestCard({
    super.key,
    required this.active,
    required this.request,
    required this.repository,
    required this.onChanged,
  });

  final bool active;
  final HelpRequest request;
  final HelpMeApiRepository repository;
  final Future<void> Function() onChanged;

  @override
  State<_ActiveRequestCard> createState() => _ActiveRequestCardState();
}

final class _ActiveRequestCardState extends State<_ActiveRequestCard> {
  bool _busy = false;

  Future<void> _run(
    String title,
    String body,
    Future<void> Function() action,
  ) async {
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
            child: const AppText('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);

    try {
      await action();
      if (!mounted) return;
      SoloNotice.of(context).show(
        const NoticeMessage(kind: NoticeKind.success, content: AppText('Assistance completed.')),
      );
      await widget.onChanged();
    } on Object catch (error) {
      if (mounted) {
        SoloNotice.of(context)
            .show(NoticeMessage(kind: NoticeKind.error, content: Text(_explain(error))));
      }
    }

    if (mounted) setState(() => _busy = false);
  }

  Future<void> _cancel() async {
    final reason = await showCancelSheet(context);
    if (reason == null || !mounted) return;

    setState(() => _busy = true);

    try {
      await widget.repository.cancel(widget.request, reason: reason);
      if (!mounted) return;
      SoloNotice.of(context).show(
        const NoticeMessage(kind: NoticeKind.success, content: AppText('Help request cancelled.')),
      );
      await widget.onChanged();
    } on Object catch (error) {
      if (mounted) {
        SoloNotice.of(context)
            .show(NoticeMessage(kind: NoticeKind.error, content: Text(_explain(error))));
      }
    }

    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final assignment = request.assignment;
    final searching = HelpStatus.isSearching(request.status);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(SoloSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (searching) ...[
              SearchingPanel(status: request.status, expiresAt: request.expiresAt),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: SoloButton(
                  label: 'Cancel Request',
                  secondary: true,
                  onPressed: _busy ? null : _cancel,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, size: 20,
                          color: Theme.of(context).colorScheme.onErrorContainer),
                        const SizedBox(width: 8),
                        Expanded(child: AppText(
                          'A reply is not guaranteed. In danger, call local emergency services. HelpMe does not dispatch emergency services.',
                          style: TextStyle(fontSize: 13,
                            color: Theme.of(context).colorScheme.onErrorContainer),
                        )),
                      ],
                    ),
                    TextButton.icon(
                      onPressed: () => _showEmergency(context, widget.repository),
                      icon: const Icon(Icons.local_phone_outlined, size: 18),
                      label: const AppText('Emergency numbers'),
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.active)
                NearbyHelpMap(key: ValueKey('nearby_${request.requestId}'), repository: widget.repository, requestId: request.requestId),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SoloColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: Color(0xFF159447)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            request.status == HelpStatus.arrived
                                ? 'Helper Arrived!'
                                : 'Helper Matched!',
                            key: const Key('help_matched_title'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                          AppText(HelpStatus.label(request.status)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (assignment != null) ...[
                const SizedBox(height: SoloSpacing.sm),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: ProfilePhotoAvatar(
                    travelerId: assignment.helperUserId,
                    radius: 25,
                    backgroundColor: SoloColors.surfaceMuted,
                    child: Icon(Icons.person, color: SoloColors.brand),
                  ),
                  title: Text(
                    assignment.helperName.isEmpty
                        ? 'Your helper'
                        : assignment.helperName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('SoloMate Helper - ${assignment.statusLabel}'),
                ),
                if (request.status == HelpStatus.accepted || request.status == HelpStatus.onTheWay)
                  RequesterLivePanel(
                    key: ValueKey('track_${assignment.assignmentId}'),
                    active: widget.active,
                    repository: widget.repository,
                    assignment: assignment,
                  ),
              ],
              const SizedBox(height: SoloSpacing.sm),
              const AppText(
                'Request Progress',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: SoloSpacing.sm),
              RequestProgress(status: request.status),
            ],
            const SizedBox(height: SoloSpacing.md),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: AppText(categoryLabel(request.categoryCode)),
              subtitle: AppText(categoryLabel(request.urgency)),
              children: [
                Align(alignment: Alignment.centerLeft, child: Text(request.details)),
                if (request.locationLabel != null)
                  Align(alignment: Alignment.centerLeft, child: Text(request.locationLabel!, style: TextStyle(color: SoloColors.textMuted))),
              ],
            ),
            if (request.status == HelpStatus.arrived) ...[
              const SizedBox(height: SoloSpacing.md),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SoloColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  "What's Next? Confirm that you have received the help and complete the request.",
                ),
              ),
              const SizedBox(height: SoloSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: SoloButton(
                  label: 'Complete assistance',
                  isLoading: _busy,
                  onPressed: () => _run(
                    'Complete this request?',
                    'Confirm that you received the help.',
                    () => widget.repository.complete(request),
                  ),
                ),
              ),
            ],
            if (!searching) ...[
              const SizedBox(height: SoloSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: SoloButton(
                  label: 'Need to cancel?',
                  secondary: true,
                  onPressed: _busy ? null : _cancel,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---- Helper -------------------------------------------------------------------

final class _HelperView extends StatefulWidget {
  const _HelperView({required this.repository, required this.active});

  final bool active;

  final HelpMeApiRepository repository;

  @override
  State<_HelperView> createState() => _HelperViewState();
}

final class _HelperData {
  const _HelperData({
    required this.mode,
    required this.availability,
    required this.skills,
    required this.offers,
    required this.assignments,
  });

  final HelpingMode mode;
  final HelperAvailability availability;
  final List<String> skills;
  final List<HelpOffer> offers;
  final List<HelpAssignment> assignments;
}

final class _HelperViewState extends State<_HelperView>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  late final Loadable<_HelperData> _data = Loadable(_fetch);
  late final Loadable<List<Map<String, Object?>>> _completed = Loadable(widget.repository.completedAssistance);
  late final Loadable<HelpCategories> _categories = Loadable(
    widget.repository.categories,
  );
  HelpLocation? _location;
  bool _consent = false;
  bool _busy = false;
  bool _autoRefresh = false;
  bool _refreshingLocation = false;
  bool _showArea = false;
  String? _heartbeatMessage;
  DateTime? _lastHeartbeatAttempt;
  Timer? _poll;
  AppLifecycleState? _lifecycle;

  bool get _visible => mounted && widget.active &&
      _lifecycle == AppLifecycleState.resumed &&
      DefaultTabController.maybeOf(context)?.index == 1 &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycle = state;
  }

  Future<void> _heartbeat() async {
    if (!_visible || !_autoRefresh || !_consent || _busy || _refreshingLocation) return;
    final data = _data.data;
    if (data == null || !data.mode.enabled || !data.availability.isAvailable || data.mode.hasActiveAssignment) return;
    final now = DateTime.now();
    if (_lastHeartbeatAttempt != null && now.difference(_lastHeartbeatAttempt!) < const Duration(seconds: 30)) return;
    _lastHeartbeatAttempt = now;
    setState(() => _refreshingLocation = true);
    try {
      final fix = await const GeolocatorLocationProvider().current();
      if (!_visible || !_autoRefresh || !_consent || _busy) return;
      if (!fix.hasFix) {
        setState(() { _heartbeatMessage = 'GPS refresh failed. Update your location to stay available.'; });
        return;
      }
      final latest = await widget.repository.availability();
      if (!_visible || !_autoRefresh || !_consent || _busy || !latest.isAvailable) return;
      final fresh = HelpLocation.fromGps(latitude: fix.latitude!, longitude: fix.longitude!, accuracyMeters: fix.accuracyMeters!, capturedAt: fix.capturedAt ?? DateTime.now());
      await widget.repository.setAvailability(latest, isAvailable: true, location: fresh, shareLocation: true, showApproximateArea: _showArea);
      if (mounted) {
        setState(() => _heartbeatMessage = null);
        await _data.load();
      }
    } on Object {
      if (mounted) setState(() => _heartbeatMessage = 'Availability refresh failed. Try updating your location.');
    } finally {
      if (mounted) setState(() => _refreshingLocation = false);
      else _refreshingLocation = false;
    }
  }

  Future<_HelperData> _fetch() async {
    final repository = widget.repository;
    final results = await Future.wait([
      repository.helpingMode(),
      repository.availability(),
      repository.skills(),
      repository.offers(),
      repository.myAssignments(),
    ]);

    return _HelperData(
      mode: results[0] as HelpingMode,
      availability: results[1] as HelperAvailability,
      skills: results[2] as List<String>,
      offers: results[3] as List<HelpOffer>,
      assignments: results[4] as List<HelpAssignment>,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lifecycle = WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;
    _categories.load();
    _completed.load();
    _poll = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!_visible || _busy || _refreshingLocation || _data.isLoading) return;
      unawaited(_data.load());
      if (!_completed.isLoading) unawaited(_completed.load());
      if (_data.data?.mode.enabled ?? false) unawaited(_heartbeat());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _data.dispose();
    _completed.dispose();
    _categories.dispose();
    super.dispose();
  }

  Future<bool> _do(Future<void> Function() action, {String? notice}) async {
    if (_busy || _refreshingLocation) return false;
    setState(() => _busy = true);
    var success = false;
    try {
      await action();
      success = true;
      if (mounted && notice != null) {
        SoloNotice.of(context).show(NoticeMessage(kind: NoticeKind.success, content: AppText(notice)));
      }
      await _data.load();
    } on Object catch (error) {
      if (mounted) {
        SoloNotice.of(context)
            .show(NoticeMessage(kind: NoticeKind.error, content: Text(_explain(error))));
      }
    }

    if (mounted) setState(() => _busy = false);
    return success;
  }

  Future<void> _goAvailable(_HelperData data) async {
    final point = _location;
    if (!_consent || point == null || data.skills.isEmpty) return;
    if (DateTime.now().toUtc().difference(point.capturedAt) >= const Duration(seconds: 90)) {
      SoloNotice.of(context).show(const NoticeMessage(kind: NoticeKind.warning, content: Text('Update your GPS or select your place again first.')));
      return;
    }
    final success = await _do(() async { await widget.repository.setAvailability(data.availability, isAvailable: true, location: point, shareLocation: true, showApproximateArea: _showArea); });
    if (mounted && success) setState(() { _autoRefresh = point.isGps && _consent; _lastHeartbeatAttempt = DateTime.now(); _heartbeatMessage = null; });
  }

  Future<void> _goUnavailable(HelperAvailability available) async {
    setState(() { _autoRefresh = false; _consent = false; });
    await _do(() async { await widget.repository.setAvailability(available, isAvailable: false, shareLocation: false); });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return LoadableView<_HelperData>(
      source: _data,
      loadingMessage: 'Loading helper settings...',
      builder: (context, data) {
        final repository = widget.repository;
        final mode = data.mode;
        if (data.assignments.isNotEmpty) {
          return ListView(
            key: const ValueKey('active_assistance'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(SoloDimensions.screenPadding),
            children: [
              AppText('Active assistance', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              for (final assignment in data.assignments) _assignmentCard(assignment),
            ],
          );
        }
        return ListView(
          key: const ValueKey('helper_dashboard'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(SoloDimensions.screenPadding),
          children: [Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Card(
              child: SwitchListTile(
                title: const AppText('Helping Mode'),
                subtitle: Text(
                  mode.enabled
                      ? 'Choose skills and share a fresh location to receive offers.'
                      : 'Turn on to help other travelers. You stay in control.',
                ),
                value: mode.enabled,
                onChanged: _busy || _refreshingLocation
                    ? null
                    : (value) {
                        if (!value) setState(() { _autoRefresh = false; _consent = false; });
                        _do(() => repository.setHelpingMode(mode, value));
                      },
              ),
            ),
            const SizedBox(height: 12),
            if (mode.enabled) ...[
              _availabilityStatus(context, data),
              const SizedBox(height: 16),
            ],
            Column(
              key: const ValueKey('helper_incoming_offers'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppText('Incoming requests', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                if (!mode.enabled)
                  const _Quiet('Turn on Helping Mode to receive offers.')
                else if (data.offers.where((o) => o.isPending).isEmpty)
                  _HelpSection(children: [
                    Icon(Icons.inbox_outlined, size: 30, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(height: 8),
                    AppText('No offers right now', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    const AppText('New ones appear here automatically.', textAlign: TextAlign.center),
                  ]),
                for (final offer in data.offers.where((o) => o.isPending))
                  Padding(key: ValueKey(offer.offerId), padding: const EdgeInsets.only(bottom: 10), child: _offerCard(offer)),
              ],
            ),
            if (mode.enabled) ...[
              const SizedBox(height: 16),
              Card(
                key: const ValueKey('helper_availability_setup'),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  key: const PageStorageKey('helper_settings'),
                  maintainState: true,
                  initiallyExpanded: !data.availability.isFresh || data.skills.isEmpty,
                  shape: const Border(),
                  collapsedShape: const Border(),
                  leading: const Icon(Icons.settings_outlined),
                  title: const AppText('Set up availability'),
                  subtitle: const AppText('Skills and location settings'),
                  children: [_skillsCard(context, data), _availabilityCard(context, data)],
                ),
              ),
            ],
            const SizedBox(height: 20),
            ListenableBuilder(listenable: _completed, builder: (context, _) {
              final rows = _completed.data;
              if (rows == null) {
                return _completed.isLoading ? const _Quiet('Loading completed assistance…') :
                  OutlinedButton.icon(onPressed: _completed.load, icon: const Icon(Icons.refresh), label: const AppText('Retry assistance history'));
              }
              if (rows.isEmpty) return const _Quiet('Your completed assistance and ratings will appear here.');
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                AppText('Latest completed help', style: Theme.of(context).textTheme.titleMedium),
                if (_completed.failure != null) const _Quiet('Could not refresh ratings. Showing last saved results.'),
                _ReceivedRatingCard(row: rows.first),
                OutlinedButton.icon(icon: const Icon(Icons.history), label: const AppText('Assistance history'),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _HelperHistory(repository: repository)))),
              ]);
            }),
          ])],
        );
      },
    );
  }

  Widget _availabilityStatus(BuildContext context, _HelperData data) {
    final available = data.availability;
    final colors = Theme.of(context).colorScheme;
    final ready = available.isFresh && data.skills.isNotEmpty && _data.failure == null;
    final needsRefresh = available.isAvailable && !ready;
    final background = ready ? colors.primaryContainer : needsRefresh ? colors.errorContainer : colors.surfaceContainerHighest;
    final foreground = ready ? colors.onPrimaryContainer : needsRefresh ? colors.onErrorContainer : colors.onSurfaceVariant;
    return _HelpSection(children: [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(ready ? Icons.check_circle_outline : Icons.info_outline, color: foreground),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AppText(ready ? 'Available for matching' : needsRefresh ? 'Location or availability needs refreshing' : 'Not available yet', style: TextStyle(fontWeight: FontWeight.w800, color: foreground)),
            if (available.lastAvailabilityAt != null)
              Text('Last availability update: ${_formatHelpClock(available.lastAvailabilityAt!)}', style: TextStyle(fontSize: 12, color: foreground)),
          ])),
        ]),
      ),
      if (_data.failure != null) const Padding(padding: EdgeInsets.only(top: 8), child: AppText('Could not refresh availability. Pull down to try again.')),
      if (_heartbeatMessage != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_heartbeatMessage!, style: TextStyle(color: colors.error))),
      if (_autoRefresh) const Padding(padding: EdgeInsets.only(top: 8), child: AppText('Automatic GPS refresh enabled.')),
      if (available.isAvailable) ...[
        const SizedBox(height: 10),
        SoloButton(label: 'Go unavailable', secondary: true,
          onPressed: _busy || _refreshingLocation ? null : () => _goUnavailable(available)),
      ],
    ]);
  }

  Widget _availabilityCard(BuildContext context, _HelperData data) {
    final available = data.availability;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
            const Divider(),
            const SizedBox(height: 8),
            if (data.skills.isEmpty) const Padding(padding: EdgeInsets.only(top: 8), child: AppText('Select at least one helping skill above.')),
            const SizedBox(height: 8),
            HelpLocationPicker(
              helperNote: 'Used for matching. Live tracking with an assigned requester is separate.',
              onChanged: (value) => setState(() { _location = value; _autoRefresh = false; _consent = false; }),
              onCleared: () => setState(() { _location = null; _autoRefresh = false; _consent = false; }),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _consent,
              title: AppText('Share this point for matching', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              subtitle: const AppText('GPS refreshes every 30 seconds while this Help Me tab is visible. Manual places need manual updates. Go unavailable to stop receiving offers.'),
              onChanged: _busy || _refreshingLocation ? null : (value) {
                if (value != true && available.isAvailable) { _goUnavailable(available); }
                else { setState(() { _consent = value ?? false; if (!_consent) _autoRefresh = false; }); }
              },
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _showArea,
              title: AppText('Show my approximate area to eligible nearby requests', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              subtitle: const AppText('Optional. No exact GPS pin before acceptance. Applies when you go available or update your location.'),
              onChanged: _busy || _refreshingLocation ? null : (value) async {
                setState(() => _showArea = value ?? false);
                if (value != true) {
                  try { await widget.repository.hideHelperArea(); }
                  catch (_) { if (mounted) setState(() => _heartbeatMessage = 'Could not hide the area immediately. It expires shortly.'); }
                }
              },
            ),
            const SizedBox(height: 8),
            if (!_busy && !_refreshingLocation && (!_consent || _location == null || data.skills.isEmpty))
              Padding(padding: const EdgeInsets.only(bottom: 8), child: AppText(
                data.skills.isEmpty ? 'Select at least one helping skill above.' : _location == null ? 'Choose a location to continue.' : 'Allow location sharing to continue.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              )),
            SoloButton(label: available.isAvailable ? 'Update location' : 'Go available', isLoading: _busy,
              onPressed: _consent && _location != null && data.skills.isNotEmpty && !_refreshingLocation ? () => _goAvailable(data) : null),
        ],
      ),
    );
  }

  Widget _skillsCard(BuildContext context, _HelperData data) {
    return ListenableBuilder(
      listenable: _categories,
      builder: (context, _) {
        final categories = _categories.data?.categories ?? const <String>[];

        return Padding(
            padding: const EdgeInsets.all(SoloSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  'Help I can offer',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Wrap(
                  spacing: SoloSpacing.sm,
                  runSpacing: SoloSpacing.sm,
                  children: [
                    for (final code in categories)
                      FilterChip(
                        avatar: Icon(_helpCategoryIcon(code), size: 18),
                        label: AppText(categoryLabel(code)),
                        selected: data.skills.contains(code),
                        onSelected: _busy || _refreshingLocation
                            ? null
                            : (selected) {
                                final next = [...data.skills];
                                selected ? next.add(code) : next.remove(code);
                                _do(() => widget.repository.setSkills(next));
                              },
                      ),
                  ],
                ),
              ],
            ),
        );
      },
    );
  }

  Widget _offerCard(HelpOffer offer) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(SoloSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(12)), child: Icon(_helpCategoryIcon(offer.categoryCode), color: Theme.of(context).colorScheme.onPrimaryContainer)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(categoryLabel(offer.categoryCode), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                Text(categoryLabel(offer.urgency), style: TextStyle(color: offer.urgency.toUpperCase() == 'URGENT' ? Theme.of(context).colorScheme.error : Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
              ])),
            ]),
            const SizedBox(height: 6),
            Row(children: [const Icon(Icons.location_on_outlined, size: 18), const SizedBox(width: 6), Expanded(child: Text(offer.locationLabel?.startsWith('Near ') == true ? offer.locationLabel! : 'Near ${offer.locationLabel ?? 'an approximate area'}'))]),
            Text(
              'Offer expires ${_formatHelpClock(offer.expiresAt)}',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: SoloSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: SoloButton(
                    label: 'Decline',
                    secondary: true,
                    onPressed: _busy || _refreshingLocation
                        ? null
                        : () => _do(
                            () =>
                                widget.repository.respond(offer, accept: false),
                            notice: 'Help offer declined.',
                          ),
                  ),
                ),
                const SizedBox(width: SoloSpacing.sm),
                Expanded(
                  child: SoloButton(
                    label: 'Accept',
                    isLoading: _busy,
                    onPressed: _refreshingLocation ? null : () => _do(
                      () => widget.repository.respond(offer, accept: true),
                      notice: 'Help offer accepted.',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openJourney(HelpAssignment assignment) async {
    if (_busy || _refreshingLocation) return;
    final yes = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Start helping?'),
      content: const AppText('Your live GPS and navigation ETA will be shared with the assigned requester while the navigation screen is open. Google Navigation processes locations when you start road guidance. You can stop at any time.'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const AppText('Not now')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const AppText('Continue'))],
    ));
    if (yes != true || !mounted || _busy || _refreshingLocation) return;
    if (assignment.canMarkOnTheWay) {
      final ok = await _do(() async { final latest = await widget.repository.assignment(assignment.assignmentId); if (latest.canMarkOnTheWay) await widget.repository.markProgress(latest, 'ON_THE_WAY'); else if (latest.status != 2) throw StateError('Assignment no longer active'); });
      if (!ok || !mounted) return;
    }
    helperNavigationActive.value = true;
    try {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HelpJourneyScreen(repository: widget.repository, assignment: assignment)));
    } finally {
      helperNavigationActive.value = false;
    }
    if (mounted) await _data.load();
  }

  Widget _assignmentCard(HelpAssignment assignment) {
    return Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Icon(assignment.status == 3 ? Icons.check_circle_outline : Icons.volunteer_activism_outlined,
          size: 52, color: SoloColors.brand),
        const SizedBox(height: 12),
        AppText(assignment.status == 3 ? 'You have arrived' : 'Help request accepted', textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 6),
        AppText(assignment.status == 3 ? 'Waiting for the requester to confirm assistance is complete.' :
          'Navigate to the requester when they share their location.', textAlign: TextAlign.center),
        const SizedBox(height: 20),
        if (assignment.canMarkOnTheWay || assignment.canMarkArrived)
          SoloButton(label: 'Navigate to requester', isLoading: _busy,
            onPressed: _busy || _refreshingLocation ? null : () => _openJourney(assignment)),
        if (assignment.canMarkArrived) ...[
          const SizedBox(height: 8),
          SoloButton(label: 'I have arrived', secondary: true, isLoading: _busy,
            onPressed: () => _do(() => widget.repository.markProgress(assignment, 'ARRIVED'), notice: 'Arrival confirmed.')),
        ],
        const SizedBox(height: 8),
        TextButton(onPressed: _busy ? null : () async {
          final yes = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
            title: const AppText('Withdraw assistance?'), content: const AppText('The traveler will need another helper.'),
            actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const AppText('Keep helping')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const AppText('Withdraw'))]));
          if (yes == true && mounted) await _do(() => widget.repository.withdraw(assignment, reason: 'Unable to help'), notice: 'Assistance withdrawn.');
        }, child: const AppText('Withdraw assistance')),
      ],
    )));
  }
}

final class _Quiet extends StatelessWidget {
  const _Quiet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: SoloSpacing.xs),
    child: Text(text, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
  );
}

/// Completion is a separate state. The new request form is not mounted until Done.
final class _RequestOutcome extends StatefulWidget {
  const _RequestOutcome({super.key, required this.request, required this.repository, required this.onDone});
  final HelpRequest request;
  final HelpMeApiRepository repository;
  final VoidCallback onDone;
  @override
  State<_RequestOutcome> createState() => _RequestOutcomeState();
}

final class _RequestOutcomeState extends State<_RequestOutcome> {
  late Future<bool> _rated = widget.repository.hasFeedback(widget.request.requestId);
  @override
  Widget build(BuildContext context) {
    final completed = widget.request.status == HelpStatus.completed;
    final assignment = widget.request.assignment;
    return Card(child: Padding(padding: const EdgeInsets.all(24), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Icon(completed ? Icons.check_circle_outline : Icons.info_outline, size: 64,
          color: completed ? SoloColors.brand : SoloPalette.warning),
        const SizedBox(height: 16),
        Text(completed ? 'Help completed!' : HelpStatus.label(widget.request.status),
          textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(completed ? 'Thank you for using Help Me.' : 'You can ask for help again whenever you need it.', textAlign: TextAlign.center),
        if (completed && assignment != null) ...[
          const SizedBox(height: 18),
          ListTile(contentPadding: EdgeInsets.zero,
            leading: ProfilePhotoAvatar(travelerId: assignment.helperUserId, radius: 24,
              backgroundColor: SoloColors.surfaceMuted, child: Icon(Icons.person, color: SoloColors.brand)),
            title: Text(assignment.helperName.isEmpty ? 'Your helper' : assignment.helperName),
            subtitle: AppText(categoryLabel(widget.request.categoryCode))),
        ],
        if (completed) ...[
          const SizedBox(height: 12),
          FutureBuilder<bool>(future: _rated, builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return OutlinedButton.icon(onPressed: () => setState(() { _rated = widget.repository.hasFeedback(widget.request.requestId); }), icon: const Icon(Icons.refresh), label: const AppText('Retry feedback status'));
            if (snapshot.data == true) return const ListTile(contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.check_circle, color: SoloPalette.forest), title: AppText('Feedback submitted'), subtitle: AppText('Thank you for rating your helper.'));
            return SoloButton(label: 'Rate your helper', onPressed: () async {
              final sent = await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(builder: (_) => _FeedbackPage(request: widget.request, repository: widget.repository)));
              if (!mounted) return;
              setState(() { _rated = sent == true ? Future<bool>.value(true) : widget.repository.hasFeedback(widget.request.requestId); });
            });
          }),
        ],
        const SizedBox(height: 12),
        SoloButton(label: 'Back to Help Me', secondary: completed, onPressed: widget.onDone),
      ],
    )));
  }
}

final class _RequestHistory extends StatelessWidget {
  const _RequestHistory({required this.requests, required this.repository});
  final List<HelpRequest> requests;
  final HelpMeApiRepository repository;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('My help history')),
    body: SafeArea(child: ListView.separated(padding: const EdgeInsets.all(16),
      itemCount: requests.length, separatorBuilder: (_, _) => const Divider(),
      itemBuilder: (context, index) {
        final request = requests[index];
        return ListTile(title: AppText(categoryLabel(request.categoryCode)),
          subtitle: AppText(HelpStatus.label(request.status)),
          trailing: request.status == HelpStatus.completed ? const Icon(Icons.chevron_right) : null,
          onTap: request.status != HelpStatus.completed ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (context) => Scaffold(
            appBar: AppBar(title: const AppText('Completed assistance')),
            body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
              _RequestOutcome(request: request, repository: repository, onDone: () => Navigator.of(context).pop()),
            ])),
          ))));
      },
    )),
  );
}

/// One rating per completed request, with its own focused screen.
final class _FeedbackPage extends StatefulWidget {
  const _FeedbackPage({required this.request, required this.repository});
  final HelpRequest request;
  final HelpMeApiRepository repository;
  @override
  State<_FeedbackPage> createState() => _FeedbackPageState();
}

final class _FeedbackPageState extends State<_FeedbackPage> {
  final _comment = TextEditingController();
  int _stars = 0;
  bool _busy = false, _sent = false;
  String? _error;
  @override
  void dispose() { _comment.dispose(); super.dispose(); }
  Future<void> _submit() async {
    if (_busy || _stars < 1 || _sent) return;
    setState(() { _busy = true; _error = null; });
    try {
      await widget.repository.submitFeedback(widget.request.requestId, _stars, _comment.text);
      if (mounted) setState(() => _sent = true);
    } catch (error) {
      // A lost response may mean the first submission actually succeeded.
      try {
        final given = await widget.repository.hasFeedback(widget.request.requestId);
        if (mounted && given) setState(() => _sent = true);
        else if (mounted) setState(() => _error = _explain(error));
      } catch (_) { if (mounted) setState(() => _error = _explain(error)); }
    } finally { if (mounted) setState(() => _busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: AppText(_sent ? 'Thank you' : 'Rate your helper')),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(24), children: [
      Icon(_sent ? Icons.check_circle_outline : Icons.star_outline, size: 64, color: SoloColors.brand),
      const SizedBox(height: 18),
      AppText(_sent ? 'Feedback submitted!' : 'How was your experience?', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 8),
      AppText(_sent ? 'Your helper can now see your rating.' : 'Rate the assistance you received.', textAlign: TextAlign.center),
      const SizedBox(height: 24),
      if (!_sent) ...[
        Row(children: [for (var i = 1; i <= 5; i++) Expanded(child: IconButton(
          tooltip: '$i ${i == 1 ? 'star' : 'stars'}',
          icon: Icon(i <= _stars ? Icons.star : Icons.star_border, color: SoloPalette.warning, size: 30),
          onPressed: _busy ? null : () => setState(() => _stars = i),
        ))]),
        if (_stars > 0) Text('$_stars / 5', textAlign: TextAlign.center),
        const SizedBox(height: 20),
        TextField(controller: _comment, enabled: !_busy, maxLength: 200, maxLines: 3,
          decoration: const InputDecoration(label: AppText('Comment (optional)'))),
        if (_error != null) Text(_error!, style: const TextStyle(color: SoloPalette.danger)),
        const SizedBox(height: 12),
        SoloButton(label: 'Submit feedback', isLoading: _busy, onPressed: _stars == 0 ? null : _submit),
      ] else SoloButton(label: 'Done', onPressed: () => Navigator.pop(context, true)),
    ])),
  );
}

final class _ReceivedRatingCard extends StatelessWidget {
  const _ReceivedRatingCard({required this.row});
  final Map<String, Object?> row;
  @override
  Widget build(BuildContext context) {
    final stars = row['stars'];
    final when = DateTime.tryParse(row['completedAt']?.toString() ?? '')?.toLocal();
    return Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Icon(Icons.check_circle_outline, color: SoloColors.brand), const SizedBox(width: 8),
          Expanded(child: Text('${categoryLabel(row['categoryCode']?.toString() ?? 'Help')} completed', style: Theme.of(context).textTheme.titleMedium))]),
        if (when != null) Text(MaterialLocalizations.of(context).formatMediumDate(when)),
        const SizedBox(height: 8),
        if (stars is num && stars >= 1 && stars <= 5) ...[
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (var i = 1; i <= 5; i++) Icon(i <= stars ? Icons.star : Icons.star_border, color: SoloPalette.warning, size: 22),
            const SizedBox(width: 8), Text('${stars.toInt()} / 5'),
          ]),
          const AppText('Rating received'),
        ] else const AppText('Waiting for feedback'),
      ],
    )));
  }
}

final class _HelperHistory extends StatefulWidget {
  const _HelperHistory({required this.repository});
  final HelpMeApiRepository repository;
  @override
  State<_HelperHistory> createState() => _HelperHistoryState();
}
final class _HelperHistoryState extends State<_HelperHistory> {
  late final Loadable<List<Map<String, Object?>>> _history = Loadable(widget.repository.completedAssistance);
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (mounted && !_history.isLoading && (ModalRoute.of(context)?.isCurrent ?? false) &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) unawaited(_history.load());
    });
  }
  @override
  void dispose() { _timer?.cancel(); _history.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const AppText('Assistance history')),
    body: SafeArea(child: LoadableView<List<Map<String, Object?>>>(source: _history,
      builder: (context, rows) => ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
        if (_history.failure != null) const _Quiet('Could not refresh ratings. Showing last saved results.'),
        if (rows.isEmpty) const _Quiet('No completed assistance yet.'),
        for (final row in rows) _ReceivedRatingCard(row: row),
      ]),
    )),
  );
}

IconData _helpCategoryIcon(String code) {
  final value = code.toUpperCase();
  if (value.contains('DIRECTION')) return Icons.signpost_outlined;
  if (value.contains('TRANSPORT')) return Icons.directions_car_outlined;
  if (value.contains('LANGUAGE')) return Icons.translate;
  return Icons.volunteer_activism_outlined;
}
