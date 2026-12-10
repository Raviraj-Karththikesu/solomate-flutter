import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'place_detail_screen.dart';
import 'trip_draft.dart';
import 'trip_ui.dart';

/// Reference 06: real scheduled itinerary and road map, sharing the wizard draft.
class TripItineraryPreview extends StatefulWidget {
  const TripItineraryPreview({
    super.key,
    required this.draft,
    required this.repository,
    required this.photoAsset,
    required this.onView,
    required this.onEdit,
    required this.onEditDates,
    required this.map,
    required this.conflict,
    required this.notice,
  });
  final TripDraft draft;
  final TripPlanningApiRepository repository;
  final String? Function(Attraction) photoAsset;
  final ValueChanged<Attraction> onView;
  final VoidCallback onEdit;
  final VoidCallback onEditDates;
  final Widget Function(RouteEstimate) map;
  final Widget Function(RouteEstimate) conflict;
  final Widget Function(String) notice;

  @override
  State<TripItineraryPreview> createState() => _TripItineraryPreviewState();
}

class _TripItineraryPreviewState extends State<TripItineraryPreview> {
  bool _mapMode = false;
  int _selectedDay = 1;
  TripDraft get draft => widget.draft;

  String get _dateRange {
    final from = draft.startDate, to = draft.endDate;
    if (from == null || to == null) return 'Dates not selected';
    return from == to
        ? formatDay(from)
        : '${formatDay(from)} – ${formatDay(to)}';
  }

  String _clock(DateTime? value) {
    if (value == null) return 'Time pending';
    // Proposed arrivals are UTC instants. The itinerary uses Sri Lanka time.
    final local = value.toUtc().add(const Duration(hours: 5, minutes: 30));
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    return '$hour:${local.minute.toString().padLeft(2, '0')} ${local.hour < 12 ? 'AM' : 'PM'}';
  }

  String _totalTime(RouteEstimate? estimate) {
    final seconds = estimate?.durationSeconds;
    if (estimate?.isAvailable != true || seconds == null) return 'Pending';
    final visit = draft.stops.fold<int>(
      0,
      (sum, stop) => sum + stop.visitMinutes * 60,
    );
    return formatDuration(seconds + visit);
  }

  String get _interests {
    final names = draft.interests
        .where((i) => draft.interestIds.contains(i.id))
        .map((i) => i.name)
        .join(', ');
    return names.isEmpty ? 'All interests' : names;
  }

  @override
  Widget build(BuildContext context) {
    final estimate = draft.estimate;
    final available = estimate?.isAvailable == true;
    return ListView(
      padding: const EdgeInsets.only(bottom: 12),
      children: [
        _hero(),
        if (!_mapMode)
          Transform.translate(
            offset: const Offset(0, -10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _filterSummary(estimate),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _tab(
                      'Itinerary',
                      Icons.format_list_bulleted,
                      !_mapMode,
                      () => setState(() => _mapMode = false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _tab(
                      'Map View',
                      Icons.map_outlined,
                      _mapMode,
                      () => setState(() => _mapMode = true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (!_mapMode)
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_month,
                      color: tripGreen,
                      size: 25,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _mapMode
                            ? 'Trip Map'
                            : 'Trip Itinerary${estimate == null || estimate.days.isEmpty ? '' : ' (${estimate.days.length} ${estimate.days.length == 1 ? 'Day' : 'Days'})'}',
                        style: const TextStyle(
                          color: tripInk,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: widget.onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 15),
                      label: const AppText('Edit Plan'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: tripGreen,
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 8),
              if (draft.estimating)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Column(
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 10),
                      AppText('Calculating your route…'),
                    ],
                  ),
                )
              else if (draft.estimateFailure != null) ...[
                widget.notice(draft.estimateFailure!.userMessage),
                TripActionButton(
                  label: 'Try again',
                  onPressed: draft.calculate,
                ),
              ] else if (estimate == null)
                TripActionButton(
                  label: 'Calculate route',
                  onPressed: draft.calculate,
                )
              else ...[
                if (!available)
                  widget.notice(
                    'A complete road route is unavailable. Try again or edit your plan.',
                  ),
                if (estimate.isConflict) widget.conflict(estimate),
                if (_mapMode) ...[
                  widget.map(estimate),
                  const SizedBox(height: 8),
                  _mapDays(estimate),
                ] else if (estimate.days.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'No scheduled stops yet. Adjust your plan or switch to Map View.',
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  for (final day in estimate.days)
                    _day(day, showDay: estimate.days.length > 1),
                const SizedBox(height: 10),
                _summary(estimate),
                if (estimate.days.length > 1)
                  widget.notice(
                    'Plans with stops on more than one day cannot be saved until overnight scheduling is supported.',
                  ),
                if (estimate.warnings.isNotEmpty)
                  Card(
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                      leading: const Icon(Icons.info_outline, color: tripGreen),
                      title: const AppText(
                        'Plan notes & warnings',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      children: [
                        for (final warning in estimate.warnings.toSet())
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                warning,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // The provider returns one continuous polyline. Day selection filters the
  // itinerary only; never pretend that a subset is a separate road route.
  Widget _mapDays(RouteEstimate estimate) {
    final count = draft.tripDays > 0 ? draft.tripDays : 1;
    final active = _selectedDay.clamp(1, count).toInt();
    final days = {for (final day in estimate.days) day.dayNumber: day};
    final selected = days[active];
    final district = draft.district?.name ?? 'Trip';
    final legs = <String, RouteLeg>{
      for (final leg in estimate.legs)
        if (leg.toAttractionId != null) leg.toAttractionId!: leg,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${draft.start.name} → ${draft.destination.name}',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: tripGreen,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Map shows the entire trip route. Day tabs filter the stops below.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 7,
          runSpacing: 6,
          children: [
            for (var day = 1; day <= count; day++)
              SizedBox(
                width: count == 1 ? 160 : null,
                child: ChoiceChip(
                  label: Text(
                    'Day $day (${days[day]?.stops.length ?? 0} places)',
                  ),
                  selected: active == day,
                  showCheckmark: false,
                  selectedColor: tripGreen,
                  labelStyle: TextStyle(
                    color: active == day ? Colors.white : tripGreen,
                    fontWeight: FontWeight.w800,
                  ),
                  side: const BorderSide(color: tripGreen),
                  shape: const StadiumBorder(),
                  onSelected: (_) => setState(() => _selectedDay = day),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Icon(Icons.calendar_month, color: tripGreen, size: 25),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                'Day $active – $district',
                style: const TextStyle(
                  color: tripInk,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: widget.onEdit,
              icon: const Icon(Icons.edit_outlined, size: 15),
              label: const AppText('Edit Day'),
              style: OutlinedButton.styleFrom(
                foregroundColor: tripGreen,
                padding: const EdgeInsets.symmetric(horizontal: 9),
              ),
            ),
          ],
        ),
        if (selected != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              formatDay(selected.localDate),
              style: const TextStyle(color: tripGreen, fontSize: 12),
            ),
          ),
        if (selected == null || selected.stops.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'No scheduled places on this day.',
              textAlign: TextAlign.center,
            ),
          )
        else
          for (final (index, stop) in selected.stops.indexed)
            _stop(
              stop,
              index,
              index == selected.stops.length - 1,
              leg: legs[stop.attractionId],
              driving: true,
            ),
      ],
    );
  }

  Widget _hero() => SizedBox(
    height: _mapMode ? 130 : 156,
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
              colors: [Color(0xE6003029), Color(0x55003029)],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 20),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _mapMode ? 'Trip Plan – Map View' : 'Your Trip Plan',
                      style: TextStyle(
                        fontSize: _mapMode ? 24 : 29,
                        height: 1.03,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      _mapMode ? 'Your selected places and route on map.' : 'A personalized itinerary based on your selections.',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: InkWell(
                  onTap: widget.onEditDates,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7FFFA),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.calendar_month,
                              color: tripGreen,
                              size: 20,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                draft.title.trim().isEmpty
                                    ? 'Trip'
                                    : draft.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: tripInk,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _dateRange,
                          style: const TextStyle(fontSize: 10, color: tripInk),
                        ),
                        Text(
                          '(${draft.tripDays} ${draft.tripDays == 1 ? 'Day' : 'Days'})',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _filterSummary(RouteEstimate? estimate) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _metric(
            Icons.location_on,
            'District',
            draft.district?.name ?? 'Not selected',
          ),
          const SizedBox(height: 44, child: VerticalDivider(width: 7)),
          _metric(Icons.grid_view_rounded, 'Interests', _interests, flex: 2),
          const SizedBox(height: 44, child: VerticalDivider(width: 7)),
          _metric(Icons.place_outlined, 'Places', '${draft.stops.length}'),
          const SizedBox(height: 44, child: VerticalDivider(width: 7)),
          _metric(Icons.schedule, 'Est. time', _totalTime(estimate)),
        ],
      ),
    ),
  );

  Widget _metric(IconData icon, String label, String value, {int flex = 1}) =>
      Expanded(
        flex: flex,
        child: Column(
          children: [
            Icon(icon, color: tripGreen, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10),
            ),
            Text(
              value,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: tripInk,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      );

  Widget _tab(
    String title,
    IconData icon,
    bool selected,
    VoidCallback action,
  ) => Semantics(
    selected: selected,
    button: true,
    child: InkWell(
      onTap: action,
      borderRadius: BorderRadius.circular(30),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: tripGreen),
          gradient: selected
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF009C83), tripGreen],
                )
              : null,
          color: selected ? null : Colors.white,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: selected ? Colors.white : tripGreen, size: 21),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title,
                style: TextStyle(
                  color: selected ? Colors.white : tripGreen,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _day(ProposedDay day, {required bool showDay}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (showDay)
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 8, 2, 6),
          child: Text(
            'Day ${day.dayNumber} · ${formatDay(day.localDate)}',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: tripGreen,
            ),
          ),
        ),
      for (final (index, stop) in day.stops.indexed)
        _stop(stop, index, index == day.stops.length - 1),
    ],
  );

  Widget _stop(
    ProposedStop stop,
    int index,
    bool last, {
    RouteLeg? leg,
    bool driving = false,
  }) {
    final place = draft.stops
        .where((s) => s.attraction.attractionId == stop.attractionId)
        .map((s) => s.attraction)
        .firstOrNull;
    final categories = place == null
        ? ''
        : draft.interests
              .where((i) => place.interestIds.contains(i.id))
              .map((i) => i.name)
              .join(' · ');
    final category = place?.category ?? categories;
    final address = place?.address ?? draft.district?.name ?? '';
    final time = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: tripMint,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.schedule, color: tripGreen, size: 13),
          const SizedBox(width: 3),
          Text(
            _clock(stop.arrival),
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
    final card = Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: place == null ? null : () => widget.onView(place),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (place != null) ...[
                SizedBox(
                  width: 83,
                  child: Column(
                    children: [
                      TripPlacePhoto(
                        repository: widget.repository,
                        place: place,
                        asset: widget.photoAsset(place),
                        height: 71,
                      ),
                      TripPlaceCredits(place: place),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stop.attractionName,
                      style: const TextStyle(
                        color: tripInk,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (address.isNotEmpty || category.isNotEmpty)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.location_on,
                            color: tripGreen,
                            size: 13,
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            child: Text(
                              [
                                if (address.isNotEmpty) address,
                                if (category.isNotEmpty) category,
                              ].join(' · '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          driving
                              ? Icons.directions_car_outlined
                              : Icons.schedule,
                          color: tripGreen,
                          size: 14,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            driving
                                ? (leg?.status.toLowerCase() == 'available'
                                      ? '${formatDuration(leg?.durationSeconds)} (${formatDistance(leg?.distanceMeters)})'
                                      : 'Travel estimate unavailable')
                                : '≈ ${formatDuration(stop.visitMinutes * 60)}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (place != null)
                const Padding(
                  padding: EdgeInsets.only(top: 23),
                  child: Icon(Icons.chevron_right, size: 20, color: tripInk),
                ),
            ],
          ),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 350;
        return Stack(
          children: [
            if (!last)
              Positioned(
                left: 11,
                top: 24,
                bottom: 0,
                child: Container(width: 1.5, color: tripGreen),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (driving)
                    const SizedBox(
                      width: 24,
                      height: 24,
                      child: Icon(
                        Icons.radio_button_checked,
                        color: tripGreen,
                        size: 22,
                      ),
                    )
                  else
                    CircleAvatar(
                      radius: 12,
                      backgroundColor: tripGreen,
                      foregroundColor: Colors.white,
                      child: Text(
                        '${index + 1}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  const SizedBox(width: 5),
                  if (wide) ...[
                    time,
                    const SizedBox(width: 5),
                    Expanded(child: card),
                  ] else
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [time, const SizedBox(height: 3), card],
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _summary(RouteEstimate estimate) => Card(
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
          child: Row(
            children: [
              const Icon(Icons.layers_outlined, color: tripGreen),
              const SizedBox(width: 7),
              Text(
                _mapMode ? 'Trip Summary' : 'Plan Summary',
                style: const TextStyle(
                  fontSize: 19,
                  color: tripInk,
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
              _metric(
                Icons.route,
                'Total distance',
                estimate.isAvailable
                    ? formatDistance(estimate.distanceMeters)
                    : 'Pending',
              ),
              const SizedBox(height: 50, child: VerticalDivider(width: 8)),
              _metric(Icons.schedule, 'Total time', _totalTime(estimate)),
              const SizedBox(height: 50, child: VerticalDivider(width: 8)),
              _metric(Icons.place_outlined, 'Places', '${draft.stops.length}'),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(10, 0, 10, 9),
          child: Text(
            'Road distance · driving + visit time (excluding breaks). Arrival times are Sri Lanka time.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10),
          ),
        ),
      ],
    ),
  );
}
