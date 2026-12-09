import 'package:flutter/material.dart';

import '../../../shared/widgets/solo_logo_badge.dart';

import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/maps_config.dart';
import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'trip_map.dart';
import 'trip_ui.dart';
import '../../../core/theme/solo_colors.dart';

const tripInk = Color(0xFF101C32);

Future<void> openTripLink(BuildContext context, Uri uri) async {
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } on Object catch (_) {
    /* Display a friendly failure below. */
  }
  if (context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Unable to open this link.')));
  }
}

/// Immediate-use provider photo; never writes Google photo data to disk.
class TripPlacePhoto extends StatefulWidget {
  const TripPlacePhoto({
    super.key,
    required this.repository,
    required this.place,
    this.asset,
    this.height = 100,
    this.radius = 12,
  });
  final TripPlanningApiRepository repository;
  final Attraction place;
  final String? asset;
  final double height;
  final double radius;
  @override
  State<TripPlacePhoto> createState() => _TripPlacePhotoState();
}

class _TripPlacePhotoState extends State<TripPlacePhoto> {
  Future<String?>? _photo;
  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didUpdateWidget(covariant TripPlacePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.place.photoName != widget.place.photoName ||
        oldWidget.repository != widget.repository)
      _refresh();
  }

  void _refresh() {
    final name = widget.place.photoName;
    _photo = name == null ? null : _load(name);
  }

  Future<String?> _load(String name) async {
    try {
      return await widget.repository.discoverPhoto(name);
    } on Object {
      return null;
    }
  }

  Widget _placeholder() => ColoredBox(
    color: tripMint,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.landscape_outlined, color: tripGreen, size: 30),
          Text(
            'Photo unavailable',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10),
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(widget.radius),
    child: SizedBox(
      width: double.infinity,
      height: widget.height,
      child: _photo == null
          ? (widget.asset == null || widget.place.googlePlaceId != null
                ? _placeholder()
                : Image.asset(
                    widget.asset!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _placeholder(),
                  ))
          : FutureBuilder<String?>(
              future: _photo,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done)
                  return ColoredBox(
                    color: tripMint,
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                final url = snapshot.data;
                if (url == null || url.isEmpty) return _placeholder();
                return Image.network(
                  url,
                  fit: BoxFit.cover,
                  webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                  errorBuilder: (_, _, _) => _placeholder(),
                );
              },
            ),
    ),
  );
}

class TripPlaceCredits extends StatelessWidget {
  const TripPlaceCredits({super.key, required this.place});
  final Attraction place;
  @override
  Widget build(BuildContext context) {
    if (place.googlePlaceId == null) return const SizedBox.shrink();
    return Wrap(
      spacing: 5,
      runSpacing: 2,
      children: [
        const Text(
          'Google Maps',
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
        ),
        for (final row in [
          ...place.photoAuthors,
          ...place.providerAttributions,
        ])
          _credit(context, row),
      ],
    );
  }

  Widget _credit(BuildContext context, Map<String, Object?> row) {
    final name = row['provider'] ?? row['displayName'];
    if (name is! String || name.trim().isEmpty) return const SizedBox.shrink();
    final link = row['providerUri'] ?? row['uri'];
    final uri = link is String ? Uri.tryParse(link) : null;
    final text = Text(
      name,
      style: TextStyle(
        fontSize: 10,
        decoration: uri == null ? null : TextDecoration.underline,
      ),
    );
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
        ? InkWell(onTap: () => openTripLink(context, uri), child: text)
        : text;
  }
}

/// Reference 03: a full page, rather than a modal sheet. No invented metrics.
class PlaceDetailScreen extends StatelessWidget {
  const PlaceDetailScreen({
    super.key,
    required this.repository,
    required this.place,
    required this.district,
    required this.origin,
    required this.selected,
    this.canSelect = true,
    this.category,
    this.asset,
    this.extra,
  });
  final TripPlanningApiRepository repository;
  final Attraction place;
  final String district;
  final TripAnchor origin;
  final bool selected;
  final bool canSelect;
  final String? category;
  final String? asset;
  final Widget? extra;
  String get _distance => place.distanceKm == null
      ? 'Unknown'
      : '${place.distanceKm!.toStringAsFixed(1)} km';
  String get _visit => '${place.defaultVisitMinutes ?? 60} min';
  String get _address => place.address ?? district;
  String? get _category => place.category ?? category;
  bool get _hasLocation => place.latitude != null && place.longitude != null;
  Uri get _directions => Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'origin': '${origin.latitude},${origin.longitude}',
    'destination': _hasLocation
        ? '${place.latitude},${place.longitude}'
        : '${place.name}, $district, Sri Lanka',
    if (place.googlePlaceId != null)
      'destination_place_id': place.googlePlaceId!,
    'travelmode': 'driving',
  });
  @override
  Widget build(BuildContext context) => Theme(
    data: tripPlanningTheme(context),
    child: Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SoloLogoBadge(),
            SizedBox(width: 7),
            Flexible(
              child: Text(
                'SoloMate | Trip Planner',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                Stack(
                  children: [
                    TripPlacePhoto(
                      repository: repository,
                      place: place,
                      asset: asset,
                      height: 205,
                      radius: 0,
                    ),
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          place.photoName != null ||
                                  (asset != null && place.googlePlaceId == null)
                              ? 'Photo'
                              : 'No photo',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Container(
                  transform: Matrix4.translationValues(0, -8, 0),
                  padding: const EdgeInsets.fromLTRB(13, 14, 13, 10),
                  decoration: BoxDecoration(
                    color: SoloColors.surface,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(22),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.name,
                        style: const TextStyle(
                          color: tripInk,
                          fontSize: 27,
                          height: 1.1,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.location_on, color: tripGreen),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              _address,
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                      TripPlaceCredits(place: place),
                      const SizedBox(height: 9),
                      Card(
                        margin: EdgeInsets.zero,
                        color: const Color(0xFFF5FAF6),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 4,
                          ),
                          child: Row(
                            children: [
                              _metric(
                                Icons.directions_walk,
                                'Distance',
                                _distance,
                              ),
                              _metric(Icons.terrain, 'Elevation', 'Unknown'),
                              _metric(
                                Icons.signal_cellular_alt,
                                'Difficulty',
                                'Unknown',
                              ),
                              _metric(Icons.schedule, 'Est. visit', _visit),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Distance is straight-line; visit duration is a planning estimate.',
                        style: TextStyle(fontSize: 10),
                      ),
                      _heading(Icons.menu_book_outlined, 'About This Place'),
                      Text(
                        place.description ?? 'No verified description is available for this place.',
                        style: const TextStyle(fontSize: 14, height: 1.4),
                      ),
                      _heading(Icons.verified_outlined, 'Highlights'),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          if (_category != null && _category!.isNotEmpty)
                            _highlight(Icons.explore_outlined, _category!),
                          if (place.photoName != null ||
                              (asset != null && place.googlePlaceId == null))
                            _highlight(
                              Icons.photo_camera_outlined,
                              'Photo available',
                            ),
                          if (_hasLocation)
                            _highlight(
                              Icons.location_on_outlined,
                              'Location available',
                            ),
                          if (place.googlePlaceId != null)
                            _highlight(Icons.map_outlined, 'Google Maps'),
                          if (_category == null &&
                              place.photoName == null &&
                              asset == null &&
                              !_hasLocation)
                            const Text('No verified highlights available.'),
                        ],
                      ),
                      const SizedBox(height: 15),
                      Card(
                        margin: EdgeInsets.zero,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: tripMint,
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(16),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline, color: tripGreen),
                                  SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      'Visitor Information',
                                      style: TextStyle(
                                        fontSize: 18,
                                        color: tripInk,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 5,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _metric(
                                    Icons.calendar_month,
                                    'Open hours',
                                    place.openingHours ?? 'Unverified',
                                  ),
                                  _metric(
                                    Icons.confirmation_number_outlined,
                                    'Entry cost',
                                    'Unknown',
                                  ),
                                  _metric(
                                    Icons.timer_outlined,
                                    'Time needed',
                                    _visit,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(9),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_hasLocation &&
                                  (place.googlePlaceId == null ||
                                      MapsConfig.hasGoogleKey))
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: TripMap(
                                    stops: [
                                      MapStop(
                                        label: place.name,
                                        latitude: place.latitude!,
                                        longitude: place.longitude!,
                                        markerText: '1',
                                      ),
                                    ],
                                    height: 118,
                                    interactive: false,
                                  ),
                                ),
                              const SizedBox(height: 6),
                              Text(
                                'Distance from ${origin.name}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              Text(
                                _distance,
                                style: TextStyle(
                                  color: tripGreen,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 21,
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    openTripLink(context, _directions),
                                icon: const Icon(Icons.near_me_outlined),
                                label: const Text('Get Directions'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (extra != null) ...[
                        const SizedBox(height: 10),
                        extra!,
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TripActionButton(
                      label: '← Back to List',
                      secondary: true,
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TripActionButton(
                      label: selected ? '✓ In Trip' : 'Add to Trip +',
                      onPressed: selected
                          ? () => Navigator.of(context).pop(false)
                          : canSelect
                          ? () => Navigator.of(context).pop(true)
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  Widget _heading(IconData icon, String label) => Padding(
    padding: const EdgeInsets.only(top: 15, bottom: 8),
    child: Row(
      children: [
        Icon(icon, color: tripGreen, size: 25),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: tripInk,
              fontSize: 20,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    ),
  );
  Widget _metric(IconData icon, String label, String value) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: tripGreen, size: 24),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10),
          ),
          Text(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    ),
  );
  Widget _highlight(IconData icon, String label) => Container(
    width: 100,
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: const Color(0xFFF6FAF5),
      border: Border.all(color: const Color(0xFFDDE9DF)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: tripGreen, size: 26),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
