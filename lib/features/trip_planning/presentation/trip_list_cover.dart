import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../core/errors/api_failure.dart';

import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'place_detail_screen.dart';
import 'trip_ui.dart';

/// The first stop in itinerary order, not the first stop in an arbitrary
/// API response. Empty days are ignored; the saved itinerary is not mutated.
TripStop? firstTripListCoverStop(List<TripDay> days) {
  final orderedDays = [...days]
    ..sort((a, b) => a.dayNumber.compareTo(b.dayNumber));
  for (final day in orderedDays) {
    if (day.stops.isEmpty) continue;
    final orderedStops = [...day.stops]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return orderedStops.first;
  }
  return null;
}

final class _CoverPhoto {
  const _CoverPhoto(this.url, this.name, this.credits);
  final String url;
  final String name;
  final List<Map<String, Object?>> credits;
}

/// Loads photos only for mounted cards using the existing authenticated API.
/// No photo references, images or private coordinates are saved to the DB.
final class TripListCover extends StatefulWidget {
  const TripListCover({
    super.key,
    required this.trip,
    required this.repository,
    required this.label,
    required this.statusIcon,
  });

  final TripListItem trip;
  final TripPlanningApiRepository repository;
  final String label;
  final IconData statusIcon;

  @override
  State<TripListCover> createState() => _TripListCoverState();
}

final class _TripListCoverState extends State<TripListCover> {
  late Future<_CoverPhoto?> _photo;

  @override
  void initState() {
    super.initState();
    _photo = _load();
  }

  @override
  void didUpdateWidget(covariant TripListCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository ||
        oldWidget.trip.tripId != widget.trip.tripId ||
        oldWidget.trip.updatedAtUtc != widget.trip.updatedAtUtc ||
        oldWidget.trip.totalStops != widget.trip.totalStops) {
      _photo = _load();
    }
  }

  Future<_CoverPhoto?> _load() async {
    // Capture inputs before awaiting, in case the parent changes the card.
    final repository = widget.repository;
    final tripId = widget.trip.tripId;
    final details = await repository.trip(tripId);
    final days = [...details.days]
      ..sort((a, b) => a.dayNumber.compareTo(b.dayNumber));
    final stops = <TripStop>[
      for (final day in days)
        ...([...day.stops]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder))),
    ];
    // Try a small, bounded set of distinct saved places, in itinerary order.
    final seen = <String>{};
    for (final stop in stops) {
      if (!seen.add(stop.attractionId)) continue;
      if (seen.length > 3) break;
      try {
        final photo = await _loadStop(repository, stop);
        if (photo != null) return photo;
      } on ApiFailure catch (failure) {
        final payload = failure.payload;
        final raw = payload is Map ? payload['photoCode'] : null;
        final code = raw is String && RegExp(r'^[A-Z_]{1,40}$').hasMatch(raw)
            ? raw : 'NONE';
        debugPrint('SoloMate trip cover: ${failure.kind.name} '
            'HTTP ${failure.statusCode ?? 0} $code');
        // Do not amplify auth, billing, quota, transport or server failures.
        if (failure.kind != ApiErrorKind.notFound) rethrow;
      }
    }
    debugPrint('SoloMate trip cover: NO_AVAILABLE_PHOTO');
    return null;
  }

  Future<_CoverPhoto?> _loadStop(
    TripPlanningApiRepository repository, TripStop stop,
  ) async {
    final place = stop.attraction;
    final name = place?.photoName;
    if (name != null && name.isNotEmpty && place != null) {
      try {
        final photo = await repository.discoverPhoto(name);
        final uri = photo == null ? null : Uri.tryParse(photo);
        if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
          return _CoverPhoto(uri.toString(), place.name,
            [...place.photoAuthors, ...place.providerAttributions]);
        }
      } on ApiFailure catch (failure) {
        // Stale references can be rejected or missing. Resolve fresh details
        // via the existing saved-attraction endpoint in those cases only.
        if (failure.kind != ApiErrorKind.notFound &&
            failure.kind != ApiErrorKind.validation) rethrow;
      }
    }
    // The backend resolves saved Google IDs and curated attractions, with
    // current photo metadata and attribution. No reference is persisted.
    final data = await repository.cataloguePhoto(stop.attractionId);
    final raw = data['photoUri'];
    final uri = raw is String ? Uri.tryParse(raw) : null;
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    final credits = <Map<String, Object?>>[];
    for (final key in ['authors', 'attributions']) {
      final rows = data[key];
      if (rows is List) {
        credits.addAll(rows.whereType<Map>().map(
          (row) => Map<String, Object?>.from(row),
        ));
      }
    }
    return _CoverPhoto(uri.toString(), place?.name ?? stop.attractionName, credits);
  }

  Widget _retryPhoto() => ColoredBox(
    color: tripMint,
    child: Center(child: TextButton.icon(
      onPressed: () => setState(() => _photo = _load()),
      icon: const Icon(Icons.refresh, size: 15),
      label: const AppText('Retry photo', style: TextStyle(fontSize: 11)),
      style: TextButton.styleFrom(foregroundColor: tripGreen,
        padding: const EdgeInsets.symmetric(horizontal: 4)),
    )),
  );

  Widget _placeholder({bool loading = false}) => ColoredBox(
    color: tripMint,
    child: Center(
      child: loading
          ? const SizedBox(width: 22, height: 22,
              child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.landscape_outlined, color: tripGreen, size: 32),
    ),
  );

  Widget _badge() => Positioned(
    left: 6, top: 7, right: 4,
    child: Align(
      alignment: Alignment.topLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF0FBE8),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(widget.statusIcon, size: 13,
            color: widget.label == 'Upcoming'
                ? const Color(0xFFEAA321)
                : widget.label == 'Cancelled'
                    ? Colors.red : const Color(0xFF197B32)),
          const SizedBox(width: 3),
          Flexible(child: Text(widget.label, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800,
              color: Color(0xFF15562C)))),
        ]),
      ),
    ),
  );

  Widget _frame(Widget child, double height) => ClipRRect(
    borderRadius: BorderRadius.circular(15),
    child: SizedBox(height: height, width: double.infinity,
      child: Stack(fit: StackFit.expand, children: [child, _badge()])),
  );

  Widget _credit(BuildContext context, Map<String, Object?> row) {
    final name = row['provider'] ?? row['displayName'];
    if (name is! String || name.trim().isEmpty) return const SizedBox.shrink();
    final link = row['providerUri'] ?? row['uri'];
    final uri = link is String ? Uri.tryParse(link) : null;
    final valid = uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
    final text = Text(name, style: TextStyle(fontSize: 10,
      decoration: valid ? TextDecoration.underline : null));
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
        ? InkWell(onTap: () => openTripLink(context, uri), child: text)
        : text;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_CoverPhoto?>(
    future: _photo,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return _frame(_placeholder(loading: true), 146);
      }
      final photo = snapshot.data;
      if (photo == null || snapshot.hasError) {
        if (snapshot.hasError) {
          debugPrint('SoloMate trip cover: ${snapshot.error.runtimeType}');
        }
        return _frame(_retryPhoto(), 146);
      }
      // Keep the original column width and status badge. Allocate space under
      // the image for all author/provider credits rather than hiding them.
      return Column(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          _frame(Image.network(photo.url, fit: BoxFit.cover,
            semanticLabel: photo.name,
            webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
            errorBuilder: (_, error, _) {
              debugPrint('SoloMate trip cover: IMAGE_LOAD_FAILED ${error.runtimeType}');
              return _retryPhoto();
            }), 120),
          const Padding(padding: EdgeInsets.only(top: 2),
            child: Text('Google Maps', style: TextStyle(fontSize: 10,
              fontWeight: FontWeight.w600))),
          for (final row in photo.credits) _credit(context, row),
        ],
      );
    },
  );
}
