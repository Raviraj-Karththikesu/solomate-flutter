import 'package:flutter/material.dart';

import '../../../core/theme/solo_palette.dart';
import '../../../core/theme/solo_tokens.dart';
import '../../../shared/widgets/solo_feedback_widgets.dart';
import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'trip_detail_screen.dart';
import 'trip_wizard_screen.dart';

/// TP-11: shown only after the server confirmed the trip was stored.
final class TripSavedScreen extends StatelessWidget {
  const TripSavedScreen({
    super.key,
    required this.trip,
    required this.repository,
    this.wasEdit = false,
  });

  final TripDetails trip;
  final TripPlanningApiRepository repository;
  final bool wasEdit;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(SoloDimensions.screenPadding),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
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
              const SizedBox(height: SoloSpacing.xl),
              SizedBox(
                width: double.infinity,
                child: SoloButton(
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
                child: SoloButton(
                  label: 'Plan another trip',
                  secondary: true,
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(
                      builder: (_) => TripWizardScreen(repository: repository),
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: () =>
                    Navigator.of(context).popUntil((route) => route.isFirst),
                child: const Text('Back to My Trips'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
