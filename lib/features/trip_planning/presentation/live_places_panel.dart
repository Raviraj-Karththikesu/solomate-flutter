import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/state/loadable.dart';
import '../../../core/config/maps_config.dart';
import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'trip_ui.dart';
import 'place_detail_screen.dart';
import '../../../core/theme/solo_colors.dart';

// Google may omit optional photo, attribution and address fields. Treat them
// as absent, not as a malformed entire result card.
Map<String, Object?> _object(Object? value) {
  if (value is! Map) return <String, Object?>{};
  final result = <String, Object?>{};
  for (final entry in value.entries) {
    final key = entry.key;
    if (key is String) result[key] = entry.value;
  }
  return result;
}

List<Map<String, Object?>> _objects(Object? value) {
  if (value is! List) return <Map<String, Object?>>[];
  return [
    for (final item in value)
      if (item is Map) _object(item),
  ];
}

String? _string(Map<String, Object?> row, String key) {
  final value = row[key];
  return value is String && value.trim().isNotEmpty ? value : null;
}

num? _number(Map<String, Object?> row, String key) {
  final value = row[key];
  if (value is num && value.isFinite) return value;
  if (value is String) {
    final number = num.tryParse(value);
    if (number != null && number.isFinite) return number;
  }
  return null;
}

/// Live results can be selected into a draft for route preview. A draftId is
/// never sent to trip persistence and is not a catalogue identifier.
class LivePlacesPanel extends StatefulWidget {
  const LivePlacesPanel({
    super.key,
    required this.repository,
    required this.district,
    required this.origin,
    required this.radiusKm,
    required this.interests,
    required this.isSelected,
    required this.onToggle,
    this.search,
    this.referenceLayout = false,
    this.recommendedOnly = false,
    this.browseOnly = false,
    this.deviceCenter,
    this.onRadiusChanged,
  });
  final TripPlanningApiRepository repository;
  final CatalogueItem district;
  final TripAnchor origin;
  final double radiusKm;
  final List<CatalogueItem> interests;
  final String? search;
  final bool referenceLayout;
  final bool recommendedOnly;

  /// Look only: no "Add" button, for screens where no trip is being planned.
  final bool browseOnly;
  final (double, double)? deviceCenter;
  final ValueChanged<double>? onRadiusChanged;
  final bool Function(Attraction) isSelected;
  final ValueChanged<Attraction> onToggle;
  @override
  State<LivePlacesPanel> createState() => _LivePlacesPanelState();
}

class _LivePlacesPanelState extends State<LivePlacesPanel> {
  final _places = <String, Map<String, Object?>>{};
  // Null means first page; remove a key after its final page.
  late final Map<String?, String?> _pages = widget.interests.isEmpty
      ? <String?, String?>{null: null}
      : {for (final interest in widget.interests) interest.id: null};
  bool _busy = false;
  int _providerCount = 0;
  String? _error;
  bool _nearestFirst = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  double get _providerRadius {
    final center = widget.deviceCenter;
    if (!widget.recommendedOnly || center == null) return widget.radiusKm;
    final offset = Geolocator.distanceBetween(center.$1, center.$2,
        widget.origin.latitude, widget.origin.longitude) / 1000;
    return (widget.radiusKm + offset).clamp(1.0, 50.0).toDouble();
  }

  // Exact GPS remains local. The backend receives only the public town and
  // its search radius. Recalculate and filter every candidate on this device.
  Map<String, Object?>? _recommendation(Map<String, Object?> row) {
    final rating = _number(row, 'rating');
    final count = _number(row, 'userRatingCount');
    if (rating == null || rating < 4 || rating > 5 || count == null || count < 1) return null;
    final lat = _number(row, 'latitude')?.toDouble();
    final lng = _number(row, 'longitude')?.toDouble();
    if (lat == null || lng == null || lat.abs() > 90 || lng.abs() > 180) return null;
    final center = widget.deviceCenter ?? (widget.origin.latitude, widget.origin.longitude);
    final km = Geolocator.distanceBetween(center.$1, center.$2, lat, lng) / 1000;
    if (km > widget.radiusKm) return null;
    return {...row, 'distanceKm': km};
  }

  // Shrink low-sample scores toward 4.0 so a single five-star review does
  // not automatically beat a well-established attraction.
  double _quality(Map<String, Object?> row) {
    final rating = _number(row, 'rating')?.toDouble() ?? 0;
    final count = _number(row, 'userRatingCount')?.toDouble() ?? 0;
    return (rating * count + 4.0 * 20) / (count + 20);
  }

  Future<void> _load() async {
    if (_busy || _pages.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    // One page per selected interest per action. Sequential requests limit bursts.
    final pending = Map<String?, String?>.of(_pages);
    for (final entry in pending.entries) {
      // If the first provider page falls outside the circle, try at most two
      // further pages. Never silently stop while a next-page token exists.
      for (var attempt = 0; attempt < 3; attempt++) {
        if (!mounted || !_pages.containsKey(entry.key)) break;
        final token = _pages[entry.key];
        try {
          final response = await widget.repository.discoverPlaces(
            districtId: widget.district.id,
            origin: widget.origin,
            radiusKm: _providerRadius,
            recommended: widget.recommendedOnly,
            interestId: entry.key,
            pageToken: token,
            search: widget.search,
          );
          if (!mounted) return;
          if (response['places'] is! List) {
            throw const FormatException(
              'Discovery response is missing its places array.',
            );
          }
          final rows = _objects(response['places']);
          debugPrint(
            'SoloMate discovery: ${rows.length} returned places; matched=${response['matchedCount']}',
          );
          final before = _places.length;
          setState(() {
            _providerCount +=
                (_number(response, 'providerCount')?.toInt() ?? rows.length);
            for (final row in rows) {
              final id = (_string(row, 'placeId') ?? '');
              final candidate = widget.recommendedOnly ? _recommendation(row) : row;
              if (id.isNotEmpty && candidate != null) _places[id] = candidate;
            }
            final next = _string(response, 'nextPageToken');
            if (next == null || next.isEmpty || next == token) {
              _pages.remove(entry.key);
            } else {
              _pages[entry.key] = next;
            }
          });
          if (widget.recommendedOnly ? _places.length >= 3 : _places.length > before) break;
        } on Object catch (error) {
          debugPrint('SoloMate discovery failed: ${error.runtimeType}');
          if (!mounted) return;
          setState(
            () => _error = error is FormatException
                ? error.message
                : failureOf(error).userMessage,
          );
          break;
        }
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _open(Uri uri) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } on Object {
      /* report below */
    }
    if (mounted)
      SoloNotice.of(
        context,
      ).show(const NoticeMessage(kind: NoticeKind.error, content: Text('Could not open the link.')));
  }

  @override
  Widget build(BuildContext context) {
    final rows = _places.values.toList()
      ..sort(
        (a, b) => (_number(a, 'distanceKm') ?? double.infinity).compareTo(
          _number(b, 'distanceKm') ?? double.infinity,
        ),
      );
    if (widget.recommendedOnly) {
      rows.sort((a, b) {
        final quality = _quality(b).compareTo(_quality(a));
        if (quality != 0) return quality;
        final reviews = (_number(b, 'userRatingCount') ?? 0).compareTo(_number(a, 'userRatingCount') ?? 0);
        if (reviews != 0) return reviews;
        return (_number(a, 'distanceKm') ?? double.infinity).compareTo(_number(b, 'distanceKm') ?? double.infinity);
      });
      return _recommendedResults(rows.take(3).toList());
    }
    if (!_nearestFirst) {
      final reversed = rows.reversed.toList();
      rows
        ..clear()
        ..addAll(reversed);
    }
    if (widget.referenceLayout) return _referenceResults(rows);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: SoloColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD5E4DB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppText(
            'Live attractions',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: tripGreen,
            ),
          ),
          Text(
            '${widget.district.name} • ${widget.radiusKm.toStringAsFixed(0)} km from ${widget.origin.name}',
          ),
          const SizedBox(height: 4),
          const Text(
            'Google Maps',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Color(0xFF5E5E5E),
            ),
          ),
          Text(
            '${rows.length} matching places • $_providerCount provider results checked',
            style: const TextStyle(fontSize: 12),
          ),
          Text(
            widget.browseOnly
                ? 'Search centred on the town. Results may cross district borders.'
                : 'Search centred on the selected public town. Results may cross district borders. Google places can be selected and saved in a supported trip.',
            style: TextStyle(fontSize: 12),
          ),
          for (final row in rows) _tile(row),
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text('Live search unavailable: $_error'),
            ),
          if (!_busy && _error == null && rows.isEmpty && _pages.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: AppText(
                'No matching live places found. Try another interest or distance.',
              ),
            ),
          if (!_busy && _pages.isNotEmpty)
            OutlinedButton.icon(
              onPressed: _load,
              icon: Icon(_error == null ? Icons.expand_more : Icons.refresh),
              label: Text(
                _error == null ? 'Load more places' : 'Retry live search',
              ),
            ),
        ],
      ),
    );
  }

  Widget _recommendedResults(List<Map<String, Object?>> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const AppText('Google Maps · Recommended from available ratings and reviews',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
      if (_busy)
        const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
      else ...[
        for (final row in rows) _referenceTile(row),
        if (rows.isEmpty && _error == null)
          const Padding(padding: EdgeInsets.all(12), child: AppText('No well-rated places found within this distance. Try a larger radius or different interests.')),
        if (_error != null)
          Text('Some recommendations could not load: $_error'),
        if (_providerRadius == 50 && widget.deviceCenter != null)
          const AppText('Search coverage is limited to 50 km from the public starting point.', style: TextStyle(fontSize: 11)),
      ],
    ],
  );

  Widget _referenceResults(List<Map<String, Object?>> rows) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(Icons.explore_outlined, color: tripGreen, size: 27),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AppText(
                  'Attractions Near You',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF102032),
                    height: 1.12,
                  ),
                ),
                Text(
                  '${rows.length} loaded within ${widget.radiusKm.toInt()} km',
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Distance and sort',
            onSelected: (value) {
              if (value == 'near' || value == 'far') {
                setState(() => _nearestFirst = value == 'near');
              } else {
                widget.onRadiusChanged?.call(double.parse(value));
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'near', child: AppText('Nearest first')),
              const PopupMenuItem(value: 'far', child: AppText('Farthest first')),
              const PopupMenuDivider(),
              for (final km in [5, 10, 25, 50])
                PopupMenuItem(value: '$km', child: Text('Within $km km')),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                border: Border.all(color: tripGreen),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swap_vert, size: 17, color: tripGreen),
                  AppText(
                    'Distance',
                    style: TextStyle(
                      color: tripGreen,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 5),
      Text(
        'Google Maps · ${widget.origin.name} · ${_nearestFirst ? 'nearest first' : 'farthest first'}',
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      ),
      const Text(
        'Straight-line distance; results may cross district borders.',
        style: TextStyle(fontSize: 10),
      ),
      const SizedBox(height: 9),
      for (final row in rows) _referenceTile(row),
      if (_busy)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text('Live search unavailable: $_error'),
        ),
      if (!_busy && _error == null && rows.isEmpty && _pages.isEmpty)
        const Padding(
          padding: EdgeInsets.all(12),
          child: AppText(
            'No matching live places found. Edit your filters or increase the distance.',
          ),
        ),
      if (!_busy && _pages.isNotEmpty)
        OutlinedButton.icon(
          onPressed: _load,
          icon: Icon(_error == null ? Icons.expand_more : Icons.refresh),
          label: Text(
            _error == null ? 'Load more places' : 'Retry live search',
          ),
        ),
    ],
  );

  Widget _referenceTile(Map<String, Object?> row) {
    final id = _string(row, 'placeId') ?? '';
    final name = _string(row, 'displayName') ?? 'Unnamed place';
    final place = _draftPlace(row);
    final photo = _object(row['photo']);
    final photoName = _string(photo, 'name');
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': name,
      'query_place_id': id,
    });
    return TripSelectionCard(
      key: ValueKey(id),
      title: name,
      location: _string(row, 'formattedAddress') ?? 'Address unavailable',
      category: widget.recommendedOnly
          ? '${_number(row, 'rating')?.toStringAsFixed(1)} stars · ${_number(row, 'userRatingCount')?.toInt()} reviews'
          : _string(row, 'category'),
      description: _string(row, 'description'),
      distanceKm: _number(row, 'distanceKm')?.toDouble(),
      selected: place != null && widget.isSelected(place),
      onSelected: place == null ? null : () => _toggle(place),
      onView: () => _view(row, place, uri),
      photo: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _LivePhoto(
            key: ValueKey(photoName ?? id),
            repository: widget.repository,
            name: photoName,
            width: double.infinity,
            height: 98,
          ),
          for (final author in _objects(photo['authors'])) _attribution(author),
        ],
      ),
      attribution: _objects(row['attributions']).isEmpty
          ? null
          : Wrap(
              spacing: 5,
              children: [
                for (final item in _objects(row['attributions']))
                  _attribution(item),
              ],
            ),
    );
  }

  Attraction? _draftPlace(Map<String, Object?> row) {
    final id = _string(row, 'draftId');
    final placeId = _string(row, 'placeId');
    final name = _string(row, 'displayName');
    final lat = _number(row, 'latitude')?.toDouble();
    final lng = _number(row, 'longitude')?.toDouble();
    if (id == null ||
        placeId == null ||
        name == null ||
        lat == null ||
        lng == null ||
        lat.abs() > 90 ||
        lng.abs() > 180)
      return null;
    return Attraction(
      attractionId: id,
      googlePlaceId: placeId,
      districtId: widget.district.id,
      name: name,
      latitude: lat,
      longitude: lng,
      address: _string(row, 'formattedAddress'),
      description: _string(row, 'description'),
      category: _string(row, 'category'),
      photoName: _string(_object(row['photo']), 'name'),
      photoAuthors: _objects(_object(row['photo'])['authors']),
      providerAttributions: _objects(row['attributions']),
      distanceKm: _number(row, 'distanceKm')?.toDouble(),
      defaultVisitMinutes: 60,
    );
  }

  void _toggle(Attraction place) {
    if (!MapsConfig.hasGoogleKey) {
      SoloNotice.of(context).show(
        const NoticeMessage(kind: NoticeKind.warning, 
          content: Text('Enable Google Maps before adding live Google places.'),
        ),
      );
      return;
    }
    widget.onToggle(place);
  }

  Future<void> _view(
    Map<String, Object?> row,
    Attraction? place,
    Uri uri,
  ) async {
    final display =
        place ??
        Attraction(
          attractionId: '',
          districtId: widget.district.id,
          name: _string(row, 'displayName') ?? 'Place details',
          googlePlaceId: _string(row, 'placeId'),
          address: _string(row, 'formattedAddress'),
          photoName: _string(_object(row['photo']), 'name'),
          photoAuthors: _objects(_object(row['photo'])['authors']),
          providerAttributions: _objects(row['attributions']),
          latitude: _number(row, 'latitude')?.toDouble(),
          longitude: _number(row, 'longitude')?.toDouble(),
          distanceKm: _number(row, 'distanceKm')?.toDouble(),
        );
    final add = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PlaceDetailScreen(
          repository: widget.repository,
          place: display,
          district: widget.district.name,
          origin: widget.origin,
          selected: place != null && widget.isSelected(place),
          canSelect: !widget.browseOnly && place != null && MapsConfig.hasGoogleKey,
        ),
      ),
    );
    if (mounted && add == true && place != null && !widget.isSelected(place)) {
      _toggle(place);
    }
  }

  Widget _tile(Map<String, Object?> row) {
    final name = (_string(row, 'displayName') ?? 'Unnamed place');
    final id = (_string(row, 'placeId') ?? '');
    final distance = _number(row, 'distanceKm');
    final place = _draftPlace(row);
    final picked = place != null && widget.isSelected(place);
    final address = _string(row, 'formattedAddress');
    final attributions = _objects(row['attributions']);
    final photo = _object(row['photo']);
    final photoName = _string(photo, 'name');
    final authors = _objects(photo['authors']);
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': name,
      'query_place_id': id,
    });
    return Column(
      key: ValueKey(id),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 92,
              child: Column(
                children: [
                  _LivePhoto(
                    key: ValueKey(photoName ?? id),
                    repository: widget.repository,
                    name: photoName,
                  ),
                  for (final author in authors) _attribution(author),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  if (address != null)
                    Text(address, style: const TextStyle(fontSize: 12)),
                  if (distance != null)
                    Text(
                      '${distance.toStringAsFixed(1)} km away (straight-line)',
                      style: const TextStyle(fontSize: 12),
                    ),
                ],
              ),
            ),
          ],
        ),
        for (final attribution in attributions) _attribution(attribution),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _view(row, place, uri),
                icon: const Icon(Icons.visibility_outlined, size: 17),
                label: const AppText('View'),
              ),
            ),
            if (!widget.browseOnly) ...[
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: place == null ? null : () => _toggle(place),
                  icon: Icon(picked ? Icons.check : Icons.add, size: 17),
                  label: AppText(picked ? 'Added' : 'Add'),
                ),
              ),
            ],
          ],
        ),
        if (place == null && !widget.browseOnly)
          const Text(
            'Update the backend to enable selection.',
            style: TextStyle(fontSize: 11),
          ),
      ],
    );
  }

  Widget _attribution(Map<String, Object?> row) {
    final label = (_string(row, 'provider') ?? 'Photo contributor');
    final link = Uri.tryParse(_string(row, 'providerUri') ?? '');
    if (link != null && link.scheme == 'https' && link.host.isNotEmpty) {
      return InkWell(
        onTap: () => _open(link),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            decoration: TextDecoration.underline,
          ),
        ),
      );
    }
    return AppText(label, style: const TextStyle(fontSize: 12));
  }
}

/// One immediate-use photo request per mounted card; no disk caching or API key in Flutter.
class _LivePhoto extends StatefulWidget {
  const _LivePhoto({
    super.key,
    required this.repository,
    required this.name,
    this.width = 92,
    this.height = 72,
  });
  final TripPlanningApiRepository repository;
  final String? name;
  final double width;
  final double height;
  @override
  State<_LivePhoto> createState() => _LivePhotoState();
}

class _LivePhotoState extends State<_LivePhoto> {
  late final Future<String?> _photo = _load();
  Future<String?> _load() async {
    final name = widget.name;
    if (name == null || name.isEmpty) return null;
    try {
      return await widget.repository.discoverPhoto(name);
    } on Object catch (error) {
      debugPrint('SoloMate photo request failed: ${error.runtimeType}');
      return null;
    }
  }

  Widget _placeholder() => ColoredBox(
    color: SoloColors.surfaceMuted,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.landscape_outlined, color: tripGreen),
          AppText('No photo', style: TextStyle(fontSize: 10)),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(9),
    child: SizedBox(
      width: widget.width,
      height: widget.height,
      child: FutureBuilder<String?>(
        future: _photo,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done)
            return const Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            );
          final uri = snapshot.data;
          if (uri == null || uri.isEmpty) return _placeholder();
          return Image.network(
            uri,
            fit: BoxFit.cover,
            webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
            errorBuilder: (_, _, _) => _placeholder(),
          );
        },
      ),
    ),
  );
}

/// A compact, responsive card shared by live and local results on Screen 02.
class TripSelectionCard extends StatelessWidget {
  const TripSelectionCard({
    super.key,
    required this.title,
    required this.location,
    this.category,
    this.description,
    this.distanceKm,
    required this.selected,
    required this.onSelected,
    required this.onView,
    required this.photo,
    this.attribution,
  });
  final String title;
  final String location;
  final String? category;
  final String? description;
  final double? distanceKm;
  final bool selected;
  final VoidCallback? onSelected;
  final VoidCallback onView;
  final Widget photo;
  final Widget? attribution;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 9),
    color: SoloColors.surface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
    elevation: 1.5,
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = (constraints.maxWidth * .32)
              .clamp(76.0, 145.0)
              .toDouble();
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: width, child: photo),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF102032),
                              height: 1.12,
                            ),
                          ),
                        ),
                        Semantics(
                          label: selected ? 'Remove $title' : 'Select $title',
                          child: Checkbox(
                            value: selected,
                            onChanged: onSelected == null
                                ? null
                                : (_) => onSelected!(),
                            activeColor: tripGreen,
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.location_on, size: 14, color: tripGreen),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            location,
                            style: const TextStyle(fontSize: 11, height: 1.2),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (category != null && category!.isNotEmpty)
                      Text(
                        category!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF37574E),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (description != null && description!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          description!,
                          style: const TextStyle(fontSize: 11, height: 1.15),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    if (attribution != null) attribution!,
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 5,
                      children: [
                        if (distanceKm != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE4F4DB),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${distanceKm!.toStringAsFixed(1)} km',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF174D2D),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        OutlinedButton(
                          onPressed: onView,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: tripGreen,
                            side: BorderSide(color: tripGreen),
                            padding: const EdgeInsets.symmetric(horizontal: 9),
                            minimumSize: const Size(0, 31),
                            visualDensity: VisualDensity.compact,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const AppText(
                            'View →',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
