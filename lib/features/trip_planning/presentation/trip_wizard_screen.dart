import 'package:flutter/material.dart';
import '../../../shared/widgets/solo_logo_badge.dart';
import 'package:geolocator/geolocator.dart';

import '../../../app/solo_services_scope.dart';
import '../../../core/config/maps_config.dart';
import '../../local_lens/infrastructure/local_lens_api_repository.dart';
import '../../local_lens/presentation/place_local_lens_section.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/theme/solo_palette.dart';
import '../../../core/theme/solo_tokens.dart';
import '../../../shared/widgets/solo_feedback_widgets.dart';
import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'trip_map.dart';
import 'trip_draft.dart';
import 'trip_saved_screen.dart';
import 'trip_ui.dart';
import 'live_places_panel.dart';
import 'place_detail_screen.dart';
import 'nearby_attraction_photo.dart';
import 'nearby_recommendations.dart';
import 'trip_selected_places_screen.dart';
import 'trip_itinerary_preview.dart';
import 'trip_plan_details_view.dart';
import 'trip_detail_screen.dart';
import 'trip_edit_screen.dart';
import '../../../core/theme/solo_colors.dart';
import 'package:solomate_flutter/core/location/location_access.dart';

/// Plan a new trip, or edit a saved one: basics, places, order, route, review.
final class TripWizardScreen extends StatefulWidget {
  const TripWizardScreen({
    super.key,
    required this.repository,
    this.editing,
    this.initialStep = 0,
    this.returnToMyTrips = false,
  });

  final TripPlanningApiRepository repository;
  final TripDetails? editing;
  final int initialStep;
  final bool returnToMyTrips;

  @override
  State<TripWizardScreen> createState() => _TripWizardScreenState();
}

final class _TripWizardScreenState extends State<TripWizardScreen> {
  late final TripDraft _draft = TripDraft(
    widget.repository,
    editing: widget.editing,
  );
  final _routeMapController = TripMapController();
  final _searchController = TextEditingController();
  final _interestSearch = TextEditingController();
  bool _discoveryInitialized = false;
  bool _filtersExpanded = true;
  bool _filtersApplied = false;
  int _liveSearchRevision = 0;
  String? _pendingDistrict;
  Set<String> _pendingInterests = {};
  double _pendingRadius = 10;
  TripAnchor _pendingOrigin = TripAnchor.all.first;
  TripAnchor _nearbyOrigin = TripAnchor.all.first;
  bool _nearbyStarted = false;
  bool _nearbyLoading = false;
  bool _locating = false;
  int _nearbyRevision = 0;
  List<Attraction> _nearby = const [];
  int _nearbyLimit = 4;
  bool _nearbyReady = false;
  String? _nearbyError;
  String? _locationNote;
  (double, double)? _gpsCenter;
  int _step = 0;
  bool get _savedEditor => widget.editing != null;
  bool _editSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (_savedEditor) _step = widget.initialStep == 1 ? 1 : 5;
    _loadInitialStep();
  }

  Future<void> _loadInitialStep() async {
    await _draft.loadLookups();
    if (!mounted || !_savedEditor || _draft.lookupsFailure != null) return;
    // Limit discovery queries to the normal maximum when adding saved-trip stops.
    _draft.setRadius(50);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _interestSearch.dispose();
    _draft.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    if (_savedEditor && _step == 1) {
      setState(() {
        _error = null;
        _step = 5;
      });
      return;
    }
    String? problem;

    switch (_step) {
      case 0:
        _initializeDiscovery();
        if (_filtersDirty || !_filtersApplied) {
          if (!await _applyDiscoveryFilters() || !mounted) return;
        }
        if (!await _collectTripDetails() || !mounted) return;
        problem = _draft.basicsError;
      case 1:
        problem = _draft.stopsError;
      case 2:
        problem = _draft.stopsError;
    }

    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

    setState(() {
      _error = null;
      _step++;
    });

    if (_step == 1 && _draft.catalogue.isEmpty && !_draft.catalogueLoading) {
      await _draft.loadCatalogue();
    }

    if (mounted &&
        _step == 3 &&
        _draft.estimate == null &&
        !_draft.estimating) {
      await _draft.calculate();
    }
  }

  void _back() {
    if (_editSaving || _draft.saving || _startingTrip) return;
    if (_savedEditor) {
      if (_step == 1) {
        setState(() {
          _error = null;
          _step = 5;
        });
      } else {
        Navigator.of(context).pop();
      }
      return;
    }
    if (_step == 0) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _error = null;
      if (_step == 1) _discoveryInitialized = false;
      _step--;
    });
  }

  bool _startingTrip = false;

  Future<void> _saveEditedTrip() async {
    if (_editSaving || _draft.saving) return;
    final problem = _draft.basicsError ?? _draft.stopsError;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _editSaving = true;
      _error = null;
    });
    try {
      await _draft.calculate();
      if (!mounted) return;
      if (!_draft.canSave) {
        setState(
          () => _error =
              _draft.estimateFailure?.userMessage ??
              ((_draft.estimate?.days.length ?? 0) > 1
                  ? 'Stops span multiple days. Adjust your stops or durations to fit one scheduled day.'
                  : 'The itinerary could not be scheduled. Check route warnings, dates and visit durations.'),
        );
        return;
      }
      await _save();
    } finally {
      if (mounted) setState(() => _editSaving = false);
    }
  }

  void _changeEditDistrict(CatalogueItem district) {
    _draft.setDistrict(district);
    final center = TripAnchor.forDistrict(district.name);
    if (center != null) {
      _draft.setStart(center);
      _draft.setDestination(center);
    }
    _draft.discoveryCenter = null;
    _draft.setSearch('');
    setState(() {
      _error = null;
      _liveSearchRevision++;
    });
  }

  Future<void> _save({bool startAfterSave = false}) async {
    if (_startingTrip) return;
    if (startAfterSave) setState(() => _startingTrip = true);
    final trip = await _draft.save();
    if (!mounted) return;

    if (trip == null) {
      if (_startingTrip) setState(() => _startingTrip = false);
      final failure = _draft.saveFailure;
      if (failure != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(_saveMessage(failure))));
      }
      return;
    }

    if (startAfterSave) {
      try {
        await widget.repository.start(trip.tripId, trip.rowVersion);
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => TripDetailScreen(
              tripId: trip.tripId,
              repository: widget.repository,
            ),
          ),
        );
        return;
      } on Object {
        if (!mounted) return;
        setState(() => _startingTrip = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Trip saved, but starting failed. Open My Trips and try Start Trip again.',
            ),
          ),
        );
      }
    }
    if (_savedEditor) {
      // Return to the caller (My Trips or Trip Details), which refreshes its data.
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Trip changes saved.')));
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => TripSavedScreen(
          trip: trip,
          repository: widget.repository,
          wasEdit: widget.editing != null,
          returnToMyTrips: widget.returnToMyTrips,
          startFailed: startAfterSave,
        ),
      ),
    );
  }

  String _saveMessage(ApiFailure failure) {
    if (failure.kind == ApiErrorKind.conflict) {
      return 'This trip changed elsewhere. Close the editor, reopen the trip and try again.';
    }
    if (failure.kind == ApiErrorKind.validation) {
      return 'The server rejected this plan. Check your dates and places.';
    }
    return failure.userMessage;
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: tripPlanningTheme(context),
      child: ListenableBuilder(
        listenable: _draft,
        builder: (context, _) {
          return PopScope(
            canPop:
                !_editSaving &&
                !_draft.saving &&
                !_startingTrip &&
                (_savedEditor ? _step == 5 : _step == 0),
            onPopInvokedWithResult: (didPop, result) {
              if (!didPop &&
                  !_editSaving &&
                  !_draft.saving &&
                  !_startingTrip &&
                  (_savedEditor ? _step == 1 : _step > 0))
                _back();
            },
            child: Scaffold(
              appBar: AppBar(
                leading: _step >= 1
                    ? BackButton(
                        onPressed: _draft.saving || _startingTrip || _editSaving
                            ? null
                            : _back,
                      )
                    : null,
                title: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SoloLogoBadge(),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        'SoloMate | Trip Planner',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              body: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      children: [
                        Expanded(child: _buildStep(context)),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: SoloDimensions.screenPadding,
                            ),
                            child: Text(
                              _error!,
                              style: const TextStyle(color: SoloPalette.danger),
                            ),
                          ),
                        _buildFooter(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFooter() {
    if (_savedEditor && _step == 5) {
      final busy = _editSaving || _draft.saving || _draft.estimating;
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: TripActionButton(
                label: 'Cancel',
                secondary: true,
                onPressed: busy ? null : _back,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              flex: 3,
              child: TripActionButton(
                label: '✓  Save Changes',
                isLoading: busy,
                onPressed:
                    busy ||
                        _draft.lookupsLoading ||
                        _draft.lookupsFailure != null
                    ? null
                    : _saveEditedTrip,
              ),
            ),
          ],
        ),
      );
    }
    if (_savedEditor && _step == 1) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: SizedBox(
          width: double.infinity,
          child: TripActionButton(
            label: 'Done (${_draft.stops.length} selected)',
            onPressed: _next,
          ),
        ),
      );
    }
    if (_step == 0) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TripActionButton(
              label: 'Plan Trip  →',
              onPressed:
                  _draft.catalogueLoading ||
                      _draft.lookupsLoading ||
                      _locating ||
                      _draft.districts.isEmpty
                  ? null
                  : _next,
            ),
            const SizedBox(height: 5),
            Text(
              _draft.stops.isEmpty
                  ? 'Explore nearby places first. Select a place or district to plan your trip.'
                  : '${_draft.stops.length} place(s) selected • Continue to trip details',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: Color(0xFF37574E)),
            ),
          ],
        ),
      );
    }
    if (_step == 1) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        child: SizedBox(
          width: double.infinity,
          child: TripActionButton(
            label: 'Add Selected Places (${_draft.stops.length})  →',
            onPressed: _draft.stops.isEmpty ? null : _next,
          ),
        ),
      );
    }
    if (_step == 2) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        child: SizedBox(
          width: double.infinity,
          child: TripActionButton(
            label: 'Create Trip Plan  →',
            onPressed: _draft.stops.isEmpty || _draft.estimating ? null : _next,
          ),
        ),
      );
    }
    if (_step == 3) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
        child: SizedBox(
          width: double.infinity,
          child: TripActionButton(
            label: 'Save Trip Plan  →',
            onPressed: _draft.canReview ? _next : null,
          ),
        ),
      );
    }
    final busy = _draft.saving || _startingTrip;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Row(
        children: [
          Expanded(
            child: TripActionButton(
              label: 'Save Trip',
              secondary: true,
              onPressed: !busy && _draft.canSave ? () => _save() : null,
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: TripActionButton(
              label: 'Share',
              secondary: true,
              onPressed: busy
                  ? null
                  : () => copyTripPlan(
                      context,
                      _draft.title,
                      _draft.district?.name ?? '',
                      _draft.startDate!,
                      _draft.endDate!,
                      _reviewDays(),
                    ),
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: TripActionButton(
              label: 'Start Trip',
              isLoading: busy,
              onPressed: !busy && _draft.canSave ? _confirmSaveAndStart : null,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSaveAndStart() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Save and start trip?'),
        content: const Text('Your trip will be saved and marked in progress.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Start Trip'),
          ),
        ],
      ),
    );
    if (yes == true && mounted && _draft.canSave)
      await _save(startAfterSave: true);
  }

  Widget _buildStep(BuildContext context) {
    if (_draft.lookupsLoading && _draft.districts.isEmpty) {
      return const SoloLoadingIndicator(message: 'Loading districts...');
    }

    if (_draft.lookupsFailure != null && _draft.districts.isEmpty) {
      return SoloErrorState(
        failure: _draft.lookupsFailure!,
        onRetry: _draft.loadLookups,
      );
    }

    if (_savedEditor && _step == 5) {
      return TripEditScreen(
        draft: _draft,
        repository: widget.repository,
        photoAsset: _discoveryPhoto,
        busy: _editSaving || _draft.saving || _draft.estimating,
        onDistrict: _changeEditDistrict,
        onView: (place) => _showPlace(context, place),
        onAdd: () {
          setState(() {
            _error = null;
            _step = 1;
          });
          _draft.loadCatalogue();
        },
      );
    }
    return switch (_step) {
      0 => _basics(context),
      1 => _places(context),
      2 => _order(context),
      3 => _route(context),
      _ => _review(context),
    };
  }

  // ---- Step 1 ---------------------------------------------------------------

  void _initializeDiscovery() {
    if (_discoveryInitialized) return;
    _discoveryInitialized = true;
    _pendingDistrict = _draft.district?.id;
    _pendingInterests = {..._draft.interestIds};
    _pendingRadius = _draft.district == null ? 10 : _draft.radiusKm;
    _pendingOrigin = _draft.start;
    _nearbyOrigin = _draft.start;
    _filtersApplied = _draft.district != null && _draft.catalogue.isNotEmpty;
    _gpsCenter = _draft.discoveryCenter;
  }

  bool get _filtersDirty =>
      _pendingDistrict != _draft.district?.id ||
      _pendingRadius != _draft.radiusKm ||
      _pendingOrigin != _draft.start ||
      _draft.discoveryCenter != null ||
      _pendingInterests.length != _draft.interestIds.length ||
      !_pendingInterests.every(_draft.interestIds.contains);

  Future<bool> _applyDiscoveryFilters() async {
    final district = _draft.districts
        .where((item) => item.id == _pendingDistrict)
        .firstOrNull;
    if (district == null) {
      setState(() => _error = 'Select a nearby attraction or choose a district to plan a trip.');
      return false;
    }
    if (_draft.stops.isNotEmpty && _draft.district?.id != district.id) {
      setState(() => _error = 'Remove selected places before changing the trip district.');
      return false;
    }
    final oldOrigin = _draft.start;
    final roundTrip = _draft.destination == oldOrigin;
    _draft.setDistrict(district);
    if (_pendingOrigin != oldOrigin) {
      _draft.setStart(_pendingOrigin);
      if (roundTrip && widget.editing == null) {
        _draft.setDestination(_pendingOrigin);
      }
    }
    _draft.interestIds
      ..clear()
      ..addAll(_pendingInterests);
    _draft.radiusKm = _pendingRadius;
    _draft.discoveryCenter =
        null; // Filter around the chosen public district centre.
    _searchController.clear();
    _draft.setSearch('');
    _draft.setShowAll(false);
    setState(() {
      _filtersApplied = true;
      _liveSearchRevision++;
      _error = null;
    });
    await _draft.loadCatalogue();
    return mounted;
  }

  // Preview filters are independent of the district required for saving a trip.
  Future<void> _applyFirstPageFilters() async {
    if (_pendingDistrict == null) {
      setState(() {
        _filtersApplied = false;
        _nearbyLimit = 4;
        _error = null;
      });
      if (!_nearbyReady && !_nearbyLoading) await _loadNearby();
      return;
    }
    await _applyDiscoveryFilters();
  }

  void _resetDiscovery() {
    setState(() {
      _pendingDistrict = null;
      _pendingOrigin = _nearbyOrigin;
      _pendingInterests.clear();
      _pendingRadius = 10;
      _interestSearch.clear();
      _nearbyLimit = 4;
      _filtersApplied = false;
      _error = null;
    });
    if (!_nearbyReady && !_nearbyLoading) _loadNearby();
  }

  Future<void> _chooseDiscoveryOrigin() async {
    final picked = await showModalBottomSheet<TripAnchor>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => Theme(
        data: tripPlanningTheme(context),
        child: SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Choose a public starting location',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              for (final anchor in TripAnchor.all)
                ListTile(
                  leading: Icon(
                    Icons.location_on_outlined,
                    color: tripGreen,
                  ),
                  title: Text(anchor.name),
                  trailing: anchor == _pendingOrigin
                      ? Icon(Icons.check, color: tripGreen)
                      : null,
                  onTap: () => Navigator.pop(sheet, anchor),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || picked == null) return;
    setState(() {
      _pendingOrigin = picked;
      _nearbyOrigin = picked;
      _gpsCenter = null;
      _locationNote = null;
      _filtersApplied = false;
    });
    await _loadNearby();
  }

  // Automatic preview uses device location only when permission is already
  // granted; the location button lets the traveler explicitly grant permission.
  Future<void> _startNearby() async {
    if (widget.editing != null) {
      await _loadNearby();
      return;
    }
    await _locate(requestPermission: false);
  }

  Future<void> _locate({required bool requestPermission}) async {
    if (_locating || !mounted) return;
    setState(() {
      _locating = true;
      _locationNote = null;
    });
    try {
      // Asks the standard way and offers Settings when blocked or off.
      await LocationAccessGuide.ensure(
        purpose: 'start your trip from where you are',
        interactive: requestPermission,
      );
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Location services are disabled.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        throw StateError('Location permission not granted.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!mounted) return;
      setState(() {
        _gpsCenter = (position.latitude, position.longitude);
        _nearbyOrigin = TripAnchor.nearest(
          position.latitude,
          position.longitude,
        );
        if (_pendingDistrict == null) _pendingOrigin = _nearbyOrigin;
        _filtersApplied = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _gpsCenter = null;
        _filtersApplied = false;
        _locationNote = 'Device location unavailable. These results are near ${_nearbyOrigin.name}, not your GPS location. Tap Location On to try again.';
      });
    } finally {
      if (mounted) setState(() => _locating = false);
    }
    if (mounted) await _loadNearby();
  }

  Future<void> _loadNearby() async {
    if (!mounted || _draft.districts.isEmpty) return;
    final revision = ++_nearbyRevision;
    final origin = _nearbyOrigin;
    final center = _gpsCenter;
    final districts = List<CatalogueItem>.of(_draft.districts);
    setState(() {
      _nearbyLoading = true;
      _nearbyError = null;
      _nearby = const [];
      _nearbyReady = false;
      _nearbyLimit = 4;
    });
    final found = <Attraction>[];
    var failures = 0;
    // Existing API requires a district. Small batches avoid flooding the local API.
    for (var i = 0; i < districts.length; i += 5) {
      final batch = await Future.wait(
        districts.skip(i).take(5).map((district) async {
          try {
            return await TripDraft.searchNear(
              repository: widget.repository,
              districtId: district.id,
              origin: origin,
              radiusKm: 50,
              center: center,
              allPages: true,
            );
          } on Object {
            failures++;
            return <Attraction>[];
          }
        }),
      );
      if (!mounted || revision != _nearbyRevision) return;
      for (final items in batch) {
        found.addAll(items);
      }
    }
    found.sort(
      (a, b) => (a.distanceKm ?? double.infinity).compareTo(
        b.distanceKm ?? double.infinity,
      ),
    );
    setState(() {
      _nearby = found;
      _nearbyReady = failures == 0;
      _nearbyLoading = false;
      if (failures > 0)
        _nearbyError = 'Some nearby places could not be loaded. Try again.';
    });
  }

  void _toggleLivePlace(Attraction place) {
    if (!mounted || _draft.district?.id != place.districtId) return;
    if (!_draft.isPicked(place) && _draft.stops.length >= 25) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Choose at most 25 places for Google routing.'),
        ),
      );
      return;
    }
    _draft.togglePlace(place);
    setState(() => _error = null);
  }

  void _toggleDiscoveryPlace(Attraction place) {
    if (_draft.isPicked(place)) {
      _draft.togglePlace(place);
      return;
    }
    if (_draft.stops.length >= 25) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Choose at most 25 places for Google routing.')));
      return;
    }
    if (!_filtersApplied) {
      final district = _draft.districts
          .where((d) => d.id == place.districtId)
          .firstOrNull;
      if (district == null) return;
      if (_draft.stops.isNotEmpty && _draft.district?.id != district.id) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Select places in one district per trip. Remove the other selected places first.',
            ),
          ),
        );
        return;
      }
      _draft.setDistrict(district);
      setState(() {
        _pendingDistrict = district.id;
        _pendingOrigin =
            TripAnchor.forDistrict(district.name) ?? _pendingOrigin;
      });
    }
    _draft.togglePlace(place);
  }

  IconData _interestIcon(String name) {
    final value = name.toLowerCase();
    if (value.contains('hik')) return Icons.hiking;
    if (value.contains('food')) return Icons.restaurant;
    if (value.contains('beach')) return Icons.waves;
    if (value.contains('wild')) return Icons.pets;
    if (value.contains('nature')) return Icons.eco_outlined;
    if (value.contains('culture') || value.contains('history'))
      return Icons.account_balance_outlined;
    if (value.contains('camp')) return Icons.terrain;
    if (value.contains('photo')) return Icons.camera_alt_outlined;
    if (value.contains('waterfall')) return Icons.water;
    return Icons.explore_outlined;
  }

  Widget _filterHeading(IconData icon, String title, {String? hint}) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 7),
    child: Row(
      children: [
        Icon(icon, color: tripGreen, size: 21),
        const SizedBox(width: 8),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                if (hint != null)
                  TextSpan(
                    text: ' $hint',
                    style: TextStyle(
                      color: hint == '(Required)'
                          ? const Color(0xFFC62828)
                          : const Color(0xFF50665D),
                      fontWeight: FontWeight.w500,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _discoveryHero() => SizedBox(
    height: 172,
    width: double.infinity,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/home/dest_ella.jpg',
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => ColoredBox(color: tripGreen),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xD9003029), Color(0x22003029)],
            ),
          ),
        ),
        const Positioned(
          left: 18,
          right: 12,
          top: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Discover\nPlaces Near You',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 29,
                  fontWeight: FontWeight.w900,
                  height: 1.02,
                ),
              ),
              SizedBox(height: 7),
              Text(
                'Find beautiful stops for your next trip.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _originCard() => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      child: Row(
        children: [
          const Icon(Icons.location_on, color: Color(0xFF389A36), size: 35),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _gpsCenter == null ? 'PLANNING LOCATION' : 'CURRENT LOCATION',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
                ),
                Text(
                  _gpsCenter == null
                      ? '${_pendingOrigin.name}, Sri Lanka'
                      : 'Device location',
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  _gpsCenter == null
                      ? 'Manual public location'
                      : 'Route starts from ${_pendingOrigin.name}',
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF52675E),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          FilledButton.icon(
            onPressed: _locating || _draft.catalogueLoading
                ? null
                : () => _locate(requestPermission: true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF218438),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              minimumSize: const Size(0, 36),
            ),
            icon: const Icon(Icons.near_me, size: 15),
            label: Text(
              _locating
                  ? 'Locating'
                  : _gpsCenter == null
                  ? 'Location On'
                  : 'Refresh',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _filterPanel() {
    final query = _interestSearch.text.trim().toLowerCase();
    final interests = _draft.interests.where(
      (i) => i.name.toLowerCase().contains(query),
    );
    return Container(
      decoration: BoxDecoration(
        color: SoloColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFC5E5D9)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: const Color(0xFFE6F6EF),
            child: InkWell(
              onTap: () => setState(() => _filtersExpanded = !_filtersExpanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(Icons.tune, color: tripGreen),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Filter Places',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Text(
                      _filtersExpanded ? 'Collapse' : 'Expand',
                      style: TextStyle(
                        color: tripGreen,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    Icon(
                      _filtersExpanded
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      color: tripGreen,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_filtersExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _filterHeading(
                    Icons.location_on,
                    'District',
                    hint: '(Optional for discovery)',
                  ),
                  DropdownButtonFormField<String>(
                    key: ValueKey('discovery_district_$_pendingDistrict'),
                    initialValue:
                        _draft.districts.any(
                          (item) => item.id == _pendingDistrict,
                        )
                        ? _pendingDistrict
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      hintText: 'All nearby districts',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    items: [
                      for (final item in ([
                        ..._draft.districts,
                      ]..sort((a, b) => a.name.compareTo(b.name))))
                        DropdownMenuItem(
                          value: item.id,
                          child: Text(item.name),
                        ),
                    ],
                    onChanged: (id) => setState(() {
                      _pendingDistrict = id;
                      _nearbyLimit = 4;
                      final selected = _draft.districts
                          .where((d) => d.id == id)
                          .firstOrNull;
                      if (selected != null) {
                        _pendingOrigin =
                            TripAnchor.forDistrict(selected.name) ??
                            _pendingOrigin;
                      }
                      _error = null;
                    }),
                  ),
                  if (_pendingDistrict != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Search & start from: ${_pendingOrigin.name}',
                        style: TextStyle(
                          fontSize: 12,
                          color: tripGreen,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  _filterHeading(
                    Icons.grid_view_rounded,
                    'Select Interests',
                    hint: '(Optional)',
                  ),
                  TextField(
                    controller: _interestSearch,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Search interests (Hiking, Food...)',
                      prefixIcon: Icon(Icons.search, size: 19),
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final interest in interests)
                        FilterChip(
                          label: Text(
                            interest.name,
                            style: TextStyle(
                              fontSize: 12,
                              color: _pendingInterests.contains(interest.id)
                                  ? Colors.white
                                  : const Color(0xFF142D28),
                            ),
                          ),
                          avatar: Icon(
                            _interestIcon(interest.name),
                            size: 15,
                            color: _pendingInterests.contains(interest.id)
                                ? Colors.white
                                : tripGreen,
                          ),
                          selected: _pendingInterests.contains(interest.id),
                          selectedColor: tripGreen,
                          checkmarkColor: Colors.white,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                          onSelected: (selected) => setState(() {
                            if (selected) {
                              _pendingInterests.add(interest.id);
                            } else {
                              _pendingInterests.remove(interest.id);
                            }
                            _nearbyLimit = 4;
                          }),
                        ),
                    ],
                  ),
                  if (interests.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('No matching interests.'),
                    ),
                  _filterHeading(Icons.radar, 'Distance', hint: '(Within)'),
                  Row(
                    children: [
                      for (final radius in [5.0, 10.0, 25.0, 50.0])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: ChoiceChip(
                              label: Center(
                                child: Text(
                                  '${radius.toInt()} km',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: _pendingRadius == radius
                                        ? Colors.white
                                        : const Color(0xFF142D28),
                                  ),
                                ),
                              ),
                              selected: _pendingRadius == radius,
                              selectedColor: tripGreen,
                              showCheckmark: false,
                              labelPadding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              onSelected: (_) => setState(() {
                                _pendingRadius = radius;
                                _nearbyLimit = 4;
                              }),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TripActionButton(
                          label: '↻ Reset',
                          secondary: true,
                          onPressed: _draft.catalogueLoading
                              ? null
                              : _resetDiscovery,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TripActionButton(
                          label: '✓ Apply Filter',
                          isLoading: _draft.catalogueLoading,
                          onPressed: _draft.catalogueLoading || _locating
                              ? null
                              : () async {
                                  await _applyFirstPageFilters();
                                },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _appliedFilters() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xFFEAF6E3),
      borderRadius: BorderRadius.circular(13),
    ),
    child: Wrap(
      spacing: 5,
      runSpacing: 3,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text(
          'Applied Filters:',
          style: TextStyle(
            color: Color(0xFF17632C),
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
        if (_draft.district != null)
          InputChip(
            label: Text(_draft.district!.name),
            onDeleted: _draft.catalogueLoading ? null : _resetDiscovery,
            visualDensity: VisualDensity.compact,
          ),
        for (final interest in _draft.interests.where(
          (i) => _draft.interestIds.contains(i.id),
        ))
          InputChip(
            label: Text(interest.name),
            visualDensity: VisualDensity.compact,
            onDeleted: _draft.catalogueLoading
                ? null
                : () {
                    setState(() => _pendingInterests.remove(interest.id));
                  },
          ),
        Chip(
          label: Text('${_draft.radiusKm.toInt()} km'),
          visualDensity: VisualDensity.compact,
        ),
      ],
    ),
  );

  String? _discoveryPhoto(Attraction place) {
    final name = place.name.toLowerCase();
    if (name.contains('nine arch'))
      return 'assets/images/home/trip_reference_nine_arch.jpg';
    if (name.contains('little adam'))
      return 'assets/images/home/trip_reference_little_adams.jpg';
    return null;
  }

  Widget _discoveryCard(BuildContext context, Attraction place) {
    final picked = _draft.isPicked(place);
    final photo = _discoveryPhoto(place);
    final categories = _draft.interests
        .where((i) => place.interestIds.contains(i.id))
        .map((i) => i.name)
        .join(' · ');
    final placeholder = ColoredBox(
      color: tripMint,
      child: Center(
        child: Icon(Icons.landscape_outlined, color: tripGreen, size: 30),
      ),
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (!_filtersApplied)
              SizedBox(
                width: 104,
                child: NearbyAttractionPhoto(
                  key: ValueKey(place.attractionId),
                  repository: widget.repository,
                  place: place,
                  asset: photo,
                ),
              )
            else
              ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: SizedBox(
                  width: 104,
                  height: 82,
                  child: photo == null
                      ? placeholder
                      : Image.asset(
                          photo,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => placeholder,
                        ),
                ),
              ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.1,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF102032),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    categories.isEmpty
                        ? (_draft.districts
                                  .where((d) => d.id == place.districtId)
                                  .firstOrNull
                                  ?.name ??
                              'Attraction')
                        : categories,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF50665D),
                    ),
                  ),
                  if (place.distanceKm != null)
                    Text(
                      '${place.distanceKm!.toStringAsFixed(1)} km away',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 5),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                OutlinedButton(
                  onPressed: () => _toggleDiscoveryPlace(place),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: tripGreen,
                    backgroundColor: picked ? tripMint : Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 32),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(
                    picked ? 'Added ✓' : 'Select +',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _showPlace(context, place),
                  style: TextButton.styleFrom(
                    foregroundColor: tripGreen,
                    minimumSize: const Size(0, 30),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text(
                    'View →',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _basics(BuildContext context) {
    _initializeDiscovery();
    if (!_nearbyStarted && _draft.districts.isNotEmpty) {
      _nearbyStarted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startNearby();
      });
    }
    final nearbyMatches = nearbyRecommendations(
      _nearby, interestIds: _pendingInterests, radiusKm: _pendingRadius,
    );
    final items = _filtersApplied
        ? _draft.visibleCatalogue
        : nearbyMatches.take(_nearbyLimit).toList();
    return ListView(
      padding: const EdgeInsets.only(bottom: 12),
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 48),
              child: _discoveryHero(),
            ),
            Positioned(left: 12, right: 12, bottom: 8, child: _originCard()),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _locationNote ??
                          (_gpsCenter == null
                              ? 'Nearby places are based on your selected public location.'
                              : 'Device location is used locally for discovery only.'),
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  TextButton(
                    onPressed: _locating || _draft.catalogueLoading
                        ? null
                        : _chooseDiscoveryOrigin,
                    child: const Text('Change location'),
                  ),
                ],
              ),
              _filterPanel(),
              const SizedBox(height: 9),
              if (_filtersApplied) _appliedFilters(),
              if (_filtersApplied && _filtersDirty)
                Padding(
                  padding: EdgeInsets.only(top: 7),
                  child: Text(
                    'Filters changed. Tap Apply Filter to refresh results.',
                    style: TextStyle(color: tripGreen, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                _filtersApplied ? 'Filtered Attractions' : 'Nearby Attractions',
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF004E46),
                ),
              ),
              Text(
                _filtersApplied
                    ? 'Matching places within ${_draft.radiusKm.toInt()} km of ${_draft.start.name}.'
                    : '${nearbyMatches.length} catalogue matches within ${_pendingRadius.toInt()} km of ${_gpsCenter == null ? _nearbyOrigin.name : 'your current location'}.',
                style: const TextStyle(fontSize: 13, color: Color(0xFF37574E)),
              ),
              const SizedBox(height: 3),
              const Text(
                'Distances are straight-line estimates.',
                style: TextStyle(fontSize: 11, color: Color(0xFF52675E)),
              ),
              const SizedBox(height: 10),
              if (_filtersApplied && _draft.district != null) ...[
                const SizedBox(height: 12),
                LivePlacesPanel(
                  key: ValueKey(_liveSearchRevision),
                  repository: widget.repository,
                  isSelected: _draft.isPicked,
                  onToggle: _toggleLivePlace,
                  district: _draft.district!,
                  origin: _draft.start,
                  radiusKm: _draft.radiusKm.clamp(1.0, 50.0).toDouble(),
                  interests: _draft.interests
                      .where((i) => _draft.interestIds.contains(i.id))
                      .toList(),
                ),
              ],
              if (_filtersApplied)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Selectable catalogue places',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              if ((!_filtersApplied &&
                      (_nearbyLoading || _locating || !_nearbyStarted)) ||
                  (_filtersApplied && _draft.catalogueLoading))
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_filtersApplied && _draft.catalogueFailure != null)
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    children: [
                      Text(_draft.catalogueFailure!.userMessage),
                      TextButton(
                        onPressed: () async {
                          await _applyDiscoveryFilters();
                        },
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                )
              else if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    _filtersApplied
                        ? 'No catalogue attractions match. Try a larger distance, a different public location or fewer interests.'
                        : 'No nearby catalogue places match your interests and distance. Try more interests or a larger radius.',
                  ),
                )
              else
                for (final place in items) _discoveryCard(context, place),
              if (!_filtersApplied && !_nearbyLoading && !_locating &&
                  nearbyMatches.length > _nearbyLimit)
                OutlinedButton(
                  onPressed: () => setState(() => _nearbyLimit += 4),
                  child: const Text('Show more nearby places'),
                ),
              if (!_filtersApplied && _nearbyError != null) ...[
                Text(_nearbyError!, style: const TextStyle(fontSize: 12)),
                TextButton(
                  onPressed: _loadNearby,
                  child: const Text('Retry nearby places'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<bool> _collectTripDetails() async {
    var name = _draft.title;
    DateTime? from = _draft.startDate;
    DateTime? to = _draft.endDate;
    var finish = _draft.destination;
    String? error;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => Theme(
        data: tripPlanningTheme(context),
        child: StatefulBuilder(
          builder: (context, update) => AlertDialog(
            title: const Text('Trip details'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Starting from ${_draft.start.name}'),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('trip_title'),
                    initialValue: name,
                    onChanged: (value) => name = value,
                    maxLength: 140,
                    decoration: const InputDecoration(
                      labelText: 'Trip name',
                      hintText: 'Weekend adventure',
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('trip_dates'),
                    icon: const Icon(Icons.date_range),
                    label: Text(
                      from == null || to == null
                          ? 'Choose travel dates'
                          : '${formatDay(from!)} – ${formatDay(to!)}',
                    ),
                    onPressed: () async {
                      final now = DateTime.now();
                      final today = DateTime(now.year, now.month, now.day);
                      final last = today.add(const Duration(days: 365));
                      final initial =
                          from != null &&
                              to != null &&
                              !from!.isBefore(today) &&
                              !to!.isAfter(last)
                          ? DateTimeRange(start: from!, end: to!)
                          : null;
                      final range = await showDateRangePicker(
                        context: context,
                        firstDate: today,
                        lastDate: last,
                        initialDateRange: initial,
                        helpText: 'Choose travel dates',
                      );
                      if (!context.mounted || range == null) return;
                      update(() {
                        from = range.start;
                        to = range.end;
                        error = null;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<TripAnchor>(
                    initialValue: finish,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Finish at'),
                    items: [
                      for (final anchor in TripAnchor.all)
                        DropdownMenuItem(
                          value: anchor,
                          child: Text(anchor.name),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) update(() => finish = value);
                    },
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Daily planning: 08:00–18:00. Overnight routing is not yet available.',
                    style: TextStyle(fontSize: 12),
                  ),
                  if (error != null)
                    Text(error!, style: const TextStyle(color: Colors.red)),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (name.trim().length < 3) {
                    update(() => error = 'Enter a trip name (3+ characters).');
                    return;
                  }
                  if (from == null || to == null) {
                    update(() => error = 'Choose travel dates.');
                    return;
                  }
                  final days = to!.difference(from!).inDays + 1;
                  if (days < 1 || days > TripDraft.maxDays) {
                    update(
                      () => error =
                          'Choose 1–${TripDraft.maxDays} calendar days.',
                    );
                    return;
                  }
                  Navigator.pop(dialog, true);
                },
                child: const Text('Continue'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || accepted != true) return false;
    _draft.setTitle(name.trim());
    _draft.setDates(from!, to!);
    _draft.setDestination(finish);
    return true;
  }

  // ---- Step 2 ---------------------------------------------------------------

  Widget _places(BuildContext context) {
    final draft = _draft;
    final district = draft.district;
    final interests = draft.showAllInterests
        ? <CatalogueItem>[]
        : draft.interests
              .where((i) => draft.interestIds.contains(i.id))
              .toList();
    final items = draft.visibleCatalogue.toList()
      ..sort(
        (a, b) => (a.distanceKm ?? double.infinity).compareTo(
          b.distanceKm ?? double.infinity,
        ),
      );
    final liveRadius = draft.radiusKm.clamp(1.0, 50.0).toDouble();
    return ListView(
      padding: const EdgeInsets.only(bottom: 10),
      children: [
        _choosePlacesHero(),
        Transform.translate(
          offset: const Offset(0, -12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 8, 9),
                child: Row(
                  children: [
                    Icon(Icons.location_on, color: tripGreen, size: 24),
                    const SizedBox(width: 5),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'District',
                            style: TextStyle(fontSize: 11),
                          ),
                          Text(
                            district?.name ?? 'Not selected',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                            maxLines: 2,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(
                      height: 35,
                      child: VerticalDivider(width: 12),
                    ),
                    Icon(
                      Icons.grid_view_rounded,
                      color: tripGreen,
                      size: 20,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Interests',
                            style: TextStyle(fontSize: 11),
                          ),
                          Text(
                            interests.isEmpty
                                ? 'All interests'
                                : interests.map((i) => i.name).join(', '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    OutlinedButton(
                      onPressed: _back,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: tripGreen,
                        padding: const EdgeInsets.symmetric(horizontal: 9),
                        minimumSize: const Size(0, 36),
                      ),
                      child: const Text('Edit'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (district != null)
                LivePlacesPanel(
                  key: ValueKey((
                    district.id,
                    draft.start.latitude,
                    draft.start.longitude,
                    liveRadius,
                    interests.map((i) => i.id).join(','),
                    draft.search.trim(),
                  )),
                  repository: widget.repository,
                  isSelected: draft.isPicked,
                  onToggle: _toggleLivePlace,
                  district: district,
                  origin: draft.start,
                  radiusKm: liveRadius,
                  interests: interests,
                  search: draft.search,
                  referenceLayout: true,
                  onRadiusChanged: draft.setRadius,
                ),
              if (draft.catalogueLoading)
                const SoloLoadingIndicator(
                  message: 'Finding local catalogue places...',
                )
              else if (draft.catalogueFailure != null)
                TextButton(
                  onPressed: draft.loadCatalogue,
                  child: const Text('Retry local catalogue'),
                )
              else if (items.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Local catalogue',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: tripGreen,
                  ),
                ),
                const SizedBox(height: 7),
                for (final place in items) _placeCard(context, place),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _choosePlacesHero() => SizedBox(
    height: 160,
    width: double.infinity,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/home/dest_ella.jpg',
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => ColoredBox(color: tripGreen),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xE6003029), Color(0x22003029)],
            ),
          ),
        ),
        const Positioned(
          left: 15,
          right: 12,
          top: 21,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Choose Places\nfor Your Trip',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  height: 1.04,
                ),
              ),
              SizedBox(height: 7),
              Text(
                'Select the attractions you want to\nadd to your trip plan.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _placeCard(BuildContext context, Attraction place) {
    final picked = _draft.isPicked(place);
    final photo = _discoveryPhoto(place);
    final categories = _draft.interests
        .where((i) => place.interestIds.contains(i.id))
        .map((i) => i.name)
        .join(' · ');
    final placeholder = ColoredBox(
      color: tripMint,
      child: Center(
        child: Icon(Icons.landscape_outlined, color: tripGreen, size: 30),
      ),
    );
    return TripSelectionCard(
      title: place.name,
      location: _draft.district?.name ?? '',
      category: categories.isEmpty ? null : categories,
      description: place.description,
      distanceKm: place.distanceKm,
      selected: picked,
      onSelected: () => _toggleLivePlace(place),
      onView: () => _showPlace(context, place),
      photo: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: double.infinity,
          height: 98,
          child: photo == null
              ? placeholder
              : Image.asset(
                  photo,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => placeholder,
                ),
        ),
      ),
    );
  }

  Future<void> _showPlace(BuildContext context, Attraction place) async {
    final scope = context
        .dependOnInheritedWidgetOfExactType<SoloServicesScope>();
    final localLens = scope == null || place.googlePlaceId != null
        ? null
        : LocalLensApiRepository(scope.services.protectedApi);
    final district = _draft.districts
        .where((d) => d.id == place.districtId)
        .firstOrNull;
    final categories = _draft.interests
        .where((i) => place.interestIds.contains(i.id))
        .map((i) => i.name)
        .join(' · ');
    final selected = _draft.isPicked(place);
    final add = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PlaceDetailScreen(
          repository: widget.repository,
          place: place,
          district: district?.name ?? _draft.district?.name ?? 'Sri Lanka',
          origin: _draft.start,
          selected: selected,
          category: categories.isEmpty ? null : categories,
          asset: _discoveryPhoto(place),
          canSelect: place.googlePlaceId == null || MapsConfig.hasGoogleKey,
          extra: localLens == null
              ? null
              : PlaceLocalLensSection(
                  repository: localLens,
                  attractionId: place.attractionId,
                ),
        ),
      ),
    );
    if (!mounted || add != true || _draft.isPicked(place)) return;
    if (_step == 0) {
      _toggleDiscoveryPlace(place);
    } else {
      _toggleLivePlace(place);
    }
  }

  // ---- Selected places review ---------------------------------------------
  Widget _order(BuildContext context) => TripSelectedPlacesScreen(
    draft: _draft,
    repository: widget.repository,
    photoAsset: _discoveryPhoto,
    onView: (place) => _showPlace(context, place),
    onAddMore: () => setState(() {
      _error = null;
      _step = 1;
    }),
    onEdit: () => setState(() {
      _error = null;
      _discoveryInitialized = false;
      _step = 0;
    }),
  );

  // ---- Step 4 ---------------------------------------------------------------

  Widget _route(BuildContext context) => TripItineraryPreview(
    draft: _draft,
    repository: widget.repository,
    photoAsset: _discoveryPhoto,
    onView: (place) => _showPlace(context, place),
    onEdit: () => setState(() {
      _error = null;
      _step = 2;
    }),
    onEditDates: () async {
      if (await _collectTripDetails() && mounted) await _draft.calculate();
    },
    map: (estimate) => _routeMap(context, estimate),
    conflict: (estimate) => _conflictCard(context, estimate),
    notice: (message) => _notice(context, message),
  );

  List<MapStop> _mapStops([RouteEstimate? estimate]) {
    final start = _draft.start;
    final end = _draft.destination;
    final same =
        start.latitude == end.latitude && start.longitude == end.longitude;
    final dayById = <String, int>{
      if (estimate != null)
        for (final day in estimate.days)
          for (final stop in day.stops) stop.attractionId: day.dayNumber,
    };
    return [
      MapStop(
        label: same ? '${start.name} (start & finish)' : 'Start: ${start.name}',
        latitude: start.latitude,
        longitude: start.longitude,
        markerText: same ? 'S/F' : 'S',
      ),
      for (var i = 0; i < _draft.stops.length; i++)
        if (_draft.stops[i].attraction.latitude != null &&
            _draft.stops[i].attraction.longitude != null)
          MapStop(
            label: _draft.stops[i].attraction.name,
            latitude: _draft.stops[i].attraction.latitude!,
            longitude: _draft.stops[i].attraction.longitude!,
            day: dayById[_draft.stops[i].attraction.attractionId] ?? 1,
            markerText: '${i + 1}',
          ),
      if (!same)
        MapStop(
          label: 'Finish: ${end.name}',
          latitude: end.latitude,
          longitude: end.longitude,
          markerText: 'F',
        ),
    ];
  }

  Widget _routeMap(BuildContext context, RouteEstimate estimate) {
    if (_draft.hasLiveStops && !MapsConfig.hasGoogleKey) {
      return const Text(
        'Google Maps is required to display live Google places.',
      );
    }
    final stops = _mapStops(estimate);
    final validRoute =
        estimate.isAvailable &&
        TripMap.routeOf(estimate.encodedPolyline) != null;
    final geometry = validRoute ? estimate.encodedPolyline : null;
    final summary = validRoute
        ? '${formatDistance(estimate.distanceMeters)} · ${formatDuration(estimate.durationSeconds)}'
        : 'Selected stops only';
    void openFullMap() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TripMapScreen(
          title: 'Trip Plan – Map View',
          stops: stops,
          encodedPolyline: geometry,
          summary: summary,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => _routeMapController.move(
                _draft.start.latitude,
                _draft.start.longitude,
              ),
              icon: const Icon(Icons.my_location, size: 17),
              label: const Text('Start'),
              style: OutlinedButton.styleFrom(foregroundColor: tripGreen),
            ),
            const Spacer(),
            OutlinedButton.icon(
              key: const Key('wizard_open_map'),
              icon: const Icon(Icons.fullscreen, size: 19),
              label: const Text('Full map'),
              onPressed: openFullMap,
              style: OutlinedButton.styleFrom(foregroundColor: tripGreen),
            ),
          ],
        ),
        const SizedBox(height: 5),
        TripMap(
          stops: stops,
          encodedPolyline: geometry,
          height: 244,
          interactive: true,
          controller: _routeMapController,
          terrain: true,
        ),
        if (!validRoute)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Road geometry unavailable; showing stops only.'),
          ),
      ],
    );
  }

  /// The route exists but the visits cannot be scheduled. Says why in plain
  /// words and offers the one action that helps.
  Widget _conflictCard(BuildContext context, RouteEstimate estimate) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      key: const Key('trip_conflict_card'),
      margin: const EdgeInsets.only(bottom: SoloSpacing.md),
      padding: const EdgeInsets.all(SoloSpacing.md),
      decoration: BoxDecoration(
        color: SoloPalette.warningSurface,
        borderRadius: BorderRadius.circular(SoloRadius.md),
        border: Border.all(color: SoloPalette.warning.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.schedule, color: SoloPalette.warning),
              const SizedBox(width: SoloSpacing.sm),
              Expanded(
                child: Text(
                  'Adjust your itinerary',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: SoloPalette.warning,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: SoloSpacing.sm),
          Text(
            'Driving: ${formatDuration(estimate.durationSeconds)}. '
            'Visits: ${formatDuration(_draft.stops.fold<int>(0, (sum, stop) => sum + stop.visitMinutes * 60))}. '
            'The approved day runs from 08:00 to 18:00, including breaks. '
            'Overnight routing is not available yet. Change your start/finish, '
            'reduce visit times or select fewer places.',
            style: textTheme.bodyMedium?.copyWith(
              color: const Color(0xFF62420B),
            ),
          ),
          const SizedBox(height: SoloSpacing.md),
          TripActionButton(
            key: const Key('trip_conflict_change_places'),
            label: 'Choose different places',
            onPressed: () => setState(() => _step = 1),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => setState(() {
              _discoveryInitialized = false;
              _step = 0;
            }),
            icon: const Icon(Icons.edit_location_alt_outlined),
            label: const Text('Change start / finish or dates'),
          ),
          OutlinedButton.icon(
            onPressed: () => setState(() => _step = 2),
            icon: const Icon(Icons.schedule),
            label: const Text('Adjust visit times'),
          ),
        ],
      ),
    );
  }

  Widget _notice(BuildContext context, String message) {
    return Container(
      margin: const EdgeInsets.only(bottom: SoloSpacing.sm),
      padding: const EdgeInsets.all(SoloSpacing.sm),
      decoration: BoxDecoration(
        color: SoloPalette.warningSurface,
        borderRadius: BorderRadius.circular(SoloRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18, color: SoloPalette.warning),
          const SizedBox(width: SoloSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: SoloPalette.warning),
            ),
          ),
        ],
      ),
    );
  }

  // ---- Step 5 ---------------------------------------------------------------

  List<TripDay> _reviewDays() => [
    for (final day in _draft.estimate?.days ?? const <ProposedDay>[])
      TripDay(
        dayNumber: day.dayNumber,
        localDate: day.localDate,
        stops: [
          for (final stop in day.stops)
            TripStop(
              tripStopId: stop.attractionId,
              attractionId: stop.attractionId,
              attractionName: stop.attractionName,
              sortOrder: stop.sortOrder,
              visitMinutes: stop.visitMinutes,
              arrival: stop.arrival,
              departure: stop.departure,
            ),
        ],
      ),
  ];

  Widget _review(BuildContext context) => TripPlanDetailsView(
    repository: widget.repository,
    title: _draft.title,
    district: _draft.district?.name ?? '',
    startDate: _draft.startDate!,
    endDate: _draft.endDate!,
    days: _reviewDays(),
    places: {
      for (final stop in _draft.stops)
        stop.attraction.attractionId: stop.attraction,
    },
    route: _draft.estimate,
    onView: (place) => _showPlace(context, place),
    onEdit: _draft.saving || _startingTrip
        ? null
        : () => setState(() {
            _error = null;
            _step = 2;
          }),
    warning: (_draft.estimate?.days.length ?? 0) > 1
        ? 'Plans with stops on more than one day cannot be saved until overnight scheduling is supported.'
        : 'Saving creates a plan, not a booking.',
    extraSummary: _draft.estimate == null
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${_draft.start.name} → ${_draft.destination.name}'),
              _routeMap(context, _draft.estimate!),
              for (final warning in _draft.estimate!.warnings)
                Padding(
                  padding: const EdgeInsets.all(5),
                  child: Text(warning, style: const TextStyle(fontSize: 12)),
                ),
            ],
          ),
  );
}
