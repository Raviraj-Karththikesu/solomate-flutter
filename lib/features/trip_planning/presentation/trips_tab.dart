import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../shared/state/loadable.dart';
import '../../../shared/widgets/loadable_view.dart';
import '../../home/presentation/widgets/destination_photo.dart';
import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'trip_detail_screen.dart';
import 'trip_ui.dart';
import 'trip_wizard_screen.dart';

/// TP-12: saved trip library. Uses the existing authenticated repository.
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
  bool _editing = false;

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

  Future<void> _refresh() async {
    await _trips.load();
  }

  Future<void> _plan() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TripWizardScreen(
          repository: widget.repository,
          returnToMyTrips: true,
        ),
      ),
    );
    if (mounted) await _refresh();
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
    if (mounted) await _refresh();
  }

  Future<void> _edit(TripListItem item) async {
    if (_editing) return;
    setState(() => _editing = true);
    try {
      final trip = await widget.repository.trip(item.tripId);
      if (!mounted) return;
      if (!trip.canStart) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This trip is no longer editable.')),
        );
        await _refresh();
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              TripWizardScreen(repository: widget.repository, editing: trip),
        ),
      );
      if (mounted) await _refresh();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open the trip editor. Please try again.'),
          ),
        );
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  Future<void> _share(TripListItem trip) async {
    try {
      await Clipboard.setData(
        ClipboardData(
          text:
              '${trip.title}\n${_dateRange(trip)}\n${trip.districtName}, Sri Lanka\n${trip.totalStops} places',
        ),
      );
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Trip summary copied.')));
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not copy the trip summary.')),
        );
    }
  }

  bool _upcoming(TripListItem trip) {
    final local = DateTime.now().toUtc().add(
      const Duration(hours: 5, minutes: 30),
    );
    final today = DateTime.utc(local.year, local.month, local.day);
    final start = DateTime.utc(
      trip.startDate.year,
      trip.startDate.month,
      trip.startDate.day,
    );
    return trip.status == 'Saved' && !start.isBefore(today);
  }

  bool _matches(TripListItem trip, String filter) => switch (filter) {
    'All' => true,
    'Upcoming' => _upcoming(trip),
    'Active' => trip.status == 'InProgress',
    _ => trip.status == filter,
  };

  String _dateRange(TripListItem trip) {
    final a = trip.startDate;
    final b = trip.endDate;
    final days = '${trip.totalDays} ${trip.totalDays == 1 ? 'Day' : 'Days'}';
    final same = a.year == b.year && a.month == b.month && a.day == b.day;
    if (same) return '${formatDay(a)} ($days)';
    final start = a.year == b.year
        ? formatDay(a).split(' ').take(2).join(' ')
        : formatDay(a);
    return '$start – ${formatDay(b)} ($days)';
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: tripPlanningTheme(),
    child: Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.terrain, size: 25),
            SizedBox(width: 7),
            Flexible(
              child: Text(
                'SoloMate | Trip Planner',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: LoadableView<List<TripListItem>>(
              source: _trips,
              loadingMessage: 'Loading your trips...',
              isEmpty: (_) => false,
              builder: (context, all) {
                final needle = _query.text.trim().toLowerCase();
                final trips = all
                    .where(
                      (t) =>
                          _matches(t, _status) &&
                          (needle.isEmpty ||
                              t.title.toLowerCase().contains(needle) ||
                              t.districtName.toLowerCase().contains(needle)),
                    )
                    .toList();
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 20),
                    children: [
                      _hero(),
                      Transform.translate(
                        offset: const Offset(0, -12),
                        child: _filters(all),
                      ),
                      if (trips.isEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.luggage_outlined,
                                size: 46,
                                color: tripGreen,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                all.isEmpty
                                    ? 'No trips yet'
                                    : 'No trips match.',
                                key: const Key('trips_none_match'),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                all.isEmpty
                                    ? 'Create your first adventure.'
                                    : 'Try another search or filter.',
                                textAlign: TextAlign.center,
                              ),
                              if (all.isEmpty)
                                TextButton(
                                  onPressed: _plan,
                                  child: const Text('Plan your first trip'),
                                ),
                              if (all.isNotEmpty)
                                TextButton(
                                  onPressed: () => setState(() {
                                    _query.clear();
                                    _status = 'All';
                                  }),
                                  child: const Text('Clear filters'),
                                ),
                            ],
                          ),
                        ),
                      for (final trip in trips)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 2, 12, 14),
                          child: _tripCard(trip),
                        ),
                      const SizedBox(height: 12),
                      const _MountainFooter(),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    ),
  );

  Widget _hero() => SizedBox(
    height: 152,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          TripHero.imageFor(null),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const ColoredBox(color: tripGreen),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xDE003E32), Color(0x25003E32)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 16, 22),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'My Trips',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  height: 1.05,
                ),
              ),
              SizedBox(height: 7),
              Text(
                'Manage your planned and saved trips',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _filters(List<TripListItem> all) {
    final tabs = <(String, String, IconData)>[
      ('All', 'All Trips', Icons.layers_outlined),
      ('Upcoming', 'Upcoming', Icons.calendar_today_outlined),
      ('Completed', 'Completed', Icons.check_circle_outline),
      if (all.any((t) => t.status == 'InProgress'))
        ('Active', 'Active', Icons.directions_car_outlined),
      if (all.any((t) => t.status == 'Draft'))
        ('Draft', 'Draft', Icons.edit_note),
      if (all.any((t) => t.status == 'Saved' && !_upcoming(t)))
        ('Saved', 'Saved', Icons.bookmark_outline),
      if (all.any((t) => t.status == 'Cancelled'))
        ('Cancelled', 'Cancelled', Icons.cancel_outlined),
    ];
    // Keep a selected tab visible even when a lifecycle action empties it.
    if (!tabs.any((t) => t.$1 == _status))
      tabs.add((_status, _status, Icons.filter_list));
    return Container(
      decoration: const BoxDecoration(
        color: tripCream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('trips_search'),
                  controller: _query,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search your trips...',
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, color: tripGreen),
                    suffixIcon: _query.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () => setState(_query.clear),
                            icon: const Icon(Icons.close),
                          ),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                key: const Key('plan_trip'),
                onPressed: _plan,
                icon: const Icon(Icons.add, size: 22),
                label: const Text('Create Trip'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF006A48),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 12,
                  ),
                  minimumSize: const Size(0, 46),
                  shape: const StadiumBorder(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _filterChip(
                    tabs[i].$1,
                    tabs[i].$2,
                    tabs[i].$3,
                    all.where((t) => _matches(t, tabs[i].$1)).length,
                  ),
                ),
              ],
            ],
          ),
          if (tabs.length > 3) ...[
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  for (final tab in tabs.skip(3))
                    Padding(
                      padding: const EdgeInsets.only(right: 7),
                      child: _filterChip(
                        tab.$1,
                        tab.$2,
                        tab.$3,
                        all.where((t) => _matches(t, tab.$1)).length,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _filterChip(String keyName, String label, IconData icon, int count) {
    final selected = _status == keyName;
    return Material(
      color: selected ? const Color(0xFF006A48) : Colors.white,
      elevation: selected ? 0 : 1,
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        key: Key('trips_chip_$keyName'),
        borderRadius: BorderRadius.circular(28),
        onTap: () => setState(() => _status = keyName),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 17,
                  color: selected ? Colors.white : tripGreen,
                ),
                const SizedBox(width: 4),
                Text(
                  '$label ($count)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : const Color(0xFF142D28),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tripCard(TripListItem trip) {
    final label = _upcoming(trip)
        ? 'Upcoming'
        : trip.status == 'InProgress'
        ? 'Active'
        : trip.status.isEmpty
        ? 'Unknown'
        : trip.status;
    final statusIcon = switch (label) {
      'Upcoming' => Icons.star,
      'Completed' => Icons.check_circle,
      'Active' => Icons.directions_car,
      'Cancelled' => Icons.cancel_outlined,
      _ => Icons.bookmark_outline,
    };
    return Card(
      margin: EdgeInsets.zero,
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(19)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(trip),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = (constraints.maxWidth * .40)
                  .clamp(100.0, 210.0)
                  .toDouble();
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: width,
                    height: 146,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          DestinationPhoto(
                            name: trip.title,
                            district: trip.districtName,
                          ),
                          Positioned(
                            left: 6,
                            top: 7,
                            right: 4,
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0FBE8),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      statusIcon,
                                      size: 13,
                                      color: label == 'Upcoming'
                                          ? const Color(0xFFEAA321)
                                          : label == 'Cancelled'
                                          ? Colors.red
                                          : const Color(0xFF197B32),
                                    ),
                                    const SizedBox(width: 3),
                                    Flexible(
                                      child: Text(
                                        label,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF15562C),
                                        ),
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
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  trip.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF10162B),
                                    fontSize: 19,
                                    fontWeight: FontWeight.w900,
                                    height: 1.13,
                                  ),
                                ),
                              ),
                              PopupMenuButton<String>(
                                tooltip: 'Trip options',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 150,
                                ),
                                icon: const Icon(Icons.more_vert, size: 20),
                                onSelected: (action) {
                                  if (action == 'open') _open(trip);
                                  if (action == 'edit') _edit(trip);
                                  if (action == 'share') _share(trip);
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'open',
                                    child: Text(
                                      trip.status == 'InProgress'
                                          ? 'Resume trip'
                                          : 'View details',
                                    ),
                                  ),
                                  if (trip.status == 'Saved' ||
                                      trip.status == 'Draft')
                                    PopupMenuItem(
                                      value: 'edit',
                                      enabled: !_editing,
                                      child: const Text('Edit trip'),
                                    ),
                                  const PopupMenuItem(
                                    value: 'share',
                                    child: Text('Copy trip summary'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          _line(
                            Icons.calendar_today_outlined,
                            _dateRange(trip),
                          ),
                          const SizedBox(height: 5),
                          _line(Icons.location_on, trip.districtName),
                          Row(
                            children: [
                              Expanded(
                                child: _line(
                                  Icons.route,
                                  '${trip.totalStops} ${trip.totalStops == 1 ? 'Place' : 'Places'}',
                                ),
                              ),
                              IconButton(
                                tooltip: 'Open trip',
                                onPressed: () => _open(trip),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                icon: const CircleAvatar(
                                  radius: 15,
                                  backgroundColor: Color(0xFFE5F5DF),
                                  child: Icon(
                                    Icons.chevron_right,
                                    size: 23,
                                    color: tripGreen,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _line(IconData icon, String text) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 17, color: tripGreen),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12.5,
            height: 1.25,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    ],
  );
}

/// Decorative, locally drawn hills; does not represent real route geometry.
class _MountainFooter extends StatelessWidget {
  const _MountainFooter();
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 104,
    child: Stack(
      fit: StackFit.expand,
      children: [
        const CustomPaint(painter: _HillsPainter()),
        Positioned(
          right: 65,
          bottom: 24,
          child: Icon(
            Icons.hiking,
            size: 51,
            color: const Color(0xFF4A947B).withValues(alpha: .85),
          ),
        ),
      ],
    ),
  );
}

class _HillsPainter extends CustomPainter {
  const _HillsPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    void layer(Color color, List<(double, double)> points) {
      final path = Path()..moveTo(0, h);
      for (final p in points) {
        path.lineTo(w * p.$1, h * p.$2);
      }
      path.lineTo(w, h);
      path.close();
      canvas.drawPath(path, Paint()..color = color);
    }

    layer(const Color(0xFFE5F1DF), [
      (0, .62),
      (.14, .35),
      (.27, .48),
      (.42, .20),
      (.56, .46),
      (.70, .34),
      (.83, .55),
      (1, .29),
    ]);
    layer(const Color(0xFFCBE6D1), [
      (0, .79),
      (.16, .44),
      (.29, .68),
      (.44, .42),
      (.63, .71),
      (.82, .39),
      (1, .66),
    ]);
    layer(const Color(0xFFA9D4C1), [
      (0, .88),
      (.14, .73),
      (.33, .89),
      (.48, .65),
      (.62, .85),
      (.77, .65),
      (.88, .77),
      (1, .88),
    ]);
    canvas.drawRect(
      Rect.fromLTWH(0, h * .65, w, h * .35),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00FAF8F1), tripCream],
        ).createShader(Rect.fromLTWH(0, h * .65, w, h * .35)),
    );
  }

  @override
  bool shouldRepaint(covariant _HillsPainter oldDelegate) => false;
}
