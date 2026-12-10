import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'place_detail_screen.dart';
import 'trip_draft.dart';
import 'trip_ui.dart';
import '../../../core/theme/solo_colors.dart';

/// Reference 13: a single saved-trip editor, using the wizard's draft.
/// The server still assigns arrival times and validates the final stop order.
class TripEditScreen extends StatefulWidget {
  const TripEditScreen({
    super.key,
    required this.draft,
    required this.repository,
    required this.photoAsset,
    required this.onAdd,
    required this.onView,
    required this.onDistrict,
    required this.busy,
  });
  final TripDraft draft;
  final TripPlanningApiRepository repository;
  final String? Function(Attraction) photoAsset;
  final VoidCallback onAdd;
  final ValueChanged<Attraction> onView;
  final ValueChanged<CatalogueItem> onDistrict;
  final bool busy;
  @override
  State<TripEditScreen> createState() => _TripEditScreenState();
}

class _TripEditScreenState extends State<TripEditScreen> {
  int _day = 1;
  bool _reordering = false;
  int _districtRevision = 0;
  TripDraft get d => widget.draft;
  bool get busy => widget.busy;

  // Do not show the old arrival times after changes to dates, anchors or stops.
  bool get _originalSchedule {
    final t = d.editing;
    if (t == null ||
        d.district?.id != t.districtId ||
        d.startDate != t.startDate ||
        d.endDate != t.endDate ||
        d.start.latitude != t.startLatitude ||
        d.start.longitude != t.startLongitude ||
        d.destination.latitude != t.destinationLatitude ||
        d.destination.longitude != t.destinationLongitude)
      return false;
    final old = [for (final day in t.days) ...day.stops];
    if (old.length != d.stops.length) return false;
    for (var i = 0; i < old.length; i++) {
      if (old[i].attractionId != d.stops[i].attraction.attractionId ||
          old[i].visitMinutes != d.stops[i].visitMinutes)
        return false;
    }
    return true;
  }

  Map<String, (int, DateTime?)> get _schedule {
    final estimate = d.estimate;
    if (estimate != null &&
        estimate.isAvailable &&
        !estimate.isConflict &&
        estimate.days.isNotEmpty) {
      return {
        for (final day in estimate.days)
          for (final stop in day.stops)
            stop.attractionId: (day.dayNumber, stop.arrival),
      };
    }
    if (_originalSchedule) {
      return {
        for (final day in d.editing!.days)
          for (final stop in day.stops)
            stop.attractionId: (day.dayNumber, stop.arrival),
      };
    }
    return const {};
  }

  Future<void> _dates() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final first = d.startDate != null && d.startDate!.isBefore(today)
        ? d.startDate!
        : today;
    final horizon = today.add(const Duration(days: 365));
    final last = d.endDate != null && d.endDate!.isAfter(horizon)
        ? d.endDate!
        : horizon;
    final range = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: last,
      initialDateRange: d.startDate == null || d.endDate == null
          ? null
          : DateTimeRange(start: d.startDate!, end: d.endDate!),
    );
    if (!mounted || range == null) return;
    if (range.end.difference(range.start).inDays + 1 > TripDraft.maxDays) {
      SoloNotice.of(context).show(
        const NoticeMessage(kind: NoticeKind.warning, 
          content: Text('Choose no more than seven calendar days.'),
        ),
      );
      return;
    }
    setState(() => _day = 1);
    d.setDates(range.start, range.end);
  }

  Future<void> _district(CatalogueItem? next) async {
    if (next == null || next.id == d.district?.id) return;
    if (d.stops.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const AppText('Change district?'),
          content: const Text(
            'Changing district clears the current selection. Your saved trip is unchanged until you save again.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const AppText('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const AppText('Change district'),
            ),
          ],
        ),
      );
      if (!mounted || ok != true) return;
    }
    setState(() => _day = 1);
    widget.onDistrict(next);
  }

  String _clock(DateTime? value) {
    if (value == null) return 'Pending';
    final local = value.toUtc().add(const Duration(hours: 5, minutes: 30));
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    return '$hour:${local.minute.toString().padLeft(2, '0')} ${local.hour < 12 ? 'AM' : 'PM'}';
  }

  @override
  Widget build(BuildContext context) {
    final schedule = _schedule;
    final days = d.tripDays.clamp(1, TripDraft.maxDays).toInt();
    final day = _day.clamp(1, days).toInt();
    final indices = [
      for (var i = 0; i < d.stops.length; i++)
        if ((schedule[d.stops[i].attraction.attractionId]?.$1 ?? 1) == day) i,
    ];
    return AbsorbPointer(
      absorbing: busy,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          _hero(),
          Transform.translate(
            offset: const Offset(0, -10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _form(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 45,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: days,
                    separatorBuilder: (_, _) => const SizedBox(width: 6),
                    itemBuilder: (context, index) => SizedBox(
                      width: days == 1 ? 148 : 125,
                      child: TripActionButton(
                        label: 'Day ${index + 1}',
                        secondary: day != index + 1,
                        onPressed: () => setState(() {
                          _day = index + 1;
                          _reordering = false;
                        }),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.calendar_month, color: tripGreen),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Day $day – ${d.district?.name ?? 'Trip'}',
                        style: const TextStyle(
                          fontSize: 18,
                          color: tripInk,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          indices.length < 2 ||
                              day != 1 ||
                              indices.length != d.stops.length
                          ? null
                          : () => setState(() => _reordering = !_reordering),
                      icon: const Icon(Icons.swap_vert, size: 19),
                      label: Text(_reordering ? 'Done' : 'Reorder'),
                      style: _outline(),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (indices.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'No stops scheduled for this day.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                if (indices.isNotEmpty && schedule.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Times will be recalculated when you save. Unscheduled stops are shown on Day 1.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                if (_reordering &&
                    day == 1 &&
                    indices.length == d.stops.length &&
                    indices.isNotEmpty)
                  ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    itemCount: indices.length,
                    onReorderItem: (from, to) =>
                        d.moveStop(indices[from], indices[to]),
                    itemBuilder: (_, i) =>
                        _stop(indices[i], schedule, dragIndex: i),
                  )
                else
                  for (final i in indices) _stop(i, schedule),
                const SizedBox(height: 7),
                OutlinedButton.icon(
                  onPressed: day == 1 && d.district != null
                      ? widget.onAdd
                      : null,
                  icon: const Icon(Icons.add_circle_outline),
                  label: Text('Add Place to Day $day'),
                  style: _outline(),
                ),
                if (days > 1)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'The current backend supports saving stops on one scheduled day only. Additional travel dates may remain empty.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF815A12)),
                    ),
                  ),
                if (d.estimateFailure != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      d.estimateFailure!.userMessage,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                if (d.estimate != null && !d.canSave)
                  for (final warning in d.estimate!.warnings)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        warning,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF815A12),
                        ),
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(
            height: 48,
            width: double.infinity,
            child: CustomPaint(painter: _Hills()),
          ),
        ],
      ),
    );
  }

  ButtonStyle _outline() => OutlinedButton.styleFrom(
    foregroundColor: tripGreen,
    side: BorderSide(color: tripGreen),
    shape: const StadiumBorder(),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
  );

  Widget _hero() => SizedBox(
    height: 135,
    width: double.infinity,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          TripHero.imageFor(d.district?.name),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => ColoredBox(color: tripGreen),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xE6003029), Color(0x22003029)],
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(17, 22, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                'Edit Trip',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: 5),
              Text(
                'Update your trip details, places\nand itinerary.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _label(IconData icon, String title) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Icon(icon, size: 20, color: tripGreen),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: tripInk,
              fontSize: 14,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _form() => Card(
    margin: EdgeInsets.zero,
    color: tripCream,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: SizedBox(
                  width: 78,
                  height: 83,
                  child: Image.asset(
                    TripHero.imageFor(d.district?.name),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => ColoredBox(
                      color: tripMint,
                      child: Icon(Icons.landscape, color: tripGreen),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label(Icons.edit_outlined, 'Trip Title'),
                    TextFormField(
                      initialValue: d.title,
                      maxLength: 140,
                      onChanged: d.setTitle,
                      decoration: InputDecoration(
                        isDense: true,
                        fillColor: SoloColors.surfaceMuted,
                        counterText: '',
                        hint: AppText('Trip title'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _label(Icons.calendar_today, 'Trip Dates'),
                    OutlinedButton(
                      onPressed: _dates,
                      style: _outline(),
                      child: Text(
                        d.startDate == null || d.endDate == null
                            ? 'Choose dates'
                            : '${formatDay(d.startDate!)} – ${formatDay(d.endDate!)}\n(${d.tripDays} days)',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _label(Icons.location_on, 'District'),
                    DropdownButtonFormField<String>(
                      key: ValueKey((d.district?.id, _districtRevision)),
                      initialValue:
                          d.districts.any((x) => x.id == d.district?.id)
                          ? d.district?.id
                          : null,
                      isExpanded: true,
                      decoration: InputDecoration(
                        isDense: true,
                        fillColor: SoloColors.surfaceMuted,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 10,
                        ),
                      ),
                      items: [
                        for (final item in d.districts)
                          DropdownMenuItem(
                            value: item.id,
                            child: Text(
                              item.name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                      ],
                      onChanged: (id) async {
                        await _district(
                          d.districts.where((x) => x.id == id).firstOrNull,
                        );
                        if (mounted) setState(() => _districtRevision++);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _label(Icons.hiking, 'Travel Interests'),
          Wrap(
            spacing: 5,
            runSpacing: 3,
            children: [
              for (final item in d.interests)
                FilterChip(
                  label: Text(item.name, style: const TextStyle(fontSize: 12)),
                  selected: d.interestIds.contains(item.id),
                  onSelected: (_) => d.toggleInterest(item.id),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 8),
            title: const AppText(
              'Start and finish',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${d.start.name} → ${d.destination.name}',
              style: const TextStyle(fontSize: 11),
            ),
            children: [
              _anchor('Starting point', d.start, d.setStart),
              const SizedBox(height: 8),
              _anchor('Finish at', d.destination, d.setDestination),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _anchor(
    String label,
    TripAnchor value,
    ValueChanged<TripAnchor> change,
  ) => DropdownButtonFormField<TripAnchor>(
    key: ValueKey((label, value)),
    initialValue: TripAnchor.all.contains(value) ? value : null,
    decoration: InputDecoration(labelText: label, isDense: true),
    isExpanded: true,
    items: [
      for (final anchor in TripAnchor.all)
        DropdownMenuItem(
          value: anchor,
          child: Text(anchor.name, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (anchor) {
      if (anchor != null) change(anchor);
    },
  );

  Widget _stop(
    int i,
    Map<String, (int, DateTime?)> schedule, {
    int? dragIndex,
  }) {
    final stop = d.stops[i];
    final place = stop.attraction;
    final leg = d.estimate?.legs
        .where((l) => l.toAttractionId == place.attractionId)
        .firstOrNull;
    final drive =
        leg != null && leg.distanceMeters != null && leg.durationSeconds != null
        ? '${formatDuration(leg.durationSeconds!)} (${formatDistance(leg.distanceMeters!)})'
        : null;
    return Padding(
      key: ValueKey(place.attractionId),
      padding: const EdgeInsets.only(bottom: 8),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 57,
              child: Column(
                children: [
                  Icon(Icons.radio_button_checked, color: tripGreen, size: 19),
                  const SizedBox(height: 3),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: tripMint,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      _clock(schedule[place.attractionId]?.$2),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10,
                        color: tripGreen,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      width: 1.5,
                      color: tripGreen,
                      margin: const EdgeInsets.only(top: 5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 70,
                            child: Column(
                              children: [
                                TripPlacePhoto(
                                  repository: widget.repository,
                                  place: place,
                                  asset: widget.photoAsset(place),
                                  height: 76,
                                ),
                                TripPlaceCredits(place: place),
                              ],
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                InkWell(
                                  onTap: () => widget.onView(place),
                                  child: Text(
                                    place.name,
                                    style: const TextStyle(
                                      color: tripInk,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  place.address ?? d.district?.name ?? '',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                Row(
                                  children: [
                                    Icon(
                                      drive == null
                                          ? Icons.schedule
                                          : Icons.directions_car,
                                      color: tripGreen,
                                      size: 15,
                                    ),
                                    const SizedBox(width: 3),
                                    Expanded(
                                      child: Text(
                                        drive ??
                                            '${stop.visitMinutes} min visit',
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (dragIndex != null)
                            ReorderableDragStartListener(
                              index: dragIndex,
                              child: Padding(
                                padding: EdgeInsets.only(top: 13),
                                child: Icon(
                                  Icons.drag_indicator,
                                  size: 20,
                                  color: tripGreen,
                                ),
                              ),
                            ),
                          IconButton(
                            tooltip: 'Remove ${place.name}',
                            onPressed: () => d.removeStop(i),
                            icon: const Icon(
                              Icons.cancel,
                              color: Color(0xFFE45C61),
                              size: 21,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 29,
                              minHeight: 40,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          const Text('Visit:', style: TextStyle(fontSize: 11)),
                          IconButton(
                            tooltip: 'Shorter visit',
                            onPressed: () => d.adjustMinutes(i, -15),
                            icon: const Icon(
                              Icons.remove_circle_outline,
                              size: 17,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          Text(
                            '${stop.visitMinutes}m',
                            style: const TextStyle(fontSize: 11),
                          ),
                          IconButton(
                            tooltip: 'Longer visit',
                            onPressed: () => d.adjustMinutes(i, 15),
                            icon: const Icon(
                              Icons.add_circle_outline,
                              size: 17,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hills extends CustomPainter {
  const _Hills();
  @override
  void paint(Canvas canvas, Size size) {
    for (var layer = 0; layer < 3; layer++) {
      final path = Path()..moveTo(0, size.height);
      for (var i = 0; i <= 10; i++) {
        final x = size.width * i / 10;
        final y =
            size.height *
            (0.32 + layer * 0.18 + ((i * 7 + layer * 3) % 5) * .045);
        path.lineTo(x, y);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..color = const [
            Color(0xFFDDEFE0),
            Color(0xFFC1E3C9),
            Color(0xFF9BD2AF),
          ][layer],
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
