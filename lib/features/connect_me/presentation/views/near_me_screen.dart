import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../shared/widgets/profile_photo_avatar.dart';
import '../../domain/near_me_models.dart';
import '../connect_me_controller.dart';
import '../widgets/traveler_card.dart';
import 'traveler_details_screen.dart';
import '../widgets/near_me_area_map.dart';
import 'package:solomate_flutter/core/location/location_access.dart';

class NearMeScreen extends StatefulWidget {
  const NearMeScreen({super.key});

  @override
  State<NearMeScreen> createState() => _NearMeScreenState();
}

class _NearMeScreenState extends State<NearMeScreen> {
  ConnectMeController? _live;
  NearMeState? _state;
  NearMeResults? _results;
  String? _error;
  bool _busy = false, _initialized = false;
  Timer? _timer, _expiryTimer;
  bool _showMap = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _live = ConnectMeScope.maybeOf(context);
    if (!_initialized) {
      _initialized = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _refresh();
        _timer = Timer.periodic(const Duration(seconds: 20), (_) {
          if (mounted && !_busy && ModalRoute.of(context)?.isCurrent == true) {
            _refresh();
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _expiryTimer?.cancel();
    super.dispose();
  }

  Future<void> _perform(Future<void> Function(ConnectMeController) action) async {
    final live = _live;
    if (!mounted || _busy || live == null) return;
    setState(() { _busy = true; _error = null; _results = null; });
    try {
      await action(live);
    } on Object catch (error) {
      if (mounted) setState(() {
        _error = error is FormatException ? error.message : ConnectMeController.explain(error);
        _expiryTimer?.cancel();
        _state = null;
        _results = null;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _load(ConnectMeController live, NearMeState state) async {
    if (!mounted) return;
    _expiryTimer?.cancel();
    setState(() => _state = state);
    final expiresAt = state.expiresAt;
    if (expiresAt != null && expiresAt.isAfter(DateTime.now())) {
      _expiryTimer = Timer(expiresAt.difference(DateTime.now()), () {
        if (!mounted) return;
        setState(() {
          _results = null;
          _state = NearMeState(state.discoveryEnabled, null, state.retryAt);
        });
      });
    }
    if (state.expiresAt != null && state.expiresAt!.isAfter(DateTime.now())) {
      final results = await live.repository.nearbyTravelers();
      if (mounted && state.expiresAt!.isAfter(DateTime.now())) {
        setState(() => _results = results);
      }
    }
  }

  Future<void> _refresh() => _perform((live) async {
    await _load(live, await live.repository.nearMeState());
  });

  Future<void> _enable() async {
    if (_busy) return;
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Enable Near Me?'),
      content: const Text('For 15 minutes, other opted-in travelers in the same approximate area can see your profile. Only a coarse area from your device is sent; no exact coordinates, distance or live tracking are shared. The area stays fixed until expiry. You can stop sharing at any time.'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const AppText('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Use my approximate area'))],
    ));
    if (!mounted || accepted != true) return;
    await _perform((live) async {
      if (!kIsWeb) {
        // Asks the standard way and offers Settings when blocked or off.
        await LocationAccessGuide.ensure(
          purpose: 'find travelers near you',
          interactive: true,
        );
        if (!await Geolocator.isLocationServiceEnabled()) {
          throw const FormatException('Turn on Location in your device settings.');
        }
        var permission = await Geolocator.checkPermission();
        if (permission != LocationPermission.always && permission != LocationPermission.whileInUse) {
          throw const FormatException('Allow location access in your device settings.');
        }
      }
      final Position position;
      try {
        position = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 20)));
      } on Object {
        throw const FormatException('Could not obtain your location. Check location permission and try again.');
      }
      if (!mounted) return;
      final area = NearbyArea.fromPosition(position.latitude, position.longitude);
      await _load(live, await live.repository.enableNearMe(area));
    });
  }

  Future<void> _disable() => _perform((live) async {
    await live.repository.disableNearMe();
    await _load(live, await live.repository.nearMeState());
  });

  Future<void> _view(NearbyTraveler person) async {
    await Navigator.of(context).push<void>(connectMeRoute<void>(context, (_) => TravelerDetailsScreen(
      traveler: TravelerCardData(id: person.id, name: person.name, subtitle: person.country,
        interests: const [], isVerified: person.verified),
    )));
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final results = _results;
    final area = state?.area;
    final theme = Theme.of(context);
    final active = state?.expiresAt?.isAfter(DateTime.now()) == true;
    final cooling = state?.retryAt?.isAfter(DateTime.now()) == true;
    String localTime(DateTime? value) => value?.toLocal().toString().split('.').first ?? '';
    return Scaffold(appBar: AppBar(title: const AppText('Near Me'), actions: [
      IconButton(tooltip: 'Refresh nearby travelers', onPressed: _busy ? null : _refresh, icon: const Icon(Icons.refresh)),
    ]), body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
      AppText('Discover travelers in your area', style: theme.textTheme.titleLarge),
      const SizedBox(height: 8),
      const Text('Near Me uses an approximate area of about 11 km across in Sri Lanka, not an exact search radius. Both travelers must opt in. Sharing lasts 15 minutes, even if you leave this screen, and resets on backend restart.'),
      if (_busy) const LinearProgressIndicator(),
      if (_live == null) const Text('Connect Me is unavailable.'),
      if (_error != null) ...[
        const SizedBox(height: 12), Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        TextButton(onPressed: _busy ? null : _refresh, child: const AppText('Try again')),
        OutlinedButton(onPressed: _busy ? null : _disable, child: const AppText('Stop sharing')),
      ],
      if (state != null) ...[
        const SizedBox(height: 16),
        if (!state.discoveryEnabled) const Text('Turn on profile discovery in Discover Travelers first.'),
        if (active) ...[
          Card(child: ListTile(leading: const Icon(Icons.location_on_outlined), title: const Text('Approximate area sharing active'),
            subtitle: Text('Expires ${localTime(state.expiresAt)}'))),
          OutlinedButton.icon(onPressed: _busy ? null : _disable, icon: const Icon(Icons.visibility_off_outlined), label: const AppText('Stop sharing')),
        ] else if (cooling)
          Text('Sharing stopped or invalidated. You can enable a new area after ${localTime(state.retryAt)}.')
        else if (state.discoveryEnabled)
          FilledButton.icon(onPressed: _busy ? null : _enable, icon: const Icon(Icons.my_location), label: const AppText('Enable Near Me')),
      ],
      if (active) ...[
        const SizedBox(height: 20),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, icon: Icon(Icons.list), label: AppText('List View')),
            ButtonSegment(value: true, icon: Icon(Icons.map_outlined), label: AppText('Map View')),
          ],
          selected: {_showMap},
          onSelectionChanged: (selection) => setState(() => _showMap = selection.single),
        ),
        if (_showMap) ...[
          const SizedBox(height: 12),
          if (area != null)
            NearMeAreaMap(
              key: ValueKey('${area.latitudeCell}:${area.longitudeCell}'),
              area: area,
              travelerCount: results?.travelers.length,
              hasMore: results?.hasMore ?? false,
            )
          else
            const Text('Shared area is unavailable. Refresh or restart with the updated backend.'),
          const SizedBox(height: 8),
          const Text('The shaded area is shared by you and your matches. The group marker is the area centre, not anyone’s GPS location. Select a profile below.'),
        ],
      ],
      if (active && results != null) ...[
        const SizedBox(height: 20), AppText('Travelers in your area', style: theme.textTheme.titleLarge),
        if (results.travelers.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 16),
          child: Text('No travelers in your approximate area yet. Nearby people must enable Near Me too.')),
        for (final person in results.travelers)
          Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
            Row(children: [ProfilePhotoAvatar(travelerId: person.id, radius: 26,
              backgroundColor: theme.colorScheme.surfaceContainerHighest, child: const Icon(Icons.person_outline)),
              const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(person.name, style: theme.textTheme.titleMedium), Text('${person.country}${person.verified ? ' · Verified email' : ''}'),
                const Text('Same approximate area'),
              ]))]),
            Align(alignment: Alignment.centerRight, child: FilledButton(onPressed: () => _view(person), child: const AppText('View Profile'))),
          ]))),
        if (results.hasMore) const Text('Showing up to 50 travelers.'),
      ],
    ])));
  }
}
