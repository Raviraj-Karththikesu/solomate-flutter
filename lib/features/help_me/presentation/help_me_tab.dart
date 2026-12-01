import 'dart:async';

import 'package:flutter/material.dart';

import '../../../shared/widgets/solo_hero_app_bar.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/theme/solo_palette.dart';
import '../../../core/theme/solo_tokens.dart';
import '../../../shared/state/loadable.dart';
import '../../../shared/widgets/loadable_view.dart';
import '../../../shared/widgets/solo_feedback_widgets.dart';
import '../../trip_planning/domain/trip_models.dart';
import '../domain/help_models.dart';
import '../infrastructure/help_me_api_repository.dart';

String _explain(Object error) {
  final failure = failureOf(error);

  return switch (failure.code) {
    'ACTIVE_REQUEST_EXISTS' =>
      'You already have an active help request. Finish or cancel it first.',
    'VERSION_CONFLICT' || 'CONCURRENCY_CONFLICT' =>
      'This changed in the meantime. Pull down to refresh and try again.',
    'NO_ELIGIBLE_HELPERS' => 'No helper is available nearby right now.',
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
  const HelpMeTab({super.key, required this.repository});

  final HelpMeApiRepository repository;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: soloHeroAppBar(
          title: 'HelpMe',
          subtitle: 'A nearby SoloMate user to assist you, whenever you need it.',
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
        body: SafeArea(
          child: TabBarView(
            children: [
              _NeedHelpView(repository: repository),
              _HelperView(repository: repository),
            ],
          ),
        ),
      ),
    );
  }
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
      title: const Text('Emergency'),
      content: Text(
        'HelpMe is for non-emergency help from other travelers. It does not contact emergency services.\n\n$message',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

// ---- Requester ----------------------------------------------------------------

final class _NeedHelpView extends StatefulWidget {
  const _NeedHelpView({required this.repository});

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
  Timer? _poll;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _categories.load();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) {
      final active = _active;
      if (active != null && mounted) _requests.load();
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

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(SoloDimensions.screenPadding),
          children: [
            _disclaimer(),
            const SizedBox(height: SoloSpacing.md),
            if (active != null)
              _ActiveRequestCard(
                request: active,
                repository: widget.repository,
                onChanged: _requests.load,
              )
            else
              ListenableBuilder(
                listenable: _categories,
                builder: (context, _) {
                  final categories = _categories.data;
                  if (categories == null) {
                    return const Padding(
                      padding: EdgeInsets.all(SoloSpacing.lg),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  return _CreateRequestForm(
                    categories: categories,
                    repository: widget.repository,
                    onCreated: _requests.load,
                  );
                },
              ),
            if (active == null &&
                past.isNotEmpty &&
                past.first.status == HelpStatus.completed) ...[
              const SizedBox(height: SoloSpacing.md),
              _FeedbackCard(
                key: ValueKey(past.first.requestId),
                request: past.first,
                repository: widget.repository,
              ),
            ],
            if (past.isNotEmpty) ...[
              const SizedBox(height: SoloSpacing.lg),
              Text(
                'Earlier requests',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final request in past.take(10))
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(categoryLabel(request.categoryCode)),
                  subtitle: Text(
                    request.details,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text(HelpStatus.label(request.status)),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _disclaimer() => Container(
    padding: const EdgeInsets.all(SoloSpacing.sm),
    decoration: BoxDecoration(
      color: SoloPalette.informationSurface,
      borderRadius: BorderRadius.circular(SoloRadius.md),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, size: 18, color: SoloPalette.information),
        SizedBox(width: SoloSpacing.sm),
        Expanded(
          child: Text(
            'HelpMe connects you with nearby travelers for non-emergency help. A reply is not guaranteed. In danger, call local emergency services.',
            style: TextStyle(color: SoloPalette.information, fontSize: 12),
          ),
        ),
      ],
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
  TripAnchor _place = TripAnchor.all.first;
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
    if (!_consent) {
      setState(
        () => _error =
            'Allow sharing your approximate location so helpers can find you.',
      );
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
        place: _place,
        shareLocation: _consent,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Ask for help', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: SoloSpacing.sm),
        DropdownButtonFormField<String>(
          initialValue: _category,
          decoration: const InputDecoration(labelText: 'What kind of help?'),
          items: [
            for (final code in widget.categories.categories)
              DropdownMenuItem(value: code, child: Text(categoryLabel(code))),
          ],
          onChanged: (value) => setState(() => _category = value ?? _category),
        ),
        const SizedBox(height: SoloSpacing.sm),
        DropdownButtonFormField<String>(
          initialValue: _urgency,
          decoration: const InputDecoration(labelText: 'How urgent?'),
          items: [
            for (final code in widget.categories.urgencies)
              DropdownMenuItem(value: code, child: Text(categoryLabel(code))),
          ],
          onChanged: (value) => setState(() => _urgency = value ?? _urgency),
        ),
        const SizedBox(height: SoloSpacing.sm),
        TextField(
          key: const Key('help_details'),
          controller: _details,
          maxLines: 4,
          maxLength: 500,
          decoration: const InputDecoration(
            labelText: 'Describe what you need',
            hintText:
                'I am lost near the fort and need directions to the station.',
          ),
        ),
        DropdownButtonFormField<TripAnchor>(
          initialValue: _place,
          decoration: const InputDecoration(
            labelText: 'Where are you?',
            helperText: 'Choose the nearest place. Helpers see only an approximate area.',
          ),
          items: [
            for (final anchor in TripAnchor.all)
              DropdownMenuItem(value: anchor, child: Text(anchor.name)),
          ],
          onChanged: (value) => setState(() => _place = value ?? _place),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _consent,
          title: const Text(
            'I agree to share this approximate location with helpers',
          ),
          onChanged: (value) => setState(() => _consent = value ?? false),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: SoloSpacing.sm),
            child: Text(
              _error!,
              style: const TextStyle(color: SoloPalette.danger),
            ),
          ),
        SizedBox(
          width: double.infinity,
          child: SoloButton(
            label: 'Find nearby helpers',
            isLoading: _busy,
            onPressed: _submit,
          ),
        ),
      ],
    );
  }
}

final class _ActiveRequestCard extends StatefulWidget {
  const _ActiveRequestCard({
    required this.request,
    required this.repository,
    required this.onChanged,
  });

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
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);

    try {
      await action();
      await widget.onChanged();
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_explain(error))));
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
      child: Padding(
        padding: const EdgeInsets.all(SoloSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (searching)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  const Icon(
                    Icons.volunteer_activism,
                    color: SoloPalette.emerald,
                  ),
                const SizedBox(width: SoloSpacing.sm),
                Expanded(
                  child: Text(
                    HelpStatus.label(request.status),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: SoloSpacing.sm),
            Text(
              '${categoryLabel(request.categoryCode)} - ${categoryLabel(request.urgency)}',
            ),
            Text(request.details),
            if (request.locationLabel != null)
              Text(
                'Near ${request.locationLabel}',
                style: const TextStyle(color: SoloPalette.mutedText),
              ),
            if (searching)
              const Padding(
                padding: EdgeInsets.only(top: SoloSpacing.sm),
                child: Text(
                  'We are asking eligible nearby travelers. This request expires automatically if nobody accepts.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            if (assignment != null) ...[
              const Divider(height: SoloSpacing.lg),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: SoloPalette.sage,
                  foregroundColor: SoloPalette.forest,
                  child: Icon(Icons.person),
                ),
                title: Text(
                  assignment.helperName.isEmpty
                      ? 'Your helper'
                      : assignment.helperName,
                ),
                subtitle: Text(assignment.statusLabel),
              ),
            ],
            const SizedBox(height: SoloSpacing.sm),
            Wrap(
              spacing: SoloSpacing.sm,
              children: [
                if (request.status == HelpStatus.arrived)
                  SoloButton(
                    label: 'Mark as completed',
                    isLoading: _busy,
                    onPressed: () => _run(
                      'Complete this request?',
                      'Confirm that you received the help.',
                      () => widget.repository.complete(request),
                    ),
                  ),
                SoloButton(
                  label: 'Cancel request',
                  secondary: true,
                  onPressed: _busy
                      ? null
                      : () => _run(
                          'Cancel this request?',
                          'Helpers will no longer see it. Cancelling does not guarantee a helper is told right away.',
                          () => widget.repository.cancel(
                            request,
                            reason: 'Cancelled by requester',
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
}

// ---- Helper -------------------------------------------------------------------

final class _HelperView extends StatefulWidget {
  const _HelperView({required this.repository});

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
    with AutomaticKeepAliveClientMixin {
  late final Loadable<_HelperData> _data = Loadable(_fetch);
  late final Loadable<HelpCategories> _categories = Loadable(
    widget.repository.categories,
  );
  TripAnchor _place = TripAnchor.all.first;
  bool _consent = false;
  bool _busy = false;
  Timer? _poll;

  @override
  bool get wantKeepAlive => true;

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
    _categories.load();
    _poll = Timer.periodic(const Duration(seconds: 6), (_) {
      if (mounted && (_data.data?.mode.enabled ?? false)) _data.load();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _data.dispose();
    _categories.dispose();
    super.dispose();
  }

  Future<void> _do(Future<void> Function() action) async {
    setState(() => _busy = true);

    try {
      await action();
      await _data.load();
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_explain(error))));
      }
    }

    if (mounted) setState(() => _busy = false);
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

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(SoloDimensions.screenPadding),
          children: [
            Card(
              child: SwitchListTile(
                title: const Text('Helping Mode'),
                subtitle: Text(
                  mode.enabled
                      ? 'You can receive offers from nearby travelers.'
                      : 'Turn on to help other travelers. You stay in control.',
                ),
                value: mode.enabled,
                onChanged: _busy
                    ? null
                    : (value) =>
                          _do(() => repository.setHelpingMode(mode, value)),
              ),
            ),
            if (mode.enabled) ...[
              const SizedBox(height: SoloSpacing.sm),
              _availabilityCard(context, data),
              const SizedBox(height: SoloSpacing.sm),
              _skillsCard(context, data),
            ],
            const SizedBox(height: SoloSpacing.md),
            Text('Active help', style: Theme.of(context).textTheme.titleSmall),
            if (data.assignments.isEmpty)
              const _Quiet('You have no active assignment.'),
            for (final assignment in data.assignments)
              _assignmentCard(assignment),
            const SizedBox(height: SoloSpacing.md),
            Text('Offers', style: Theme.of(context).textTheme.titleSmall),
            if (!mode.enabled)
              const _Quiet('Turn on Helping Mode to receive offers.')
            else if (data.offers.where((o) => o.isPending).isEmpty)
              const _Quiet(
                'No offers right now. New ones appear here automatically.',
              ),
            for (final offer in data.offers.where((o) => o.isPending))
              _offerCard(offer),
          ],
        );
      },
    );
  }

  Widget _availabilityCard(BuildContext context, _HelperData data) {
    final available = data.availability;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(SoloSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Availability', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: SoloSpacing.xs),
            Text(
              available.isAvailable
                  ? 'You are available${available.hasUsableLocation ? '' : ' (share your location again to keep receiving offers)'}.'
                  : 'You are not available. Offers need your availability and a recent approximate location.',
            ),
            DropdownButtonFormField<TripAnchor>(
              initialValue: _place,
              decoration: const InputDecoration(labelText: 'Where are you?'),
              items: [
                for (final anchor in TripAnchor.all)
                  DropdownMenuItem(value: anchor, child: Text(anchor.name)),
              ],
              onChanged: (value) => setState(() => _place = value ?? _place),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _consent,
              title: const Text(
                'Share this approximate location while I am available',
              ),
              onChanged: (value) => setState(() => _consent = value ?? false),
            ),
            Wrap(
              spacing: SoloSpacing.sm,
              children: [
                SoloButton(
                  label: available.isAvailable
                      ? 'Update location'
                      : 'Go available',
                  isLoading: _busy,
                  onPressed: _consent
                      ? () => _do(
                          () => widget.repository.setAvailability(
                            available,
                            isAvailable: true,
                            place: _place,
                            shareLocation: true,
                          ),
                        )
                      : null,
                ),
                if (available.isAvailable)
                  SoloButton(
                    label: 'Go unavailable',
                    secondary: true,
                    onPressed: _busy
                        ? null
                        : () => _do(
                            () => widget.repository.setAvailability(
                              available,
                              isAvailable: false,
                              place: _place,
                              shareLocation: false,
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

  Widget _skillsCard(BuildContext context, _HelperData data) {
    return ListenableBuilder(
      listenable: _categories,
      builder: (context, _) {
        final categories = _categories.data?.categories ?? const <String>[];

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(SoloSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Help I can offer',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Wrap(
                  spacing: SoloSpacing.sm,
                  children: [
                    for (final code in categories)
                      FilterChip(
                        label: Text(categoryLabel(code)),
                        selected: data.skills.contains(code),
                        onSelected: _busy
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
            Text(
              '${categoryLabel(offer.categoryCode)} - ${categoryLabel(offer.urgency)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text('Near ${offer.locationLabel ?? 'an approximate area'}'),
            Text(
              'Offer expires ${formatClock(offer.expiresAt)}',
              style: const TextStyle(
                fontSize: 12,
                color: SoloPalette.mutedText,
              ),
            ),
            const SizedBox(height: SoloSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: SoloButton(
                    label: 'Decline',
                    secondary: true,
                    onPressed: _busy
                        ? null
                        : () => _do(
                            () =>
                                widget.repository.respond(offer, accept: false),
                          ),
                  ),
                ),
                const SizedBox(width: SoloSpacing.sm),
                Expanded(
                  child: SoloButton(
                    label: 'Accept',
                    isLoading: _busy,
                    onPressed: () => _do(
                      () => widget.repository.respond(offer, accept: true),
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

  Widget _assignmentCard(HelpAssignment assignment) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(SoloSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'You are helping a traveler - ${assignment.statusLabel}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: SoloSpacing.sm),
            Wrap(
              spacing: SoloSpacing.sm,
              children: [
                if (assignment.canMarkOnTheWay)
                  SoloButton(
                    label: 'I am on the way',
                    isLoading: _busy,
                    onPressed: () => _do(
                      () => widget.repository.markProgress(
                        assignment,
                        'ON_THE_WAY',
                      ),
                    ),
                  ),
                if (assignment.canMarkArrived)
                  SoloButton(
                    label: 'I have arrived',
                    isLoading: _busy,
                    onPressed: () => _do(
                      () =>
                          widget.repository.markProgress(assignment, 'ARRIVED'),
                    ),
                  ),
                SoloButton(
                  label: 'Withdraw',
                  secondary: true,
                  onPressed: _busy
                      ? null
                      : () => _do(
                          () => widget.repository.withdraw(
                            assignment,
                            reason: 'Unable to help',
                          ),
                        ),
                ),
              ],
            ),
            if (assignment.status == 3)
              const Padding(
                padding: EdgeInsets.only(top: SoloSpacing.sm),
                child: Text(
                  'Waiting for the traveler to confirm the help is complete.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

final class _Quiet extends StatelessWidget {
  const _Quiet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: SoloSpacing.xs),
    child: Text(text, style: const TextStyle(color: SoloPalette.mutedText)),
  );
}

/// H7: one 1-5 star rating with an optional comment after a completed request.
final class _FeedbackCard extends StatefulWidget {
  const _FeedbackCard({
    super.key,
    required this.request,
    required this.repository,
  });

  final HelpRequest request;
  final HelpMeApiRepository repository;

  @override
  State<_FeedbackCard> createState() => _FeedbackCardState();
}

final class _FeedbackCardState extends State<_FeedbackCard> {
  final _comment = TextEditingController();
  bool? _alreadyGiven;
  int _stars = 0;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.repository.hasFeedback(widget.request.requestId).then((given) {
      if (mounted) setState(() => _alreadyGiven = given);
    });
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_stars < 1) {
      setState(() => _error = 'Choose 1 to 5 stars.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await widget.repository.submitFeedback(
        widget.request.requestId,
        _stars,
        _comment.text,
      );
      if (mounted) setState(() => _alreadyGiven = true);
    } on Object catch (error) {
      if (mounted) setState(() => _error = _explain(error));
    }

    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_alreadyGiven != false) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(SoloSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'How did it go?',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    tooltip: '$i star',
                    icon: Icon(
                      i <= _stars ? Icons.star : Icons.star_border,
                      color: SoloPalette.warning,
                    ),
                    onPressed: () => setState(() => _stars = i),
                  ),
              ],
            ),
            TextField(
              controller: _comment,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: 'Comment (optional)',
              ),
            ),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: SoloPalette.danger)),
            SoloButton(
              label: 'Send feedback',
              isLoading: _busy,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
