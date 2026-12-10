import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../shared/state/loadable.dart';
import '../../../home/application/saved_places_store.dart';
import '../../domain/trip_models.dart';
import '../../infrastructure/trip_planning_api_repository.dart';
import 'planner_ui.dart';
import 'trip_planner_screen.dart';
import 'trip_start_screen.dart';

/// My Trips (screen 12): the traveler's saved trips from the server, with
/// search and a trip-length / status filter.
final class MyTripsScreen extends StatefulWidget {
  const MyTripsScreen({super.key, required this.repository, this.saved});

  final TripPlanningApiRepository repository;
  final SavedPlacesStore? saved;

  @override
  State<MyTripsScreen> createState() => _MyTripsScreenState();
}

final class _MyTripsScreenState extends State<MyTripsScreen> {
  late final Loadable<List<TripListItem>> _trips = Loadable(
    widget.repository.trips,
  );

  String _query = '';
  String _filter = 'All Trips';

  static const _filters = [
    'All Trips',
    'Upcoming',
    'In Progress',
    'Completed',
    'Day Trips',
    'Multi-day',
  ];

  @override
  void initState() {
    super.initState();
    _trips
      ..addListener(_changed)
      ..load();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _trips
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  bool _matches(TripListItem t) {
    final needle = _query.trim().toLowerCase();
    if (needle.isNotEmpty &&
        !t.title.toLowerCase().contains(needle) &&
        !t.districtName.toLowerCase().contains(needle)) {
      return false;
    }
    return switch (_filter) {
      'Upcoming' => t.status == 'Saved' || t.status == 'Draft',
      'In Progress' => t.status == 'InProgress',
      'Completed' => t.status == 'Completed',
      'Day Trips' => t.totalDays <= 1,
      'Multi-day' => t.totalDays > 1,
      _ => true,
    };
  }

  Future<void> _open(TripListItem trip) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TripStartScreen(
          tripId: trip.tripId,
          repository: widget.repository,
          saved: widget.saved,
        ),
      ),
    );
    if (mounted) await _trips.load();
  }

  Future<void> _plan() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TripPlannerScreen(
          repository: widget.repository,
          saved: widget.saved,
        ),
      ),
    );
    if (mounted) await _trips.load();
  }

  @override
  Widget build(BuildContext context) {
    final all = _trips.data;
    final shown = all?.where(_matches).toList() ?? const <TripListItem>[];

    return PlannerScaffold(
      key: const Key('my_trips'),
      title: 'My Trips',
      onBack: () => Navigator.of(context).maybePop(),
      actions: [
        IconButton(
          tooltip: 'Refresh',
          icon: const Icon(Icons.refresh),
          onPressed: _trips.load,
        ),
      ],
      footer: PlannerButton(
        '+ Plan Another Trip',
        key: const Key('my_trips_plan'),
        onPressed: _plan,
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('my_trips_search'),
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hint: AppText('Search my trips…'),
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            DropdownButton<String>(
              key: const Key('my_trips_filter'),
              value: _filter,
              underline: const SizedBox.shrink(),
              items: [
                for (final f in _filters)
                  DropdownMenuItem(value: f, child: Text(f)),
              ],
              onChanged: (v) => setState(() => _filter = v ?? _filter),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (_trips.isLoading && all == null)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_trips.failure != null && all == null)
          PlannerNotice(
            _trips.failure!.userMessage,
            icon: Icons.cloud_off,
            color: Colors.red,
            action: TextButton(
              onPressed: _trips.load,
              child: const AppText('Try again'),
            ),
          )
        else if (all != null && all.isEmpty)
          const PlannerNotice(
            'You have no saved trips yet. Plan your first trip and it will appear here.',
            icon: Icons.luggage_outlined,
          )
        else if (shown.isEmpty)
          const PlannerNotice('No trips match your search or filter.')
        else
          for (final trip in shown) _card(trip),
      ],
    );
  }

  Widget _card(TripListItem trip) {
    return PlannerPanel(
      key: Key('my_trip_${trip.tripId}'),
      onTap: () => _open(trip),
      child: Row(
        children: [
          PlannerPhoto(
            name: trip.title,
            district: trip.districtName,
            width: 104,
            height: 86,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trip.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: PlannerColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${trip.totalStops} Places • ${tripLengthLabel(trip.totalDays)}',
                  style: const TextStyle(color: PlannerColors.muted),
                ),
                Text(
                  '${trip.districtName} • ${formatDay(trip.startDate)}',
                  style: const TextStyle(
                    color: PlannerColors.muted,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                TripStatusChip(trip.status),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: PlannerColors.green),
        ],
      ),
    );
  }
}
