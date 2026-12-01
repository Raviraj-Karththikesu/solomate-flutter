import 'package:flutter/material.dart';

import '../../../core/theme/solo_tokens.dart';
import '../../../shared/state/loadable.dart';
import '../../../shared/widgets/solo_hero_app_bar.dart';
import '../../../shared/widgets/loadable_view.dart';
import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import '../../home/presentation/widgets/destination_photo.dart';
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

  final _query = TextEditingController();
  String _status = 'All';

  @override
  void initState() {
    super.initState();
    _trips.load();
  }

  @override
  void dispose() {
    _query.dispose();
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
      appBar: soloHeroAppBar(
        title: 'My Trips',
        subtitle: 'Your saved trips and plans. Pick a district, choose places and go.',
      ),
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
          builder: (context, all) {
            final needle = _query.text.trim().toLowerCase();
            final trips = [
              for (final t in all)
                if ((_status == 'All' ||
                        t.status.toLowerCase() == _status.toLowerCase()) &&
                    (needle.isEmpty ||
                        t.title.toLowerCase().contains(needle) ||
                        t.districtName.toLowerCase().contains(needle)))
                  t,
            ];

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                SoloDimensions.screenPadding,
                SoloSpacing.md,
                SoloDimensions.screenPadding,
                120,
              ),
              itemCount: trips.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: SoloSpacing.sm),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        key: const Key('trips_search'),
                        controller: _query,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Search my trips',
                          prefixIcon: Icon(Icons.search),
                        ),
                      ),
                      const SizedBox(height: SoloSpacing.sm),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final label in const [
                              'All',
                              'Draft',
                              'Saved',
                              'Active',
                              'Completed',
                              'Cancelled',
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  key: Key('trips_chip_$label'),
                                  label: Text(label),
                                  selected: _status == label,
                                  onSelected: (_) =>
                                      setState(() => _status = label),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (trips.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(
                            child: Text(
                              'No trips match.',
                              key: Key('trips_none_match'),
                            ),
                          ),
                        ),
                    ],
                  );
                }

                final trip = trips[index - 1];

                return Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _open(trip),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 92,
                          height: 92,
                          child: DestinationPhoto(
                            name: trip.title,
                            district: trip.districtName,
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  trip.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${trip.districtName} - ${trip.totalStops} places - ${trip.totalDays} days',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                Text(
                                  '${formatDay(trip.startDate)} - ${formatDay(trip.endDate)}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                const SizedBox(height: 4),
                                TripStatusChip(trip.status),
                              ],
                            ),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
