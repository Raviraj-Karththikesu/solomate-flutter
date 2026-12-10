import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../core/theme/solo_palette.dart';
import '../../../core/theme/solo_tokens.dart';
import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'trip_detail_screen.dart';
import 'trip_wizard_screen.dart';
import 'trip_ui.dart';
import 'trips_tab.dart';

/// TP-11: shown only after the server confirmed the trip was stored.
final class TripSavedScreen extends StatelessWidget {
  const TripSavedScreen({
    super.key,
    required this.trip,
    required this.repository,
    this.wasEdit = false,
    this.returnToMyTrips = false,
    this.startFailed = false,
  });

  final TripDetails trip;
  final TripPlanningApiRepository repository;
  final bool wasEdit;
  final bool returnToMyTrips;
  final bool startFailed;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: tripPlanningTheme(),
      child: Scaffold(
        appBar: AppBar(title: const AppText('SoloMate | Trip Planner')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(SoloDimensions.screenPadding),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: TripHero(
                    title: trip.title,
                    subtitle: trip.districtName,
                    district: trip.districtName,
                  ),
                ),
                const SizedBox(height: 16),
                const Icon(
                  Icons.check_circle,
                  size: 72,
                  color: SoloPalette.emerald,
                ),
                const SizedBox(height: SoloSpacing.md),
                Text(
                  wasEdit ? 'Trip updated' : 'Trip saved',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: SoloSpacing.sm),
                Text(
                  '${trip.title} is stored in My Trips. This is a plan, not a booking.',
                  textAlign: TextAlign.center,
                ),
                if (startFailed)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Your trip was saved, but could not start. Open the trip to retry Start Trip.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF805200)),
                    ),
                  ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AppText(
                          'Trip Overview',
                          style: TextStyle(
                            color: tripGreen,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            Chip(label: Text('${trip.totalStops} places')),
                            Chip(
                              label: Text(
                                '${trip.days.length} itinerary day(s)',
                              ),
                            ),
                            if (trip.totalDistanceMeters != null)
                              Chip(
                                label: Text(
                                  formatDistance(trip.totalDistanceMeters),
                                ),
                              ),
                            if (trip.totalTravelDurationSeconds != null)
                              Chip(
                                label: Text(
                                  formatDuration(
                                    trip.totalTravelDurationSeconds,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        for (final day in trip.days) ...[
                          Text(
                            'Day ${day.dayNumber} · ${formatDay(day.localDate)}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          for (final stop in day.stops)
                            ListTile(
                              dense: true,
                              leading: const Icon(
                                Icons.place_outlined,
                                color: tripGreen,
                              ),
                              title: Text(stop.attractionName),
                              subtitle: Text(formatClock(stop.arrival)),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: SoloSpacing.xl),
                SizedBox(
                  width: double.infinity,
                  child: TripActionButton(
                    label: 'View trip',
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (_) => TripDetailScreen(
                          tripId: trip.tripId,
                          repository: repository,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: SoloSpacing.sm),
                SizedBox(
                  width: double.infinity,
                  child: TripActionButton(
                    label: 'Plan another trip',
                    secondary: true,
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (_) => TripWizardScreen(
                          repository: repository,
                          returnToMyTrips: returnToMyTrips,
                        ),
                      ),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    if (returnToMyTrips) {
                      Navigator.of(context).pop();
                    } else {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute<void>(
                          builder: (_) => TripsTab(repository: repository),
                        ),
                      );
                    }
                  },
                  child: const AppText('My Trips'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
