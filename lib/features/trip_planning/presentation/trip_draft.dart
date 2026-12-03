import 'package:flutter/foundation.dart';

import '../../../core/errors/api_failure.dart';
import '../../../shared/state/loadable.dart';
import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';

/// State for one planning session (TP-01 to TP-10), or an edit of a saved trip
/// (TP-13). The server remains the authority: nothing here claims success until
/// a response confirms it.
final class TripDraft extends ChangeNotifier {
  TripDraft(this.repository, {this.editing});

  final TripPlanningApiRepository repository;

  /// The saved trip being edited, or null when planning a new one.
  final TripDetails? editing;

  static const maxDays = 7;

  // Lookups
  List<CatalogueItem> districts = const [];
  List<CatalogueItem> interests = const [];
  bool lookupsLoading = false;
  ApiFailure? lookupsFailure;

  // Step 1: basics
  String title = '';
  CatalogueItem? district;
  final Set<String> interestIds = {};
  DateTime? startDate;
  DateTime? endDate;
  TripAnchor start = TripAnchor.all.first;
  TripAnchor destination = TripAnchor.all.first;

  // Step 2: places
  List<Attraction> catalogue = const [];
  bool catalogueLoading = false;
  ApiFailure? catalogueFailure;
  String search = '';
  bool showAllInterests = false;

  // Step 3: picked stops, in the traveler's order
  final List<DraftStop> stops = [];

  // Step 4: route
  RouteEstimate? estimate;
  bool estimating = false;
  ApiFailure? estimateFailure;

  // Step 5: save
  bool saving = false;
  ApiFailure? saveFailure;

  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> loadLookups() async {
    lookupsLoading = true;
    lookupsFailure = null;
    _notify();

    try {
      final results = await Future.wait([
        repository.districts(),
        repository.interests(),
      ]);
      districts = results[0];
      interests = results[1];

      final trip = editing;
      if (trip != null && district == null) {
        _prefill(trip);
      }
    } on Object catch (error) {
      lookupsFailure = failureOf(error);
    }

    lookupsLoading = false;
    _notify();
  }

  void _prefill(TripDetails trip) {
    title = trip.title;
    district = districts.cast<CatalogueItem?>().firstWhere(
      (item) => item?.id == trip.districtId,
      orElse: () => CatalogueItem(id: trip.districtId, name: trip.districtName),
    );
    interestIds
      ..clear()
      ..addAll(trip.interestIds);
    startDate = trip.startDate;
    endDate = trip.endDate;
    start = TripAnchor.nearest(trip.startLatitude, trip.startLongitude);
    destination = TripAnchor.nearest(
      trip.destinationLatitude,
      trip.destinationLongitude,
    );

    stops
      ..clear()
      ..addAll([
        for (final day in trip.days)
          for (final stop in day.stops)
            DraftStop(
              Attraction(
                attractionId: stop.attractionId,
                districtId: trip.districtId,
                name: stop.attractionName,
              ),
              visitMinutes: stop.visitMinutes,
            ),
      ]);
  }

  // ---- Step 1 -------------------------------------------------------------

  void setTitle(String value) {
    title = value;
    _notify();
  }

  void setDistrict(CatalogueItem? value) {
    if (value?.id != district?.id) {
      // A different district invalidates the picked places and any estimate.
      stops.clear();
      catalogue = const [];
      estimate = null;
    }
    district = value;
    _notify();
  }

  void toggleInterest(String id) {
    if (!interestIds.add(id)) interestIds.remove(id);
    _notify();
  }

  void setDates(DateTime from, DateTime to) {
    startDate = DateTime(from.year, from.month, from.day);
    endDate = DateTime(to.year, to.month, to.day);
    estimate = null;
    _notify();
  }

  void setStart(TripAnchor value) {
    start = value;
    estimate = null;
    _notify();
  }

  void setDestination(TripAnchor value) {
    destination = value;
    estimate = null;
    _notify();
  }

  /// The planner's single interest filter: null means every interest.
  void setInterest(String? id) {
    interestIds.clear();
    if (id != null) interestIds.add(id);
    showAllInterests = false;
    _notify();
  }

  /// Sets the trip by first day and number of days (1 to [maxDays]).
  void setTripLength(DateTime from, int days) {
    final length = days.clamp(1, maxDays);
    final first = DateTime(from.year, from.month, from.day);
    setDates(first, first.add(Duration(days: length - 1)));
  }

  /// Captures what the Edit Trip screen can change, so Cancel can undo it.
  DraftSnapshot snapshot() => DraftSnapshot(
    title: title,
    startDate: startDate,
    endDate: endDate,
    destination: destination,
    stops: [
      for (final stop in stops)
        DraftStop(stop.attraction, visitMinutes: stop.visitMinutes),
    ],
    estimate: estimate,
  );

  void restore(DraftSnapshot value) {
    title = value.title;
    startDate = value.startDate;
    endDate = value.endDate;
    destination = value.destination;
    stops
      ..clear()
      ..addAll(value.stops);
    estimate = value.estimate;
    _notify();
  }

  int get tripDays => startDate == null || endDate == null
      ? 0
      : endDate!.difference(startDate!).inDays + 1;

  /// Why the first step cannot continue, or null when it can.
  String? get basicsError {
    if (title.trim().length < 3) {
      return 'Give your trip a name (3+ characters).';
    }
    if (district == null) return 'Choose a district.';
    if (startDate == null || endDate == null) {
      return 'Choose your travel dates.';
    }
    if (tripDays < 1 || tripDays > maxDays) {
      return 'A trip can last 1 to $maxDays days.';
    }
    return null;
  }

  // ---- Step 2 -------------------------------------------------------------

  Future<void> loadCatalogue() async {
    final current = district;
    if (current == null) return;

    catalogueLoading = true;
    catalogueFailure = null;
    _notify();

    try {
      catalogue = await repository.searchAttractions(
        districtId: current.id,
        origin: start,
        search: search,
      );
    } on Object catch (error) {
      catalogueFailure = failureOf(error);
    }

    catalogueLoading = false;
    _notify();
  }

  void setSearch(String value) {
    search = value;
  }

  void setShowAll(bool value) {
    showAllInterests = value;
    _notify();
  }

  /// Places shown in step 2, narrowed by the chosen interests unless the
  /// traveler asked to see everything.
  List<Attraction> get visibleCatalogue {
    if (interestIds.isEmpty || showAllInterests) return catalogue;

    return catalogue
        .where((item) => item.interestIds.any(interestIds.contains))
        .toList(growable: false);
  }

  bool isPicked(Attraction attraction) => stops.any(
    (stop) => stop.attraction.attractionId == attraction.attractionId,
  );

  void togglePlace(Attraction attraction) {
    final index = stops.indexWhere(
      (stop) => stop.attraction.attractionId == attraction.attractionId,
    );

    if (index >= 0) {
      stops.removeAt(index);
    } else {
      stops.add(DraftStop(attraction));
    }
    estimate = null;
    _notify();
  }

  // ---- Step 3 -------------------------------------------------------------

  void removeStop(int index) {
    stops.removeAt(index);
    estimate = null;
    _notify();
  }

  void moveStop(int from, int to) {
    // ReorderableListView.onReorderItem already compensates for the removed item.
    stops.insert(to, stops.removeAt(from));
    estimate = null;
    _notify();
  }

  void adjustMinutes(int index, int delta) {
    final stop = stops[index];
    stop.visitMinutes = (stop.visitMinutes + delta).clamp(15, 480);
    estimate = null;
    _notify();
  }

  String? get stopsError =>
      stops.isEmpty ? 'Pick at least one place to visit.' : null;

  // ---- Step 4 -------------------------------------------------------------

  Future<void> calculate() async {
    final from = startDate;
    final to = endDate;
    final current = district;
    if (from == null || to == null || current == null || stops.isEmpty) return;

    estimating = true;
    estimateFailure = null;
    estimate = null;
    _notify();

    try {
      estimate = await repository.estimate(
        districtId: current.id,
        start: start,
        destination: destination,
        startDate: from,
        endDate: to,
        stops: stops,
      );
    } on Object catch (error) {
      estimateFailure = failureOf(error);
    }

    estimating = false;
    _notify();
  }

  /// A plan can be saved only from a fully available route (no partial result).
  bool get canSave {
    final result = estimate;
    return result != null && result.isAvailable && result.days.isNotEmpty;
  }

  // ---- Step 5 -------------------------------------------------------------

  Future<TripDetails?> save() async {
    final result = estimate;
    final from = startDate;
    final to = endDate;
    final current = district;
    if (!canSave ||
        result == null ||
        from == null ||
        to == null ||
        current == null) {
      return null;
    }

    saving = true;
    saveFailure = null;
    _notify();

    final plan = TripSavePlan(
      title: title.trim(),
      districtId: current.id,
      start: start,
      destination: destination,
      startDate: from,
      endDate: to,
      days: result.days,
      interestIds: interestIds.toList(growable: false),
    );

    TripDetails? saved;

    try {
      final trip = editing;
      if (trip == null) {
        saved = await repository.create(plan);
      } else {
        await repository.update(trip.tripId, plan, trip.rowVersion);
        saved = await repository.trip(trip.tripId);
      }
    } on Object catch (error) {
      saveFailure = failureOf(error);
    }

    saving = false;
    _notify();
    return saved;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// What [TripDraft.snapshot] keeps.
final class DraftSnapshot {
  const DraftSnapshot({
    required this.title,
    required this.startDate,
    required this.endDate,
    required this.destination,
    required this.stops,
    required this.estimate,
  });

  final String title;
  final DateTime? startDate;
  final DateTime? endDate;
  final TripAnchor destination;
  final List<DraftStop> stops;
  final RouteEstimate? estimate;
}
