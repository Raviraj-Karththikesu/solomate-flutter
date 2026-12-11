import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';

import '../../../../shared/widgets/profile_photo_avatar.dart';
import '../../domain/trip_match_models.dart';
import '../connect_me_controller.dart';
import '../widgets/traveler_card.dart';
import 'traveler_details_screen.dart';

class TripMatchScreen extends StatefulWidget {
  const TripMatchScreen({super.key});

  @override
  State<TripMatchScreen> createState() => _TripMatchScreenState();
}

class _TripMatchScreenState extends State<TripMatchScreen> {
  ConnectMeController? _live;
  TripMatchState? _state;
  TripMatchResults? _results;
  String? _selected;
  String? _error;
  bool _busy = false;
  bool _initialized = false;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _live = ConnectMeScope.maybeOf(context);
    if (!_initialized) {
      _initialized = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _refresh();
        _timer = Timer.periodic(const Duration(seconds: 30), (_) {
          if (mounted && ModalRoute.of(context)?.isCurrent == true && !_busy &&
              _state?.sharedTripId != null) {
            _refresh();
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _perform(Future<void> Function(ConnectMeController live) action) async {
    final live = _live;
    if (!mounted || _busy || live == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _results = null;
    });
    try {
      await action(live);
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _error = ConnectMeController.explain(error);
          _state = null;
          _results = null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load(ConnectMeController live, TripMatchState state) async {
    if (!mounted) return;
    setState(() {
      _state = state;
      final ids = state.trips.map((t) => t.id);
      _selected = state.sharedTripId ?? (ids.contains(_selected) ? _selected : null);
    });
    final id = state.sharedTripId;
    if (id != null) {
      final matches = await live.repository.tripMatches(id);
      if (mounted && matches.tripId == id) setState(() => _results = matches);
    }
  }

  Future<void> _refresh() => _perform((live) async {
    await _load(live, await live.repository.tripMatchState());
  });

  Future<void> _enable() async {
    final id = _selected;
    if (id == null || _busy) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enable Trip Match?'),
        content: const Text('For up to two hours, other opted-in travelers with a matching saved trip can see your profile, that your district and dates overlap, and a similarity score based on selected interests and attractions. Your exact dates, itinerary, notes and coordinates are not returned. Stop sharing at any time.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const AppText('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const AppText('Enable matching')),
        ],
      ),
    );
    if (!mounted || accepted != true) return;
    await _perform((live) async => _load(live, await live.repository.enableTripMatch(id)));
  }

  Future<void> _disable() => _perform((live) async {
    await live.repository.disableTripMatch();
    await _load(live, await live.repository.tripMatchState());
  });

  Future<void> _view(TripMatchTraveler person) async {
    await Navigator.of(context).push<void>(connectMeRoute<void>(context, (_) =>
      TravelerDetailsScreen(tripMatchScore: person.score, traveler: TravelerCardData(
        id: person.id, name: person.name, subtitle: person.country,
        interests: const [], isVerified: person.verified,
      )),
    ));
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final results = _results;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final active = state?.sharedTripId != null;
    return Scaffold(
      appBar: AppBar(title: const AppText('Trip Match'), actions: [
        IconButton(tooltip: 'Refresh matches', onPressed: _busy ? null : _refresh,
          icon: const Icon(Icons.refresh)),
      ]),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.travel_explore, size: 32, color: colors.onPrimaryContainer),
            const SizedBox(height: 12),
            Text('Find travelers planning a similar trip', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: colors.onPrimaryContainer)),
            const SizedBox(height: 8),
            Text('Only travelers who explicitly opt in for a saved trip can match. Sharing lasts up to two hours and resets on backend restart.', style: theme.textTheme.bodyMedium?.copyWith(color: colors.onPrimaryContainer)),
          ]),
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_live == null) const Padding(padding: EdgeInsets.symmetric(vertical: 20),
          child: Text('Connect Me is unavailable.')),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          TextButton(onPressed: _busy ? null : _refresh, child: const AppText('Try again')),
          OutlinedButton(onPressed: _busy ? null : _disable, child: const AppText('Stop sharing')),
        ],
        if (state != null) ...[
          const SizedBox(height: 16),
          if (!state.discoveryEnabled) const Text('Turn on profile discovery in Discover Travelers first.'),
          if (state.trips.isEmpty) const Text('No upcoming saved trips. Create and save a trip in Trip Planning first.'),
          if (state.trips.isNotEmpty) ...[
            AppText('Choose your saved trip', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final trip in state.trips)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                elevation: 0,
                color: _selected == trip.id ? colors.primaryContainer : colors.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: _selected == trip.id ? colors.primary : colors.outlineVariant)),
                child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                enabled: !_busy && !active,
                selected: _selected == trip.id,
                leading: Icon(_selected == trip.id ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                title: Text(trip.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                subtitle: Text('${trip.district}\n${trip.start} – ${trip.end}'),
                isThreeLine: true,
                onTap: _busy || active ? null : () => setState(() => _selected = trip.id),
              )),
          ],
          const SizedBox(height: 12),
          if (active) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(14)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.verified_user_outlined, color: colors.onPrimaryContainer),
                const SizedBox(width: 10),
                Expanded(child: Text('Sharing enabled until ${state.expiresAt?.toLocal().toString().split('.').first ?? 'expiry'}. Stop sharing before selecting another trip.', style: TextStyle(color: colors.onPrimaryContainer))),
              ]),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: _busy ? null : _disable,
              icon: const Icon(Icons.visibility_off_outlined), label: const AppText('Stop sharing')),
          ] else if (state.discoveryEnabled && state.trips.isNotEmpty)
            FilledButton.icon(style: FilledButton.styleFrom(minimumSize: const Size(0, 52)), onPressed: _busy || _selected == null ? null : _enable,
              icon: const Icon(Icons.travel_explore), label: const AppText('Enable Trip Match')),
        ],
        if (results != null) ...[
          const SizedBox(height: 20),
          AppText('Matching travelers', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          if (results.travelers.isEmpty) const Text('No matching travelers yet. Both travelers must opt in with saved trips in the same district and overlapping dates.'),
          for (final person in results.travelers)
            Card(margin: const EdgeInsets.only(bottom: 12), elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: colors.outlineVariant)), child: Padding(padding: const EdgeInsets.all(16), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  ProfilePhotoAvatar(travelerId: person.id, radius: 26,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    child: const Icon(Icons.person_outline)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(person.name, style: theme.textTheme.titleMedium),
                    Text('${person.country}${person.verified ? ' · Verified email' : ''}'),
                  ])),
                  Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(12)), child: Text('${person.score}%', style: theme.textTheme.titleMedium?.copyWith(color: colors.onPrimaryContainer, fontWeight: FontWeight.w800))),
                ]),
                const SizedBox(height: 12),
                const Text('Same destination · Overlapping travel dates'),
                Text('${person.sharedInterests} shared interests · ${person.sharedAttractions} shared attractions'),
                const SizedBox(height: 8),
                Align(alignment: Alignment.centerRight, child: FilledButton(
                  onPressed: () => _view(person), child: const AppText('View Profile'))),
              ],
            ))),
          if (results.hasMore) const Text('Showing the top 50 matches.'),
        ],
      ])))),
    );
  }
}
