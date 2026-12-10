import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'place_detail_screen.dart';
import 'trip_draft.dart';
import 'trip_ui.dart';

/// Reference 04. The existing wizard owns the draft and navigation.
class TripSelectedPlacesScreen extends StatelessWidget {
  const TripSelectedPlacesScreen({
    super.key,
    required this.draft,
    required this.repository,
    required this.photoAsset,
    required this.onView,
    required this.onAddMore,
    required this.onEdit,
  });
  final TripDraft draft;
  final TripPlanningApiRepository repository;
  final String? Function(Attraction) photoAsset;
  final ValueChanged<Attraction> onView;
  final VoidCallback onAddMore;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => ReorderableListView.builder(
    padding: const EdgeInsets.only(bottom: 12),
    buildDefaultDragHandles: false,
    itemCount: draft.stops.length,
    onReorderItem: draft.moveStop,
    header: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 150,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/home/dest_ella.jpg',
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const ColoredBox(color: tripGreen),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xE6003029), Color(0x44003029)],
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(15, 18, 12, 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppText(
                            'Your Selected Places',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              height: 1.05,
                            ),
                          ),
                          SizedBox(height: 7),
                          AppText(
                            'Review your selections and create your trip plan.',
                            style: TextStyle(color: Colors.white, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.map_outlined, color: Colors.white, size: 52),
                  ],
                ),
              ),
            ],
          ),
        ),
        Transform.translate(
          offset: const Offset(0, -10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _filterSummary(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
          child: Row(
            children: [
              const Icon(Icons.explore_outlined, color: tripGreen, size: 27),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Selected Places (${draft.stops.length})',
                  style: const TextStyle(
                    color: tripInk,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onAddMore,
                icon: const Icon(Icons.add, size: 17),
                label: const AppText('Add More'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: tripGreen,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                ),
              ),
            ],
          ),
        ),
        if (draft.stops.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              'No selected places. Tap Add More to choose attractions.',
              textAlign: TextAlign.center,
            ),
          ),
      ],
    ),
    itemBuilder: (context, index) => _stopCard(context, index),
    footer: Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: _overview(),
    ),
  );

  Widget _filterSummary() {
    final names = draft.interests
        .where((i) => draft.interestIds.contains(i.id))
        .map((i) => i.name)
        .join(', ');
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(9, 9, 7, 9),
        child: Row(
          children: [
            const Icon(Icons.location_on, color: tripGreen, size: 23),
            const SizedBox(width: 4),
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppText('District', style: TextStyle(fontSize: 10)),
                  Text(
                    draft.district?.name ?? 'Not selected',
                    maxLines: 2,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 34, child: VerticalDivider(width: 10)),
            const Icon(Icons.grid_view_rounded, color: tripGreen, size: 19),
            const SizedBox(width: 4),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppText('Interests', style: TextStyle(fontSize: 10)),
                  Text(
                    names.isEmpty ? 'All interests' : names,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            OutlinedButton(
              onPressed: onEdit,
              style: OutlinedButton.styleFrom(
                foregroundColor: tripGreen,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                minimumSize: const Size(0, 34),
              ),
              child: const AppText('Edit'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stopCard(BuildContext context, int index) {
    final stop = draft.stops[index];
    final place = stop.attraction;
    final categories = draft.interests
        .where((i) => place.interestIds.contains(i.id))
        .map((i) => i.name)
        .join(' · ');
    return Padding(
      key: ValueKey(place.attractionId),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ReorderableDragStartListener(
                    index: index,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: 25,
                        horizontal: 1,
                      ),
                      child: Icon(
                        Icons.drag_indicator,
                        color: tripGreen,
                        size: 22,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 86,
                    child: Column(
                      children: [
                        TripPlacePhoto(
                          repository: repository,
                          place: place,
                          asset: photoAsset(place),
                          height: 89,
                        ),
                        TripPlaceCredits(place: place),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          place.name,
                          style: const TextStyle(
                            fontSize: 16,
                            color: tripInk,
                            fontWeight: FontWeight.w900,
                            height: 1.12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.location_on,
                              size: 14,
                              color: tripGreen,
                            ),
                            const SizedBox(width: 2),
                            Expanded(
                              child: Text(
                                place.address ??
                                    draft.district?.name ??
                                    'Location unavailable',
                                style: const TextStyle(fontSize: 11),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        if (place.category != null || categories.isNotEmpty)
                          Text(
                            place.category ?? categories,
                            style: const TextStyle(
                              fontSize: 11,
                              color: tripGreen,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        if (place.distanceKm != null)
                          Container(
                            margin: const EdgeInsets.only(top: 3),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE4F4DB),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Text(
                              '${place.distanceKm!.toStringAsFixed(1)} km',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF174D2D),
                              ),
                            ),
                          ),
                        OutlinedButton(
                          onPressed: () => onView(place),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: tripGreen,
                            padding: const EdgeInsets.symmetric(horizontal: 9),
                            minimumSize: const Size(0, 30),
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const AppText(
                            'View Details →',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove ${place.name}',
                    onPressed: () => draft.removeStop(index),
                    icon: const Icon(
                      Icons.cancel_outlined,
                      color: Colors.red,
                      size: 23,
                    ),
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 36,
                    ),
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
              const Divider(height: 12),
              Row(
                children: [
                  const Expanded(
                    child: AppText(
                      'Visit duration',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Shorter visit',
                    onPressed: () => draft.adjustMinutes(index, -15),
                    icon: const Icon(Icons.remove_circle_outline, size: 20),
                    visualDensity: VisualDensity.compact,
                  ),
                  Text(
                    '${stop.visitMinutes} min',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Longer visit',
                    onPressed: () => draft.adjustMinutes(index, 15),
                    icon: const Icon(Icons.add_circle_outline, size: 20),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _overview() {
    final estimate = draft.estimate;
    final visit = draft.stops.fold<int>(
      0,
      (total, stop) => total + stop.visitMinutes,
    );
    final travel = estimate?.isAvailable == true
        ? estimate!.durationSeconds
        : null;
    final distance = estimate?.isAvailable == true
        ? estimate!.distanceMeters
        : null;
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
              color: tripMint,
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: const Row(
              children: [
                Icon(Icons.calendar_month, color: tripGreen),
                SizedBox(width: 7),
                AppText(
                  'Trip Overview',
                  style: TextStyle(
                    color: tripInk,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Row(
              children: [
                _stat(Icons.place_outlined, 'Places', '${draft.stops.length}'),
                const SizedBox(height: 52, child: VerticalDivider(width: 8)),
                _stat(
                  Icons.route,
                  'Road distance',
                  distance == null ? 'Pending' : formatDistance(distance),
                ),
                const SizedBox(height: 52, child: VerticalDivider(width: 8)),
                _stat(
                  Icons.schedule,
                  travel == null ? 'Visit time' : 'Est. time',
                  formatDuration(visit * 60 + (travel ?? 0)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 9),
            child: Column(
              children: [
                Text(
                  travel == null
                      ? 'Road distance and driving time are calculated when you create the trip plan.'
                      : 'Driving + visit time, excluding scheduled breaks.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11),
                ),
                if (draft.stops.isNotEmpty && distance == null)
                  TextButton(
                    onPressed: draft.estimating ? null : draft.calculate,
                    child: Text(
                      draft.estimating
                          ? 'Calculating…'
                          : 'Calculate road estimate',
                    ),
                  ),
                if (draft.estimateFailure != null)
                  Text(
                    draft.estimateFailure!.userMessage,
                    style: const TextStyle(fontSize: 11, color: Colors.red),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(IconData icon, String label, String value) => Expanded(
    child: Column(
      children: [
        Icon(icon, color: tripGreen, size: 26),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 11),
        ),
        Text(
          value,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: tripInk,
            fontSize: 15,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );
}
