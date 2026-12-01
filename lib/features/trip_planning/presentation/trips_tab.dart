import 'package:flutter/material.dart';

import '../../../core/theme/solo_palette.dart';
import '../../../core/theme/solo_tokens.dart';
import '../../../shared/state/loadable.dart';
import '../../../shared/widgets/loadable_view.dart';
import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'trip_detail_screen.dart';
import 'trip_wizard_screen.dart';

/// The Trip Planning tab: My Trips (TP-12) with a way to plan a new one.
final class TripsTab extends StatefulWidget {
  const TripsTab({super.key, required this.repository});

  final TripPlanningApiRepository repository;

  @override
  State<TripsTab> createState() => _TripsTabState();
}

final class _TripsTabState extends State<TripsTab> {
  late final Loadable<List<TripListItem>> _trips = Loadable(
    widget.repository.trips,
  );

  @override
  void dispose() {
    _trips.dispose();
    super.dispose();
  }

  Future<void> _plan() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TripWizardScreen(repository: widget.repository),
      ),
    );
    if (mounted) await _trips.load();
  }

  Future<void> _open(TripListItem trip) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TripDetailScreen(
          tripId: trip.tripId,
          repository: widget.repository,
        ),
      ),
    );
    if (mounted) await _trips.load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My trips')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('plan_trip'),
        onPressed: _plan,
        icon: const Icon(Icons.add_road),
        label: const Text('Plan a trip'),
      ),
      body: SafeArea(
        child: LoadableView<List<TripListItem>>(
          source: _trips,
          loadingMessage: 'Loading your trips...',
          isEmpty: (items) => items.isEmpty,
          emptyTitle: 'No trips yet',
          emptyMessage:
              'Pick a district, choose places and get a day-by-day plan.',
          emptyActionLabel: 'Plan your first trip',
          onEmptyAction: _plan,
          builder: (context, trips) => ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              SoloDimensions.screenPadding,
              SoloSpacing.md,
              SoloDimensions.screenPadding,
              96,
            ),
            itemCount: trips.length,
            separatorBuilder: (_, _) => const SizedBox(height: SoloSpacing.sm),
            itemBuilder: (context, index) {
              final trip = trips[index];

              return Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  onTap: () => _open(trip),
                  title: Text(
                    trip.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${trip.districtName}\n${formatDay(trip.startDate)} - ${formatDay(trip.endDate)} - ${trip.totalStops} stops',
                  ),
                  isThreeLine: true,
                  trailing: TripStatusChip(trip.status),
                  leading: const CircleAvatar(
                    backgroundColor: SoloPalette.sage,
                    foregroundColor: SoloPalette.forest,
                    child: Icon(Icons.map_outlined),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
