import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';
import 'package:flutter/services.dart';

import '../../../home/application/saved_places_store.dart';
import '../../../home/presentation/widgets/destination_photo.dart';
import '../../domain/trip_models.dart';
import '../../infrastructure/trip_planning_api_repository.dart';
import '../trip_draft.dart';
import '../trip_map.dart';
import 'my_trips_screen.dart';
import 'planner_ui.dart';
import 'trip_start_screen.dart';

/// The Trip Planner journey (Appendix B, screens 01 to 11 and 13): discover and
/// filter places, build the plan, review it day by day and save it. Every
/// place, distance, schedule and route comes from the SoloMate backend; the
/// server stays the authority and nothing is shown as saved until it confirms.
final class TripPlannerScreen extends StatefulWidget {
  const TripPlannerScreen({
    super.key,
    required this.repository,
    this.saved,
    this.editing,
    this.isRoot = false,
  });

  final TripPlanningApiRepository repository;

  /// Saved places (the heart on a place). Optional.
  final SavedPlacesStore? saved;

  /// A saved trip to edit; the screen opens on Edit Trip (screen 13).
  final TripDetails? editing;

  /// True when this is the Trip Planning tab itself (no back arrow on home).
  final bool isRoot;

  @override
  State<TripPlannerScreen> createState() => _TripPlannerScreenState();
}

enum _Page {
  home,
  choose,
  details,
  selected,
  addPlace,
  plan,
  map,
  tripDetails,
  itinerary,
  summary,
  created,
  edit,
}

final class _TripPlannerScreenState extends State<TripPlannerScreen> {
  late TripDraft _draft;
  _Page _page = _Page.home;
  final List<_Page> _history = [];

  Attraction? _detail;
  final Set<String> _pending = {};
  bool _nearestFirst = true;
  bool _locationChosen = false;
  String _addQuery = '';
  int _day = 1;
  DraftSnapshot? _beforeEdit;
  TripDetails? _savedTrip;
  final _editName = TextEditingController();

  @override
  void initState() {
    super.initState();
    _start(editing: widget.editing);
  }

  @override
  void dispose() {
    _draft.dispose();
    _editName.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Session

  void _start({TripDetails? editing}) {
    _draft = TripDraft(widget.repository, editing: editing)
      ..addListener(_changed);
    _history.clear();
    _pending.clear();
    _locationChosen = editing != null;
    _savedTrip = null;
    _page = editing == null ? _Page.home : _Page.edit;
    _load();
  }

  void _restart() {
    _draft
      ..removeListener(_changed)
      ..dispose();
    setState(() => _start());
  }

  void _changed() {
    if (mounted) setState(() {});
    _autoEstimate();
  }

  Future<void> _load() async {
    await _draft.loadLookups();
    if (!mounted) return;

    if (_draft.editing != null) {
      _beforeEdit = _draft.snapshot();
      _editName.text = _draft.title;
      await _draft.loadCatalogue();
      return;
    }

    if (_draft.district == null && _draft.districts.isNotEmpty) {
      final colombo = _draft.districts.where((d) => d.name == 'Colombo');
      _draft.setDistrict(
        colombo.isNotEmpty ? colombo.first : _draft.districts.first,
      );
      await _loadDistrict();
    }
  }

  /// Loads the district's places and, unless the traveler chose a start point,
  /// starts from the public route location closest to them.
  Future<void> _loadDistrict() async {
    await _draft.loadCatalogue();
    if (!mounted || _locationChosen || _draft.catalogue.isEmpty) return;

    final located = _draft.catalogue.where(
      (a) => a.latitude != null && a.longitude != null,
    );
    if (located.isEmpty) return;

    final lat =
        located.map((a) => a.latitude!).reduce((a, b) => a + b) /
        located.length;
    final lng =
        located.map((a) => a.longitude!).reduce((a, b) => a + b) /
        located.length;
    final anchor = TripAnchor.nearest(lat, lng);

    if (anchor.name != _draft.start.name) {
      _draft
        ..setStart(anchor)
        ..setDestination(anchor);
      await _draft.loadCatalogue();
    }
  }

  /// The plan screens always show a route the server calculated. After any
  /// change to the places or dates, it is calculated again.
  void _autoEstimate() {
    const needsRoute = {
      _Page.plan,
      _Page.map,
      _Page.tripDetails,
      _Page.itinerary,
      _Page.summary,
    };
    if (!needsRoute.contains(_page)) return;
    if (_draft.estimate != null ||
        _draft.estimating ||
        _draft.estimateFailure != null ||
        _draft.stops.isEmpty ||
        _draft.startDate == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _draft.estimate == null && !_draft.estimating) {
        _draft.calculate();
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Navigation inside the journey

  void _show(_Page next, {bool reset = false}) {
    setState(() {
      if (reset) {
        _history.clear();
      } else if (next != _page) {
        _history.add(_page);
      }
      if (next == _Page.addPlace) {
        _pending.clear();
        _addQuery = '';
      }
      if (next == _Page.itinerary) _day = 1;
      if (next == _Page.edit) {
        _beforeEdit = _draft.snapshot();
        _editName.text = _draft.title;
      }
      _page = next;
    });
    _autoEstimate();
  }

  void _back() {
    if (_page == _Page.edit && _beforeEdit != null) {
      _draft.restore(_beforeEdit!);
    }
    if (_history.isEmpty) {
      if (!widget.isRoot || _draft.editing != null) {
        Navigator.of(context).maybePop();
      } else if (_page != _Page.home) {
        setState(() => _page = _Page.home);
      }
      return;
    }
    setState(() => _page = _history.removeLast());
    _autoEstimate();
  }

  void _say(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _openDetail(Attraction attraction) {
    _detail = _lookup(attraction.attractionId) ?? attraction;
    _show(_Page.details);
  }

  Future<void> _openMyTrips() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            MyTripsScreen(repository: widget.repository, saved: widget.saved),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Data helpers

  /// The catalogue entry for an attraction id (with coordinates and distance).
  Attraction? _lookup(String id) {
    for (final a in _draft.catalogue) {
      if (a.attractionId == id) return a;
    }
    for (final s in _draft.stops) {
      if (s.attraction.attractionId == id) return s.attraction;
    }
    return null;
  }

  String get _districtName => _draft.district?.name ?? '';

  List<Attraction> _sorted(Iterable<Attraction> items) {
    final list = items.toList();
    list.sort((a, b) {
      final x = a.distanceKm ?? double.infinity;
      final y = b.distanceKm ?? double.infinity;
      return _nearestFirst ? x.compareTo(y) : y.compareTo(x);
    });
    return list;
  }

  List<Attraction> get _discoverList => _sorted(_draft.visibleCatalogue);

  List<Attraction> get _addList {
    final needle = _addQuery.trim().toLowerCase();
    return _sorted(
      _draft.visibleCatalogue.where(
        (a) =>
            !_draft.isPicked(a) &&
            (needle.isEmpty ||
                a.name.toLowerCase().contains(needle) ||
                (a.description ?? '').toLowerCase().contains(needle)),
      ),
    );
  }

  String _km(double? km) => km == null ? '' : '${km.toStringAsFixed(1)} km';

  String _placeLine(Attraction a) {
    final parts = [
      _districtName,
      if (a.distanceKm != null) _km(a.distanceKm),
    ].where((p) => p.isNotEmpty);
    return parts.join(' • ');
  }

  int get _visitMinutes =>
      _draft.stops.fold(0, (sum, s) => sum + s.visitMinutes);

  // ---------------------------------------------------------------------------
  // Actions

  Future<void> _chooseLocation() async {
    final chosen = await showModalBottomSheet<TripAnchor>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: PlannerHeading('Where does your trip start?'),
            ),
            for (final anchor in TripAnchor.all)
              ListTile(
                leading: Icon(
                  anchor.name == _draft.start.name
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: PlannerColors.green,
                ),
                title: Text('${anchor.name}, Sri Lanka'),
                onTap: () => Navigator.pop(sheet, anchor),
              ),
          ],
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    _locationChosen = true;
    _draft
      ..setStart(chosen)
      ..setDestination(chosen);
    await _draft.loadCatalogue();
  }

  Future<void> _changeDistrict(CatalogueItem? district) async {
    if (district == null || district.id == _draft.district?.id) return;
    if (_draft.stops.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const AppText('Change district?'),
          content: const Text(
            'A trip covers one district, so the places you picked will be cleared.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const AppText('Keep'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const AppText('Change'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    _locationChosen = false;
    _draft.setDistrict(district);
    await _loadDistrict();
  }

  /// Name, dates and end point, asked once before the route is planned.
  Future<bool> _tripInfo() async {
    final name = TextEditingController(
      text: _draft.title.trim().isNotEmpty
          ? _draft.title
          : '$_districtName Trip',
    );
    final today = DateTime.now();
    var start =
        _draft.startDate ??
        DateTime(
          today.year,
          today.month,
          today.day,
        ).add(const Duration(days: 1));
    var days = _draft.tripDays > 0
        ? _draft.tripDays
        : (_visitMinutes / 360).ceil().clamp(1, TripDraft.maxDays);
    var end = _draft.destination;
    String? error;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => StatefulBuilder(
        builder: (context, setLocal) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            MediaQuery.viewInsetsOf(context).bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PlannerHeading('Trip details', size: 20),
              const SizedBox(height: 8),
              TextField(
                key: const Key('planner_trip_name'),
                controller: name,
                maxLength: 80,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  label: AppText('Trip name'),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.event),
                      label: Text('Starts ${formatDay(start)}'),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: start,
                          firstDate: DateTime(
                            today.year,
                            today.month,
                            today.day,
                          ),
                          lastDate: today.add(const Duration(days: 365)),
                        );
                        if (picked != null) setLocal(() => start = picked);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  DropdownButton<int>(
                    key: const Key('planner_trip_days'),
                    value: days,
                    items: [
                      for (var d = 1; d <= TripDraft.maxDays; d++)
                        DropdownMenuItem(
                          value: d,
                          child: Text(tripLengthLabel(d)),
                        ),
                    ],
                    onChanged: (v) => setLocal(() => days = v ?? days),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: end.name,
                decoration: const InputDecoration(
                  label: AppText('Trip ends at'),
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final a in TripAnchor.all)
                    DropdownMenuItem(value: a.name, child: Text(a.name)),
                ],
                onChanged: (v) => setLocal(
                  () => end = TripAnchor.all.firstWhere((a) => a.name == v),
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              const SizedBox(height: 16),
              PlannerButton(
                'Create Trip Plan',
                primary: true,
                trailingIcon: Icons.arrow_forward,
                onPressed: () {
                  if (name.text.trim().length < 3) {
                    setLocal(
                      () => error = 'Give your trip a name (3+ characters).',
                    );
                    return;
                  }
                  Navigator.pop(sheet, true);
                },
              ),
            ],
          ),
        ),
      ),
    );

    if (ok != true) return false;
    _draft
      ..setTitle(name.text.trim())
      ..setTripLength(start, days)
      ..setDestination(end);
    return true;
  }

  Future<void> _createPlan() async {
    if (_draft.stops.isEmpty) {
      _say('Pick at least one place to visit.');
      return;
    }
    if (!await _tripInfo() || !mounted) return;
    _show(_Page.plan);
    await _draft.calculate();
  }

  Future<void> _retryEstimate() => _draft.calculate();

  Future<void> _save() async {
    final saved = await _draft.save();
    if (!mounted) return;
    if (saved == null) {
      _say(
        _draft.saveFailure?.userMessage ??
            'The trip could not be saved. Check the plan and try again.',
      );
      return;
    }
    setState(() {
      _savedTrip = saved;
      _history.clear();
      _page = _Page.created;
    });
  }

  Future<void> _saveChanges() async {
    final name = _editName.text.trim();
    if (name.length < 3) {
      _say('Give your trip a name (3+ characters).');
      return;
    }
    if (_draft.stops.isEmpty) {
      _say('Keep at least one place in the trip.');
      return;
    }
    _draft.setTitle(name);
    _beforeEdit = null;

    // No dates yet: go back to the chosen places and ask for the trip details
    // (prefilled with this name) before planning the route.
    if (_draft.startDate == null) {
      setState(() {
        _page = _history.isNotEmpty ? _history.removeLast() : _Page.selected;
      });
      await _createPlan();
      return;
    }

    await _draft.calculate();
    if (!mounted) return;

    if (_draft.editing != null && _draft.canSave) {
      await _save();
      return;
    }
    // Show the result (or why it does not fit) on the plan screen.
    setState(() {
      if (_history.isNotEmpty) _history.removeLast();
      _history.add(_Page.selected);
      _page = _Page.plan;
    });
  }

  void _addPending() {
    for (final a in _draft.catalogue) {
      if (_pending.contains(a.attractionId) && !_draft.isPicked(a)) {
        _draft.togglePlace(a);
      }
    }
    _back();
  }

  Future<void> _toggleSaved(Attraction a) async {
    final store = widget.saved;
    if (store == null) return;
    final error = await store.toggle(a.attractionId);
    if (error != null && mounted) _say(error);
  }

  // ---------------------------------------------------------------------------
  // Build

  @override
  Widget build(BuildContext context) {
    final canLeave =
        _history.isEmpty && (_page == _Page.home || _page == _Page.created);

    return PopScope(
      canPop: canLeave,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: switch (_page) {
        _Page.home => _home(),
        _Page.choose => _choose(),
        _Page.details => _details(),
        _Page.selected => _selected(),
        _Page.addPlace => _addPlace(),
        _Page.plan => _plan(),
        _Page.map => _mapView(),
        _Page.tripDetails => _tripDetails(),
        _Page.itinerary => _itinerary(),
        _Page.summary => _summary(),
        _Page.created => _created(),
        _Page.edit => _edit(),
      },
    );
  }

  VoidCallback? get _backAction {
    if (_page == _Page.home && widget.isRoot) return null;
    if (_page == _Page.created) return null;
    return _back;
  }

  List<Widget> get _barActions => [
    IconButton(
      key: const Key('planner_my_trips'),
      tooltip: 'My Trips',
      icon: const Icon(Icons.luggage_outlined),
      onPressed: _openMyTrips,
    ),
  ];

  Widget _loadingOr(List<Widget> Function() build) {
    if (_draft.lookupsLoading && _draft.districts.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final failure = _draft.lookupsFailure;
    if (failure != null) {
      return PlannerNotice(
        failure.userMessage,
        icon: Icons.cloud_off,
        color: Colors.red,
        action: TextButton(onPressed: _load, child: const AppText('Try again')),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: build(),
    );
  }

  // ---- 01 Trip Planner home -------------------------------------------------

  Widget _home() {
    final list = _discoverList;

    return PlannerScaffold(
      key: const Key('planner_home'),
      title: 'Plan Your Trip\nPlaces Near You',
      onBack: _backAction,
      actions: _barActions,
      footer: PlannerButton(
        'Plan Trip',
        key: const Key('planner_plan_trip'),
        primary: true,
        trailingIcon: Icons.arrow_forward,
        onPressed: _draft.catalogue.isEmpty ? null : () => _show(_Page.choose),
      ),
      children: [
        _loadingOr(
          () => [
            PlannerPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.location_on, color: PlannerColors.green),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const AppText(
                              'Trip Location',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            Text(
                              '${_draft.start.name}, Sri Lanka',
                              style: const TextStyle(
                                color: PlannerColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 100,
                        child: PlannerButton(
                          'Change',
                          key: const Key('planner_change_location'),
                          onPressed: _chooseLocation,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 22),
                  const PlannerHeading('Filter Places', size: 16),
                  _interestChips(allLabel: 'All Attractions'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _districtField()),
                      const SizedBox(width: 10),
                      Expanded(child: _interestField()),
                    ],
                  ),
                  const Divider(height: 22),
                  Row(
                    children: [
                      const Icon(Icons.swap_vert, color: PlannerColors.green),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: AppText(
                          'Distance Order',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      DropdownButton<bool>(
                        value: _nearestFirst,
                        underline: const SizedBox.shrink(),
                        items: const [
                          DropdownMenuItem(
                            value: true,
                            child: AppText('Nearest First'),
                          ),
                          DropdownMenuItem(
                            value: false,
                            child: AppText('Farthest First'),
                          ),
                        ],
                        onChanged: (v) =>
                            setState(() => _nearestFirst = v ?? true),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            PlannerHeading(
              'Nearby Attractions',
              trailing: list.length > 3
                  ? TextButton(
                      onPressed: () => _show(_Page.choose),
                      child: Text('See all ${list.length}'),
                    )
                  : null,
            ),
            ..._catalogueState(list.take(3).toList()),
          ],
        ),
      ],
    );
  }

  List<Widget> _catalogueState(List<Attraction> items) {
    if (_draft.catalogueLoading && _draft.catalogue.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    final failure = _draft.catalogueFailure;
    if (failure != null) {
      return [
        PlannerNotice(
          failure.userMessage,
          icon: Icons.cloud_off,
          color: Colors.red,
          action: TextButton(
            onPressed: _draft.loadCatalogue,
            child: const AppText('Try again'),
          ),
        ),
      ];
    }
    if (items.isEmpty) {
      return [
        PlannerNotice(
          _draft.catalogue.isEmpty
              ? 'No places are listed for $_districtName yet.'
              : 'No places match this interest. Try All Attractions.',
        ),
      ];
    }
    return [for (final a in items) _placeRow(a)];
  }

  Widget _placeRow(Attraction a) => PlannerPlaceRow(
    key: Key('planner_place_${a.attractionId}'),
    name: a.name,
    district: _districtName,
    imageUrl: a.imageUrl,
    subtitle: _placeLine(a),
    onTap: () => _openDetail(a),
    trailing: PlannerAddChip(
      added: _draft.isPicked(a),
      onTap: () => _draft.togglePlace(a),
    ),
  );

  Widget _interestChips({String allLabel = 'All'}) {
    final selected = _draft.interestIds.isEmpty
        ? null
        : _draft.interestIds.first;

    Widget chip(String label, String? id) => Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        showCheckmark: false,
        label: Text(label),
        selected: selected == id,
        backgroundColor: PlannerColors.mint,
        selectedColor: PlannerColors.green,
        labelStyle: TextStyle(
          color: selected == id ? Colors.white : PlannerColors.ink,
          fontWeight: FontWeight.w600,
        ),
        shape: const StadiumBorder(),
        side: const BorderSide(color: PlannerColors.edge),
        onSelected: (_) => _draft.setInterest(id),
      ),
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          chip(allLabel, null),
          for (final i in _draft.interests) chip(i.name, i.id),
        ],
      ),
    );
  }

  Widget _districtField() => DropdownButtonFormField<String>(
    key: ValueKey('planner_district_${_draft.district?.id}'),
    initialValue: _draft.district?.id,
    isExpanded: true,
    decoration: const InputDecoration(
      label: AppText('District'),
      border: OutlineInputBorder(),
      isDense: true,
    ),
    items: [
      for (final d in _draft.districts)
        DropdownMenuItem(value: d.id, child: Text(d.name)),
    ],
    onChanged: (id) =>
        _changeDistrict(_draft.districts.where((d) => d.id == id).firstOrNull),
  );

  Widget _interestField() => DropdownButtonFormField<String?>(
    key: ValueKey('planner_interest_${_draft.interestIds.join()}'),
    initialValue: _draft.interestIds.isEmpty ? null : _draft.interestIds.first,
    isExpanded: true,
    decoration: const InputDecoration(
      label: AppText('Interest'),
      border: OutlineInputBorder(),
      isDense: true,
    ),
    items: [
      const DropdownMenuItem<String?>(
        value: null,
        child: AppText('All Interests'),
      ),
      for (final i in _draft.interests)
        DropdownMenuItem<String?>(value: i.id, child: Text(i.name)),
    ],
    onChanged: _draft.setInterest,
  );

  // ---- 02 Filtered attractions ----------------------------------------------

  Widget _choose() {
    final list = _discoverList;

    return PlannerScaffold(
      title: 'Choose Places\nfor Your Trip',
      onBack: _backAction,
      actions: _barActions,
      footer: PlannerButton(
        'Add Selected Places (${_draft.stops.length})',
        key: const Key('planner_add_selected'),
        primary: true,
        icon: Icons.star_border,
        onPressed: _draft.stops.isEmpty ? null : () => _show(_Page.selected),
      ),
      children: [
        const PlannerHeading('Attractions Near You'),
        Text(
          'Sorted by distance from ${_draft.start.name} '
          '(${_nearestFirst ? 'nearest' : 'farthest'} first)',
          style: const TextStyle(color: PlannerColors.muted),
        ),
        const SizedBox(height: 6),
        _interestChips(),
        const SizedBox(height: 4),
        ..._catalogueState(list),
      ],
    );
  }

  // ---- 03 Attraction details ------------------------------------------------

  Widget _details() {
    final a = _detail!;
    final picked = _draft.isPicked(a);
    final store = widget.saved;
    final interests = [
      for (final i in _draft.interests)
        if (a.interestIds.contains(i.id)) i.name,
    ];

    return PlannerScaffold(
      title: '',
      banner: destinationAsset(a.name, _districtName),
      bannerHeight: 180,
      onBack: _backAction,
      footer: PlannerPair(
        PlannerButton(
          picked ? 'Added to Plan' : 'Add to Plan',
          icon: picked ? Icons.check_circle : Icons.add_circle_outline,
          onPressed: () => _draft.togglePlace(a),
        ),
        PlannerButton(
          'Add to Trip',
          key: const Key('planner_add_to_trip'),
          primary: true,
          trailingIcon: Icons.arrow_forward,
          onPressed: () {
            if (!_draft.isPicked(a)) _draft.togglePlace(a);
            _history.remove(_Page.selected);
            _show(_Page.selected);
          },
        ),
      ),
      children: [
        PlannerHeading(a.name, size: 24),
        Row(
          children: [
            const Icon(Icons.place, color: PlannerColors.green, size: 20),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                '$_districtName, Sri Lanka',
                style: const TextStyle(color: PlannerColors.muted),
              ),
            ),
            if (store != null)
              ListenableBuilder(
                listenable: store,
                builder: (context, _) => IconButton(
                  tooltip: store.isSaved(a.attractionId)
                      ? 'Saved'
                      : 'Save place',
                  icon: Icon(
                    store.isSaved(a.attractionId)
                        ? Icons.favorite
                        : Icons.favorite_border,
                    color: PlannerColors.green,
                  ),
                  onPressed: store.isPending(a.attractionId)
                      ? null
                      : () => _toggleSaved(a),
                ),
              ),
            IconButton(
              tooltip: 'Copy to share',
              icon: const Icon(
                Icons.share_outlined,
                color: PlannerColors.green,
              ),
              onPressed: () {
                final lat = a.latitude;
                final lng = a.longitude;
                Clipboard.setData(
                  ClipboardData(
                    text: lat == null || lng == null
                        ? '${a.name}, $_districtName, Sri Lanka'
                        : '${a.name}, $_districtName, Sri Lanka\n'
                              'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
                  ),
                );
                _say('Place copied. Paste it to share.');
              },
            ),
          ],
        ),
        PlannerPanel(
          child: Row(
            children: [
              const PlannerStat(
                icon: Icons.attractions,
                label: 'Type',
                value: 'Attraction',
              ),
              PlannerStat(
                icon: Icons.eco_outlined,
                label: 'Interests',
                value: interests.isEmpty ? '—' : interests.take(2).join(', '),
              ),
              PlannerStat(
                icon: Icons.schedule,
                label: 'Visit',
                value: visitLabel(a.defaultVisitMinutes ?? 60),
              ),
            ],
          ),
        ),
        const PlannerHeading('About This Place'),
        Text(
          (a.description ?? '').trim().isEmpty
              ? 'No description has been added for this place yet.'
              : a.description!,
          style: const TextStyle(height: 1.4),
        ),
        const SizedBox(height: 12),
        const PlannerHeading('Visitor Information'),
        PlannerPanel(
          child: Row(
            children: [
              PlannerStat(
                icon: Icons.route,
                label: 'From ${_draft.start.name}',
                value: a.distanceKm == null ? '—' : _km(a.distanceKm),
              ),
              PlannerStat(
                icon: Icons.timer_outlined,
                label: 'Suggested visit',
                value: visitLabel(a.defaultVisitMinutes ?? 60),
              ),
              PlannerStat(
                icon: Icons.access_time,
                label: 'Opening hours',
                value: (a.openingHours ?? '').trim().isEmpty
                    ? 'Not listed'
                    : a.openingHours!,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---- 04 Selected places review --------------------------------------------

  Widget _selected() {
    final stops = _draft.stops;
    final farthest = stops
        .map((s) => _lookup(s.attraction.attractionId)?.distanceKm)
        .whereType<double>()
        .fold<double?>(null, (m, v) => m == null || v > m ? v : m);

    return PlannerScaffold(
      title: 'Your Selected Places',
      onBack: _backAction,
      actions: _barActions,
      footer: PlannerButton(
        'Create Trip Plan',
        key: const Key('planner_create_plan'),
        primary: true,
        trailingIcon: Icons.arrow_forward,
        onPressed: stops.isEmpty ? null : _createPlan,
      ),
      children: [
        PlannerHeading(
          'Selected Places (${stops.length})',
          trailing: stops.isEmpty
              ? null
              : SizedBox(
                  width: 90,
                  child: PlannerButton(
                    'Edit',
                    icon: Icons.edit_outlined,
                    onPressed: () => _show(_Page.edit),
                  ),
                ),
        ),
        if (stops.isEmpty)
          const PlannerNotice('No places yet. Add places to start your plan.'),
        for (var i = 0; i < stops.length; i++)
          PlannerPlaceRow(
            name: stops[i].attraction.name,
            district: _districtName,
            imageUrl: stops[i].attraction.imageUrl,
            subtitle: _placeLine(
              _lookup(stops[i].attraction.attractionId) ?? stops[i].attraction,
            ),
            onTap: () => _openDetail(stops[i].attraction),
            trailing: IconButton(
              tooltip: 'Remove',
              icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
              onPressed: () => _draft.removeStop(i),
            ),
          ),
        const SizedBox(height: 6),
        PlannerButton(
          '+ Add Place',
          key: const Key('planner_add_place'),
          onPressed: () => _show(_Page.addPlace),
        ),
        const SizedBox(height: 8),
        const PlannerHeading('Trip Overview'),
        PlannerPanel(
          child: Row(
            children: [
              PlannerStat(
                icon: Icons.place_outlined,
                label: 'Places',
                value: '${stops.length}',
              ),
              PlannerStat(
                icon: Icons.route_outlined,
                label: 'Farthest',
                value: farthest == null ? '—' : '~ ${_km(farthest)}',
              ),
              PlannerStat(
                icon: Icons.schedule,
                label: 'Visit time',
                value: stops.isEmpty ? '—' : visitLabel(_visitMinutes),
              ),
            ],
          ),
        ),
        const Text(
          'Driving distance and times are calculated when you create the plan.',
          style: TextStyle(color: PlannerColors.muted, fontSize: 12),
        ),
      ],
    );
  }

  // ---- 05 Add more places ---------------------------------------------------

  Widget _addPlace() {
    final list = _addList;

    return PlannerScaffold(
      title: 'Add Place',
      onBack: _backAction,
      footer: PlannerButton(
        'Add Selected Places (${_pending.length})',
        key: const Key('planner_add_pending'),
        primary: true,
        icon: Icons.add,
        onPressed: _pending.isEmpty ? null : _addPending,
      ),
      children: [
        TextField(
          key: const Key('planner_add_search'),
          onChanged: (v) => setState(() => _addQuery = v),
          decoration: InputDecoration(
            hint: AppText('Search attractions, places, or activities…'),
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
          ),
        ),
        const SizedBox(height: 8),
        _interestChips(),
        const SizedBox(height: 4),
        if (list.isEmpty)
          const PlannerNotice(
            'No more places match. Try another search or interest.',
          ),
        for (final a in list)
          PlannerPlaceRow(
            name: a.name,
            district: _districtName,
            imageUrl: a.imageUrl,
            subtitle: _placeLine(a),
            onTap: () => _openDetail(a),
            trailing: PlannerAddChip(
              added: _pending.contains(a.attractionId),
              onTap: () => setState(() {
                if (!_pending.add(a.attractionId)) {
                  _pending.remove(a.attractionId);
                }
              }),
            ),
          ),
      ],
    );
  }

  // ---- Route state shared by 06 to 10 --------------------------------------

  /// Null when the route is ready; otherwise what to show instead.
  List<Widget>? _routeState() {
    if (_draft.startDate == null || _draft.stops.isEmpty) {
      return [
        PlannerNotice(
          _draft.stops.isEmpty
              ? 'Pick at least one place to visit.'
              : 'Add your trip dates to plan the route.',
          icon: Icons.info_outline,
          color: PlannerColors.green,
          action: TextButton(
            onPressed: _draft.stops.isEmpty
                ? () => _show(_Page.choose)
                : _createPlan,
            child: Text(_draft.stops.isEmpty ? 'Choose places' : 'Add dates'),
          ),
        ),
      ];
    }
    if (_draft.estimating ||
        (_draft.estimate == null && _draft.estimateFailure == null)) {
      return const [
        Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              AppText('Planning your route and schedule…'),
            ],
          ),
        ),
      ];
    }
    final failure = _draft.estimateFailure;
    if (failure != null) {
      return [
        PlannerNotice(
          failure.statusCode == 503
              ? 'Route planning is unavailable right now (the routing service is not configured). Try again later.'
              : failure.userMessage,
          icon: Icons.cloud_off,
          color: Colors.red,
          action: TextButton(
            onPressed: _retryEstimate,
            child: const AppText('Try again'),
          ),
        ),
      ];
    }
    final estimate = _draft.estimate!;
    if (!estimate.isAvailable || estimate.isConflict || estimate.days.isEmpty) {
      return [
        PlannerNotice(
          estimate.isConflict
              ? 'These places do not fit into ${tripLengthLabel(_draft.tripDays)}. '
                    'Add a day or remove a place.'
              : 'A driving route could not be found for these places.',
          icon: Icons.warning_amber_rounded,
          color: Colors.orange,
        ),
        for (final w in estimate.warnings)
          Text('• $w', style: const TextStyle(color: PlannerColors.muted)),
        const SizedBox(height: 8),
        PlannerPair(
          PlannerButton(
            'Change dates',
            icon: Icons.event,
            onPressed: () async {
              if (await _tripInfo()) await _draft.calculate();
            },
          ),
          PlannerButton(
            'Edit places',
            icon: Icons.edit_outlined,
            onPressed: () => _show(_Page.edit),
          ),
        ),
      ];
    }
    return null;
  }

  int get _plannedStops =>
      _draft.estimate?.days.fold<int>(0, (n, d) => n + d.stops.length) ??
      _draft.stops.length;

  /// Day headings and numbered stops from the server's schedule.
  List<Widget> _timeline({int? onlyDay}) {
    final days = _draft.estimate?.days ?? const <ProposedDay>[];
    final widgets = <Widget>[];
    var number = 0;

    for (final day in days) {
      if (onlyDay != null && day.dayNumber != onlyDay) {
        number += day.stops.length;
        continue;
      }
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 2),
          child: Row(
            children: [
              Icon(Icons.circle, size: 12, color: dayColor(day.dayNumber)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Day ${day.dayNumber} – ${formatDay(day.localDate)}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: PlannerColors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      if (day.stops.isEmpty) {
        widgets.add(
          const Text(
            'Free day — no places planned.',
            style: TextStyle(color: PlannerColors.muted),
          ),
        );
      }
      for (final stop in day.stops) {
        number++;
        final place = _lookup(stop.attractionId);
        widgets.add(
          PlannerPlaceRow(
            number: number,
            name: stop.attractionName,
            district: _districtName,
            subtitle:
                'Day ${day.dayNumber} • ${stopTiming(stop.arrival, stop.departure)}\n'
                '${place?.distanceKm == null ? '' : '${_km(place!.distanceKm)} • '}'
                '${visitLabel(stop.visitMinutes)}',
            onTap: place == null ? null : () => _openDetail(place),
            trailing: const Icon(
              Icons.chevron_right,
              color: PlannerColors.muted,
            ),
          ),
        );
        for (final w in stop.warnings) {
          widgets.add(
            Text(
              '⚠ $w',
              style: const TextStyle(color: Colors.orange, fontSize: 12),
            ),
          );
        }
      }
    }
    return widgets;
  }

  Widget _routeTotals() {
    final e = _draft.estimate;
    return PlannerPanel(
      child: Row(
        children: [
          PlannerStat(
            icon: Icons.place_outlined,
            label: 'Places',
            value: '$_plannedStops',
          ),
          PlannerStat(
            icon: Icons.route_outlined,
            label: 'Driving',
            value: e?.distanceMeters == null
                ? '—'
                : '~ ${formatDistance(e!.distanceMeters)}',
          ),
          PlannerStat(
            icon: Icons.schedule,
            label: 'Drive time',
            value: e?.durationSeconds == null
                ? '—'
                : '~ ${formatDuration(e!.durationSeconds)}',
          ),
        ],
      ),
    );
  }

  Widget _savePlanFooter() => PlannerButton(
    'Continue',
    key: const Key('planner_save_plan'),
    primary: true,
    trailingIcon: Icons.arrow_forward,
    onPressed: _draft.canSave ? () => _show(_Page.tripDetails) : null,
  );

  // ---- 06 Itinerary preview -------------------------------------------------

  Widget _plan() {
    final state = _routeState();

    return PlannerScaffold(
      title: 'Your Trip Plan',
      subtitle: _draft.title,
      onBack: _backAction,
      footer: _savePlanFooter(),
      children:
          state ??
          [
            PlannerHeading(
              'Trip Itinerary ($_plannedStops Places)',
              trailing: SizedBox(
                width: 90,
                child: PlannerButton(
                  'Edit',
                  icon: Icons.edit_outlined,
                  onPressed: () => _show(_Page.edit),
                ),
              ),
            ),
            ..._timeline(),
            const SizedBox(height: 8),
            _routeTotals(),
            const SizedBox(height: 6),
            PlannerButton(
              'Map View',
              key: const Key('planner_map_view'),
              icon: Icons.map_outlined,
              onPressed: () => _show(_Page.map),
            ),
          ],
    );
  }

  // ---- 07 Map view ----------------------------------------------------------

  List<MapStop> get _mapStops {
    final stops = <MapStop>[];
    for (final day in _draft.estimate?.days ?? const <ProposedDay>[]) {
      for (final stop in day.stops) {
        final place = _lookup(stop.attractionId);
        if (place?.latitude != null && place?.longitude != null) {
          stops.add(
            MapStop(
              label: stop.attractionName,
              latitude: place!.latitude!,
              longitude: place.longitude!,
              day: day.dayNumber,
            ),
          );
        }
      }
    }
    return stops;
  }

  Widget _mapView() {
    final state = _routeState();

    return PlannerScaffold(
      title: 'Trip Plan – Map View',
      onBack: _backAction,
      footer: _savePlanFooter(),
      children:
          state ??
          [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: TripMap(
                stops: _mapStops,
                encodedPolyline: _draft.estimate?.encodedPolyline,
                height: 260,
              ),
            ),
            const SizedBox(height: 8),
            PlannerHeading('Trip Route ($_plannedStops Places)'),
            ..._timeline(),
          ],
    );
  }

  // ---- 08 Trip plan details -------------------------------------------------

  Widget _coverCard({double photoWidth = 112, double photoHeight = 120}) {
    final first = _draft.stops.isEmpty ? null : _draft.stops.first.attraction;
    final from = _draft.startDate;
    final to = _draft.endDate;

    return PlannerPanel(
      child: Row(
        children: [
          PlannerPhoto(
            name: first?.name ?? _districtName,
            district: _districtName,
            imageUrl: first?.imageUrl,
            width: photoWidth,
            height: photoHeight,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _draft.title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: PlannerColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                _iconLine(
                  Icons.timer_outlined,
                  tripLengthLabel(_draft.tripDays),
                ),
                if (from != null && to != null)
                  _iconLine(
                    Icons.event,
                    '${formatDay(from)} – ${formatDay(to)}',
                  ),
                _iconLine(
                  Icons.route,
                  _draft.estimate?.distanceMeters == null
                      ? 'Distance pending'
                      : '~ ${formatDistance(_draft.estimate!.distanceMeters)}',
                ),
                _iconLine(
                  Icons.flag_outlined,
                  '${_draft.start.name} → ${_draft.destination.name}',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconLine(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 3),
    child: Row(
      children: [
        Icon(icon, size: 16, color: PlannerColors.green),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text, style: const TextStyle(color: PlannerColors.muted)),
        ),
      ],
    ),
  );

  Widget _tripDetails() {
    final state = _routeState();

    return PlannerScaffold(
      title: 'Trip Plan – Details',
      onBack: _backAction,
      footer: PlannerPair(
        PlannerButton('Back', icon: Icons.arrow_back, onPressed: _back),
        PlannerButton(
          'Day Plan',
          key: const Key('planner_details_save'),
          primary: true,
          trailingIcon: Icons.arrow_forward,
          onPressed: _draft.canSave ? () => _show(_Page.itinerary) : null,
        ),
      ),
      children:
          state ??
          [
            PlannerHeading(
              'Trip Details',
              trailing: SizedBox(
                width: 90,
                child: PlannerButton(
                  'Edit',
                  icon: Icons.edit_outlined,
                  onPressed: () => _show(_Page.edit),
                ),
              ),
            ),
            _coverCard(),
            PlannerHeading('Itinerary ($_plannedStops Places)'),
            ..._timeline(),
          ],
    );
  }

  // ---- 09 Day-by-day itinerary ----------------------------------------------

  Widget _itinerary() {
    final state = _routeState();
    final days = _draft.estimate?.days ?? const <ProposedDay>[];

    return PlannerScaffold(
      title: 'Trip Itinerary',
      subtitle: _draft.title,
      onBack: _backAction,
      footer: PlannerPair(
        PlannerButton('+ Add Place', onPressed: () => _show(_Page.addPlace)),
        PlannerButton(
          'Review & Save',
          key: const Key('planner_itinerary_save'),
          primary: true,
          onPressed: _draft.canSave ? () => _show(_Page.summary) : null,
        ),
      ),
      children:
          state ??
          [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final day in days)
                  ChoiceChip(
                    label: Text('Day ${day.dayNumber}'),
                    selected: _day == day.dayNumber,
                    selectedColor: PlannerColors.mint,
                    side: const BorderSide(color: PlannerColors.edge),
                    onSelected: (_) => setState(() => _day = day.dayNumber),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.summarize_outlined, size: 18),
                  label: const AppText('Summary'),
                  side: const BorderSide(color: PlannerColors.edge),
                  onPressed: () => _show(_Page.summary),
                ),
              ],
            ),
            ..._timeline(onlyDay: _day),
          ],
    );
  }

  // ---- 10 Review and save ---------------------------------------------------

  Widget _summary() {
    final state = _routeState();
    final e = _draft.estimate;
    final from = _draft.startDate;
    final to = _draft.endDate;

    return PlannerScaffold(
      title: 'Trip Summary',
      onBack: _backAction,
      footer: PlannerPair(
        PlannerButton('Back', icon: Icons.arrow_back, onPressed: _back),
        PlannerButton(
          _draft.saving
              ? 'Saving…'
              : (_draft.editing == null ? 'Save Trip' : 'Save Changes'),
          key: const Key('planner_save_trip'),
          primary: true,
          icon: Icons.check,
          onPressed: _draft.saving || !_draft.canSave ? null : _save,
        ),
      ),
      children:
          state ??
          [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 140,
                child: DestinationPhoto(
                  name: _draft.stops.isEmpty
                      ? _districtName
                      : _draft.stops.first.attraction.name,
                  district: _districtName,
                  imageUrl: _draft.stops.isEmpty
                      ? null
                      : _draft.stops.first.attraction.imageUrl,
                ),
              ),
            ),
            const SizedBox(height: 6),
            PlannerSummaryRow(
              icon: Icons.badge_outlined,
              label: 'Trip Name',
              value: _draft.title,
            ),
            PlannerSummaryRow(
              icon: Icons.timer_outlined,
              label: 'Duration',
              value: tripLengthLabel(_draft.tripDays),
            ),
            if (from != null && to != null)
              PlannerSummaryRow(
                icon: Icons.event,
                label: 'Dates',
                value: '${formatDay(from)} – ${formatDay(to)}',
              ),
            PlannerSummaryRow(
              icon: Icons.flag_outlined,
              label: 'Start / End',
              value: '${_draft.start.name} → ${_draft.destination.name}',
            ),
            PlannerSummaryRow(
              icon: Icons.place_outlined,
              label: 'Places',
              value: '$_plannedStops Places',
            ),
            PlannerSummaryRow(
              icon: Icons.route,
              label: 'Total Distance',
              value: e?.distanceMeters == null
                  ? '—'
                  : '~ ${formatDistance(e!.distanceMeters)}',
            ),
            PlannerSummaryRow(
              icon: Icons.directions_car_outlined,
              label: 'Driving Time',
              value: e?.durationSeconds == null
                  ? '—'
                  : '~ ${formatDuration(e!.durationSeconds)}',
            ),
            PlannerSummaryRow(
              icon: Icons.schedule,
              label: 'Time at Places',
              value: visitLabel(_visitMinutes),
            ),
            if (_draft.saveFailure != null)
              PlannerNotice(
                _draft.saveFailure!.userMessage,
                icon: Icons.error_outline,
                color: Colors.red,
              ),
          ],
    );
  }

  // ---- 11 Trip created ------------------------------------------------------

  Widget _created() {
    final trip = _savedTrip!;
    final first = trip.days.expand((d) => d.stops).firstOrNull;

    return PlannerScaffold(
      key: const Key('planner_created'),
      title: '',
      bannerHeight: 90,
      onBack: null,
      actions: _barActions,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlannerButton(
            'My Trips',
            key: const Key('planner_created_my_trips'),
            primary: true,
            trailingIcon: Icons.arrow_forward,
            onPressed: () async {
              await _openMyTrips();
              if (mounted) _finishCreated();
            },
          ),
          const SizedBox(height: 8),
          PlannerButton('+ Plan Another Trip', onPressed: _finishCreated),
        ],
      ),
      children: [
        const Icon(Icons.check_circle, size: 88, color: Color(0xFF39BE13)),
        const Center(
          child: AppText(
            'Trip Plan Created!',
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: PlannerColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 8),
        PlannerPanel(
          child: Row(
            children: [
              PlannerPhoto(
                name: first?.attractionName ?? trip.districtName,
                district: trip.districtName,
                width: 92,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trip.title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${trip.totalStops} places • ${tripLengthLabel(trip.days.length)}',
                      style: const TextStyle(color: PlannerColors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Center(
          child: AppText(
            'Your trip has been saved to My Trips.',
            style: TextStyle(color: PlannerColors.muted),
          ),
        ),
        const SizedBox(height: 14),
        PlannerPair(
          PlannerButton(
            'View Itinerary',
            key: const Key('planner_view_itinerary'),
            icon: Icons.view_timeline_outlined,
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TripStartScreen(
                    tripId: trip.tripId,
                    repository: widget.repository,
                    saved: widget.saved,
                  ),
                ),
              );
              if (mounted) _finishCreated();
            },
          ),
          PlannerButton(
            'Edit Trip',
            icon: Icons.edit_outlined,
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TripPlannerScreen(
                    repository: widget.repository,
                    saved: widget.saved,
                    editing: trip,
                  ),
                ),
              );
              if (mounted) _finishCreated();
            },
          ),
        ),
      ],
    );
  }

  /// Leaves the success screen: a pushed planner closes, the tab starts over.
  void _finishCreated() {
    if (widget.isRoot) {
      _restart();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  // ---- 13 Edit trip ---------------------------------------------------------

  Widget _edit() {
    final stops = _draft.stops;

    if (_draft.lookupsLoading && _draft.districts.isEmpty) {
      return PlannerScaffold(
        title: 'Edit Trip',
        onBack: _back,
        children: const [
          Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
      );
    }

    return PlannerScaffold(
      key: const Key('planner_edit'),
      title: 'Edit Trip',
      subtitle: _draft.editing?.title,
      onBack: _back,
      footer: PlannerPair(
        PlannerButton('Cancel', onPressed: _back),
        PlannerButton(
          _draft.estimating || _draft.saving ? 'Saving…' : 'Save Changes',
          key: const Key('planner_save_changes'),
          primary: true,
          icon: Icons.save_outlined,
          onPressed: stops.isEmpty || _draft.estimating || _draft.saving
              ? null
              : _saveChanges,
        ),
      ),
      children: [
        const PlannerHeading('Trip Name', size: 16),
        TextField(
          key: const Key('planner_edit_name'),
          controller: _editName,
          maxLength: 80,
          decoration: InputDecoration(
            hint: AppText('Trip name'),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        Row(
          children: [
            const Expanded(child: PlannerHeading('Duration', size: 16)),
            DropdownButton<int>(
              key: const Key('planner_edit_days'),
              value: _draft.tripDays.clamp(1, TripDraft.maxDays),
              items: [
                for (var d = 1; d <= TripDraft.maxDays; d++)
                  DropdownMenuItem(value: d, child: Text(tripLengthLabel(d))),
              ],
              onChanged: (d) {
                final from = _draft.startDate ?? DateTime.now();
                if (d != null) _draft.setTripLength(from, d);
              },
            ),
          ],
        ),
        Row(
          children: [
            const Expanded(child: PlannerHeading('Start Date', size: 16)),
            TextButton.icon(
              icon: const Icon(Icons.event),
              label: Text(
                _draft.startDate == null
                    ? 'Choose'
                    : formatDay(_draft.startDate!),
              ),
              onPressed: () async {
                final today = DateTime.now();
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _draft.startDate ?? today,
                  firstDate: DateTime(today.year, today.month, today.day),
                  lastDate: today.add(const Duration(days: 365)),
                );
                if (picked != null) {
                  _draft.setTripLength(
                    picked,
                    _draft.tripDays.clamp(1, TripDraft.maxDays),
                  );
                }
              },
            ),
          ],
        ),
        PlannerHeading('Itinerary (${stops.length} Places)'),
        const Text(
          'Drag the handle to change the order.',
          style: TextStyle(color: PlannerColors.muted, fontSize: 12),
        ),
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorderItem: _draft.moveStop,
          children: [
            for (var i = 0; i < stops.length; i++)
              PlannerPlaceRow(
                key: ValueKey('edit_${stops[i].attraction.attractionId}'),
                number: i + 1,
                name: stops[i].attraction.name,
                district: _districtName,
                imageUrl: stops[i].attraction.imageUrl,
                subtitle: 'Visit ${visitLabel(stops[i].visitMinutes)}',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ReorderableDragStartListener(
                      index: i,
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(
                          Icons.drag_indicator,
                          color: PlannerColors.muted,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove',
                      icon: const Icon(
                        Icons.remove_circle_outline,
                        color: Colors.red,
                      ),
                      onPressed: () => _draft.removeStop(i),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        PlannerButton('+ Add Place', onPressed: () => _show(_Page.addPlace)),
        if (_draft.saveFailure != null)
          PlannerNotice(
            _draft.saveFailure!.userMessage,
            icon: Icons.error_outline,
            color: Colors.red,
          ),
      ],
    );
  }
}
