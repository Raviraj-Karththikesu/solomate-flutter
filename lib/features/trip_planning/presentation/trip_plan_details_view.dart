import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';
import 'package:flutter/services.dart';

import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'place_detail_screen.dart';
import 'trip_ui.dart';

int tripCalendarDays(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day)
        .difference(DateTime.utc(from.year, from.month, from.day)).inDays + 1;

String tripArrivalLabel(DateTime? value) {
  if (value == null) return '--:--';
  final local = value.toUtc().add(const Duration(hours: 5, minutes: 30));
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  return '$hour:${local.minute.toString().padLeft(2, '0')} ${local.hour < 12 ? 'AM' : 'PM'}';
}

String? tripDetailPhotoAsset(Attraction place) {
  final name = place.name.toLowerCase();
  if (name.contains('nine arch')) return 'assets/images/home/trip_reference_nine_arch.jpg';
  if (name.contains('little adam')) return 'assets/images/home/trip_reference_little_adams.jpg';
  return null;
}

Future<void> copyTripPlan(BuildContext context, String title, String district,
    DateTime from, DateTime to, List<TripDay> days) async {
  final text = StringBuffer('$title\n$district, Sri Lanka\n${formatDay(from)} – ${formatDay(to)}\n');
  for (final day in days) {
    text.writeln('\nDay ${day.dayNumber} · ${formatDay(day.localDate)}');
    for (final stop in day.stops) {
      text.writeln('${tripArrivalLabel(stop.arrival)} – ${stop.attractionName} (${stop.visitMinutes} min visit)');
    }
  }
  try {
    await Clipboard.setData(ClipboardData(text: text.toString()));
    if (context.mounted) SoloNotice.of(context).show(const NoticeMessage(kind: NoticeKind.success, content: Text('Trip plan copied. Paste it into your preferred sharing app.')));
  } on Object {
    if (!context.mounted) return;
    await showDialog<void>(context: context, builder: (context) => AlertDialog(title: const AppText('Share trip plan'), content: SingleChildScrollView(child: SelectableText(text.toString())), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const AppText('Close'))]));
  }
}

/// Shared reference-08 content for an unsaved review and a persisted trip.
class TripPlanDetailsView extends StatefulWidget {
  const TripPlanDetailsView({super.key, required this.repository, required this.title,
    required this.district, required this.startDate, required this.endDate,
    required this.days, required this.places, required this.onView,
    this.route, this.distanceMeters, this.travelSeconds, this.onEdit,
    this.extraSummary, this.warning, this.status});
  final TripPlanningApiRepository repository;
  final String title, district;
  final DateTime startDate, endDate;
  final List<TripDay> days;
  final Map<String, Attraction> places;
  final ValueChanged<Attraction> onView;
  final RouteEstimate? route;
  final int? distanceMeters, travelSeconds;
  final VoidCallback? onEdit;
  final Widget? extraSummary;
  final String? warning, status;
  @override
  State<TripPlanDetailsView> createState() => _TripPlanDetailsViewState();
}

class _TripPlanDetailsViewState extends State<TripPlanDetailsView> {
  bool _summaryMode = false;
  int _day = 1;
  int get _days => tripCalendarDays(widget.startDate, widget.endDate).clamp(1, 7).toInt();
  List<TripStop> get _stops => [for (final day in widget.days) ...day.stops];
  Attraction _place(TripStop stop) => widget.places[stop.attractionId] ?? Attraction(attractionId: stop.attractionId, districtId: '', name: stop.attractionName, defaultVisitMinutes: stop.visitMinutes);
  RouteLeg? _leg(TripStop stop) {
    final route = widget.route;
    if (route == null || !route.isAvailable) return null;
    for (final leg in route.legs) {
      if (leg.toAttractionId == stop.attractionId && leg.status.toLowerCase() == 'available') return leg;
    }
    return null;
  }
  @override
  Widget build(BuildContext context) {
    final dayNumber = _day.clamp(1, _days).toInt();
    final dayStops = widget.days.where((d) => d.dayNumber == dayNumber).expand((d) => d.stops).toList();
    return ListView(padding: const EdgeInsets.only(bottom: 12), children: [
      SizedBox(height: 138, child: Stack(fit: StackFit.expand, children: [
        Image.asset(TripHero.imageFor(widget.district), fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: tripGreen)),
        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [Color(0xE6003029), Color(0x33003029)]))),
        const Padding(padding: EdgeInsets.fromLTRB(16, 14, 16, 23), child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppText('Trip Plan – Details', style: TextStyle(color: Colors.white, fontSize: 27, height: 1.05, fontWeight: FontWeight.w900)),
          SizedBox(height: 6), Text('Review your full itinerary, save and start your trip.', style: TextStyle(color: Colors.white, fontSize: 14)),
        ])),
      ])),
      Transform.translate(offset: const Offset(0, -12), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: _titleCard())),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [Expanded(child: _pill('Itinerary', !_summaryMode, () => setState(() => _summaryMode = false), Icons.list_alt)), const SizedBox(width: 7), Expanded(child: _pill('Summary', _summaryMode, () => setState(() => _summaryMode = true), Icons.bar_chart))]),
        const SizedBox(height: 12),
        if (!_summaryMode) ...[
          Wrap(spacing: 6, runSpacing: 6, children: [for (var n = 1; n <= _days; n++) _pill('Day $n${widget.days.any((d) => d.dayNumber == n && d.stops.isNotEmpty) ? '' : ' · No stops'}', n == dayNumber, () => setState(() => _day = n))]),
          const SizedBox(height: 12),
          if (dayStops.isEmpty) const Padding(padding: EdgeInsets.all(18), child: Text('No stops planned for this day.', textAlign: TextAlign.center)),
          for (var i = 0; i < dayStops.length; i++) _timeline(dayStops[i], i == dayStops.length - 1),
          const SizedBox(height: 12),
        ],
        _summary(),
        if (widget.warning != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(widget.warning!, style: const TextStyle(color: Color(0xFF805200), fontSize: 12))),
        if (_summaryMode && widget.extraSummary != null) ...[const SizedBox(height: 10), widget.extraSummary!],
      ])),
    ]);
  }
  Widget _titleCard() => Card(margin: EdgeInsets.zero, child: Padding(padding: const EdgeInsets.all(9), child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
    SizedBox(width: 76, height: 86, child: ClipRRect(borderRadius: BorderRadius.circular(11), child: Image.asset(TripHero.imageFor(widget.district), fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: tripMint, child: Icon(Icons.landscape, color: tripGreen))))),
    const SizedBox(width: 9), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(widget.title, style: const TextStyle(color: tripInk, fontSize: 20, fontWeight: FontWeight.w900)),
      _line(Icons.calendar_month, '${formatDay(widget.startDate)} – ${formatDay(widget.endDate)} ($_days ${_days == 1 ? 'day' : 'days'})'),
      _line(Icons.location_on, '${widget.district}, Sri Lanka'),
      if (widget.status != null) Text(widget.status!, style: TextStyle(color: tripGreen, fontSize: 11, fontWeight: FontWeight.w700)),
      if (widget.onEdit != null) Align(alignment: Alignment.centerRight, child: OutlinedButton.icon(onPressed: widget.onEdit, icon: const Icon(Icons.edit_outlined, size: 15), label: const AppText('Edit Trip'), style: OutlinedButton.styleFrom(minimumSize: const Size(0, 30), padding: const EdgeInsets.symmetric(horizontal: 9), visualDensity: VisualDensity.compact))),
    ])),
  ])));
  Widget _line(IconData icon, String value) => Padding(padding: const EdgeInsets.only(top: 3), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: tripGreen, size: 15), const SizedBox(width: 4), Expanded(child: Text(value, style: const TextStyle(fontSize: 12, height: 1.25)))]));
  Widget _pill(String text, bool selected, VoidCallback onTap, [IconData? icon]) => Material(color: selected ? tripGreen : Colors.white, shape: StadiumBorder(side: BorderSide(color: tripGreen)), child: InkWell(customBorder: const StadiumBorder(), onTap: onTap, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [if (icon != null) ...[Icon(icon, color: selected ? Colors.white : tripGreen, size: 20), const SizedBox(width: 5)], AppText(text, style: TextStyle(color: selected ? Colors.white : tripGreen, fontSize: 13, fontWeight: FontWeight.w800))]))));
  Widget _timeline(TripStop stop, bool last) {
    final place = _place(stop);
    final leg = _leg(stop);
    final legLabel = leg == null ? '${stop.visitMinutes} min visit' : '${formatDuration(leg.durationSeconds)} (${formatDistance(leg.distanceMeters)})';
    return Padding(padding: const EdgeInsets.only(bottom: 9), child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(width: 14, child: Column(children: [const SizedBox(height: 9), Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: tripCream, border: Border.all(color: tripGreen, width: 3))), if (!last) Expanded(child: Container(width: 1.5, color: tripGreen))])),
      const SizedBox(width: 4), SizedBox(width: 64, child: Align(alignment: Alignment.topCenter, child: Container(margin: const EdgeInsets.only(top: 5), padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 3), decoration: BoxDecoration(color: tripMint, borderRadius: BorderRadius.circular(16)), child: Text(tripArrivalLabel(stop.arrival), textAlign: TextAlign.center, style: TextStyle(color: tripGreen, fontSize: 10, fontWeight: FontWeight.w800))))),
      const SizedBox(width: 5), Expanded(child: Card(margin: EdgeInsets.zero, child: InkWell(borderRadius: BorderRadius.circular(16), onTap: () => widget.onView(place), child: Padding(padding: const EdgeInsets.all(7), child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        SizedBox(width: 67, child: Column(mainAxisSize: MainAxisSize.min, children: [TripPlacePhoto(repository: widget.repository, place: place, asset: tripDetailPhotoAsset(place), height: 65), TripPlaceCredits(place: place)])),
        const SizedBox(width: 7), Expanded(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(stop.attractionName, style: const TextStyle(color: tripInk, fontSize: 14, fontWeight: FontWeight.w900, height: 1.15)), if (widget.status == 'InProgress' || widget.status == 'Completed') _line(stop.stopStatus == 'Visited' ? Icons.check_circle : stop.stopStatus == 'Skipped' ? Icons.skip_next : Icons.circle_outlined, stop.stopStatus), _line(Icons.location_on, place.address ?? widget.district), _line(leg == null ? Icons.schedule : Icons.directions_car, legLabel)])),
        Icon(Icons.chevron_right, size: 18, color: tripGreen),
      ]))))),
    ])));
  }
  Widget _summary() {
    final route = widget.route;
    final distance = route?.isAvailable == true ? route?.distanceMeters : widget.distanceMeters;
    final travel = route?.isAvailable == true ? route?.durationSeconds : widget.travelSeconds;
    final visits = _stops.fold<int>(0, (sum, stop) => sum + stop.visitMinutes);
    return Card(margin: EdgeInsets.zero, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: tripMint, borderRadius: BorderRadius.vertical(top: Radius.circular(16))), child: Row(children: [Icon(Icons.layers_outlined, color: tripGreen), SizedBox(width: 7), AppText('Trip Summary', style: TextStyle(color: tripInk, fontSize: 18, fontWeight: FontWeight.w900))])),
      Padding(padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 3), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _metric(Icons.alt_route, 'Distance', formatDistance(distance)), _metric(Icons.schedule, 'Drive + visit', travel == null ? 'Unknown' : formatDuration(travel + visits * 60)), _metric(Icons.place_outlined, 'Places', '${_stops.length}'), _metric(Icons.calendar_month, 'Trip days', '$_days'),
      ])),
      if (travel == null) Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 10), child: Text('Planned visits: ${formatDuration(visits * 60)}. Driving totals unavailable; open Summary to refresh the route.', style: const TextStyle(fontSize: 11))),
      if (travel != null) const Padding(padding: EdgeInsets.fromLTRB(10, 0, 10, 10), child: Text('Driving + planned visits only; excludes breaks and waiting time.', style: TextStyle(fontSize: 10))),
    ]));
  }
  Widget _metric(IconData icon, String label, String value) => Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: Column(children: [Icon(icon, size: 23, color: tripGreen), const SizedBox(height: 4), AppText(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10)), Text(value, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13))])));
}
