import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'dart:math' as math;
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';

import '../../../shared/widgets/solo_logo_badge.dart';

import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/maps_config.dart';
import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'trip_map.dart';
import 'nearby_attraction_photo.dart';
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
    SoloNotice.of(
      context,
    ).show(const NoticeMessage(kind: NoticeKind.error, content: AppText('Unable to open this link.')));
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
          AppText(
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
  double? get _distanceKm {
    if (place.distanceKm != null && place.distanceKm!.isFinite && place.distanceKm! >= 0) {
      return place.distanceKm;
    }
    final lat = place.latitude;
    final lng = place.longitude;
    if (lat == null || lng == null || !lat.isFinite || !lng.isFinite ||
        lat.abs() > 90 || lng.abs() > 180 || !origin.latitude.isFinite ||
        !origin.longitude.isFinite || origin.latitude.abs() > 90 || origin.longitude.abs() > 180) return null;
    double rad(double degrees) => degrees * math.pi / 180;
    final a = math.pow(math.sin(rad(lat - origin.latitude) / 2), 2) +
        math.cos(rad(origin.latitude)) * math.cos(rad(lat)) *
        math.pow(math.sin(rad(lng - origin.longitude) / 2), 2);
    return 6371 * 2 * math.asin(math.sqrt(a.clamp(0, 1)));
  }
  String get _distance => '${_distanceKm!.toStringAsFixed(1)} km';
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
              child: AppText(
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
                // Catalogue cards already resolve a verified Google photo by
                // attraction ID. Reuse that loader, including its attribution.
                if (place.googlePlaceId == null)
                  NearbyAttractionPhoto(
                    key: ValueKey(place.attractionId),
                    repository: repository,
                    place: place,
                    asset: asset,
                    height: 205,
                    radius: 0,
                  )
                else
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
                  transform: Matrix4.translationValues(0, place.googlePlaceId == null ? 0 : -8, 0),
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
                              if (_distanceKm != null)
                                _metric(Icons.directions_walk, 'Distance', _distance),
                              _metric(Icons.schedule, 'Est. visit', _visit),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const AppText(
                        'Distance is straight-line; visit duration is a planning estimate.',
                        style: TextStyle(fontSize: 10),
                      ),
                      _VisitorDetails(
                        repository: repository,
                        place: place,
                        category: _category,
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
                              if (_distanceKm != null) ...[
                                Text('Distance from ${origin.name}', style: const TextStyle(fontSize: 12)),
                                Text(_distance, style: TextStyle(color: tripGreen, fontWeight: FontWeight.w900, fontSize: 21)),
                              ],
                              OutlinedButton.icon(
                                onPressed: () =>
                                    openTripLink(context, _directions),
                                icon: const Icon(Icons.near_me_outlined),
                                label: const AppText('Get Directions'),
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
  Widget _metric(IconData icon, String label, String value) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: tripGreen, size: 24),
          const SizedBox(height: 3),
          AppText(label,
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
}


/// Fetches once per opened screen. Provider data stays in memory and does not
/// change the attraction, saved trip or discovery state.
class _VisitorDetails extends StatefulWidget {
  const _VisitorDetails({required this.repository, required this.place, this.category});
  final TripPlanningApiRepository repository;
  final Attraction place;
  final String? category;
  @override
  State<_VisitorDetails> createState() => _VisitorDetailsState();
}

class _VisitorDetailsState extends State<_VisitorDetails> {
  Future<Map<String, Object?>>? _details;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _VisitorDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.place.googlePlaceId != widget.place.googlePlaceId ||
        oldWidget.repository != widget.repository) _load();
  }

  void _load() {
    final id = widget.place.googlePlaceId;
    _details = id == null || id.isEmpty ? null : widget.repository.visitorDetails(id);
  }

  Map<String, Object?> _map(Object? value) => value is Map<String, Object?> ? value : const {};
  String? _text(Object? value) => value is String && value.trim().isNotEmpty ? value : null;
  List<Object?> _list(Object? value) => value is List<Object?> ? value : const [];
  String? _localized(Object? value) => _text(_map(value)['text']);
  Widget _heading(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(top: 15, bottom: 8),
    child: Row(children: [Icon(icon, color: tripGreen, size: 25), const SizedBox(width: 7),
      Expanded(child: AppText(text, style: const TextStyle(color: tripInk, fontSize: 20, fontWeight: FontWeight.w900)))]),
  );
  Widget _line(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: tripGreen, size: 20), const SizedBox(width: 9),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AppText(label, style: const TextStyle(fontWeight: FontWeight.w700)), Text(value),
      ])),
    ]),
  );
  Widget _link(BuildContext context, String label, Object? raw) {
    final uri = raw is String ? Uri.tryParse(raw) : null;
    if (uri == null || !['https', 'http'].contains(uri.scheme) || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      return const SizedBox.shrink();
    }
    return Align(alignment: Alignment.centerLeft, child: TextButton(
      onPressed: () => openTripLink(context, uri), child: AppText(label),
    ));
  }
  String? _money(Object? raw) {
    final money = _map(raw);
    final code = _text(money['currencyCode']);
    final units = double.tryParse('${money['units'] ?? '0'}');
    final nanos = money['nanos'];
    if (code == null || units == null || !units.isFinite) return null;
    final value = units + (nanos is num ? nanos / 1000000000 : 0);
    return '$code ${value.toStringAsFixed(value == value.roundToDouble() ? 0 : 2)}';
  }
  String? _price(Map<String, Object?> data) {
    final range = _map(data['priceRange']);
    final start = _money(range['startPrice']);
    final end = _money(range['endPrice']);
    if (start != null && end != null) return '$start – $end';
    if (start != null) return 'From $start';
    if (end != null) return 'Up to $end';
    return const <String, String>{
      'PRICE_LEVEL_FREE': 'Free', 'PRICE_LEVEL_INEXPENSIVE': 'Inexpensive',
      'PRICE_LEVEL_MODERATE': 'Moderate', 'PRICE_LEVEL_EXPENSIVE': 'Expensive',
      'PRICE_LEVEL_VERY_EXPENSIVE': 'Very expensive',
    }[data['priceLevel']];
  }
  Widget _chip(String name) => Chip(label: AppText(name), avatar: Icon(Icons.check, size: 16, color: tripGreen));

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, Object?>>(
    future: _details,
    builder: (context, snapshot) {
      // Do not show stale data while a different place is loading.
      final d = snapshot.connectionState == ConnectionState.done ? snapshot.data ?? const <String, Object?>{} : const <String, Object?>{};
      final place = widget.place;
      final category = _localized(d['primaryTypeDisplayName']) ?? widget.category;
      final description = _localized(d['editorialSummary']) ?? _text(place.description);
      final regular = _map(d['regularOpeningHours']);
      final current = _map(d['currentOpeningHours']);
      final hours = _list(regular['weekdayDescriptions']).whereType<String>().where((s) => s.trim().isNotEmpty).toList();
      final status = d['businessStatus'] == 'CLOSED_PERMANENTLY' ? 'Permanently closed'
          : d['businessStatus'] == 'CLOSED_TEMPORARILY' ? 'Temporarily closed'
          : current['openNow'] == true ? 'Open now' : current['openNow'] == false ? 'Closed now' : null;
      final phone = _text(d['internationalPhoneNumber']) ?? _text(d['nationalPhoneNumber']);
      final price = _price(d);
      final access = _map(d['accessibilityOptions']);
      final parking = _map(d['parkingOptions']);
      final facilities = <String>[
        for (final entry in const {'dineIn':'Dine-in','takeout':'Takeaway','delivery':'Delivery',
          'reservable':'Reservations','servesBreakfast':'Breakfast','servesLunch':'Lunch',
          'servesDinner':'Dinner','servesVegetarianFood':'Vegetarian food'}.entries)
          if (d[entry.key] == true) entry.value,
        for (final entry in const {'wheelchairAccessibleEntrance':'Wheelchair-accessible entrance',
          'wheelchairAccessibleParking':'Accessible parking','wheelchairAccessibleRestroom':'Accessible restroom',
          'wheelchairAccessibleSeating':'Accessible seating'}.entries)
          if (access[entry.key] == true) entry.value,
        for (final entry in const {'freeParkingLot':'Free parking lot','paidParkingLot':'Paid parking lot',
          'freeStreetParking':'Free street parking','paidStreetParking':'Paid street parking'}.entries)
          if (parking[entry.key] == true) entry.value,
      ];
      final reviews = _list(d['reviews']).map(_map).where((r) => _text(_map(r['authorAttribution'])['displayName']) != null).toList();
      final photos = _list(d['photos']).map(_map).where((p) => _text(p['name']) != null && p['name'] != place.photoName).take(4).toList();
      final rating = d['rating'];
      final count = d['userRatingCount'];
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (_details != null && snapshot.connectionState != ConnectionState.done) ...[
          const SizedBox(height: 12), const LinearProgressIndicator(),
          const AppText('Loading place information…'),
        ],
        if (snapshot.hasError) Row(children: [
          const Expanded(child: AppText('Additional place information is temporarily unavailable.')),
          TextButton(onPressed: () => setState(_load), child: const AppText('Retry')),
        ]),
        if (category != null) ...[const SizedBox(height: 8), Chip(label: Text(category))],
        if (rating is num && rating >= 1 && rating <= 5)
          _line(Icons.star_rounded, 'Google Maps rating', '${rating.toStringAsFixed(1)} / 5${count is num ? ' · ${count.toInt()} ratings' : ''}'),
        if (status != null) _line(Icons.schedule, 'Current status', status),
        if (description != null) ...[
          _heading(Icons.menu_book_outlined, 'About This Place'),
          Text(description, style: const TextStyle(fontSize: 14, height: 1.4)),
          if (_localized(d['editorialSummary']) != null) const AppText('Source: Google Maps', style: TextStyle(fontSize: 11)),
        ],
        if (facilities.isNotEmpty) ...[
          _heading(Icons.verified_outlined, 'Activities & Facilities'),
          Wrap(spacing: 6, runSpacing: 4, children: facilities.map(_chip).toList()),
        ],
        if (hours.isNotEmpty || _text(place.openingHours) != null || price != null || phone != null || _text(d['websiteUri']) != null) ...[
          _heading(Icons.info_outline, 'Visitor Information'),
          Card(margin: EdgeInsets.zero, child: Padding(padding: const EdgeInsets.all(12), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (hours.isNotEmpty) _line(Icons.calendar_month, 'Regular opening hours', hours.join('\n'))
              else if (_text(place.openingHours) != null) _line(Icons.calendar_month, 'Opening hours', place.openingHours!),
              if (price != null) _line(Icons.payments_outlined, 'Price range (not admission fee)', price),
              if (phone != null) _line(Icons.phone_outlined, 'Contact number', phone),
              if (_text(d['websiteUri']) != null) _link(context, 'Visit website', d['websiteUri']),
            ],
          ))),
        ],
        if (photos.isNotEmpty) ...[
          _heading(Icons.photo_library_outlined, 'More Photos'),
          // Expand explicitly so browsing details does not trigger extra photo requests.
          ExpansionTile(title: const AppText('Show additional photos'), children: [
            for (final photo in photos) Padding(padding: const EdgeInsets.only(bottom: 12), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                TripPlacePhoto(repository: widget.repository, height: 190, place: Attraction(
                  attractionId: place.attractionId, districtId: place.districtId, name: place.name,
                  googlePlaceId: place.googlePlaceId, photoName: _text(photo['name']),
                  photoAuthors: _list(photo['authorAttributions']).map(_map).toList(),
                )),
                TripPlaceCredits(place: Attraction(attractionId: place.attractionId, districtId: place.districtId,
                  name: place.name, googlePlaceId: place.googlePlaceId,
                  photoAuthors: _list(photo['authorAttributions']).map(_map).toList())),
                _link(context, 'View photo on Google Maps', photo['googleMapsUri'] ?? d['googleMapsUri']),
              ],
            )),
          ]),
        ],
        if (reviews.isNotEmpty) ...[
          _heading(Icons.reviews_outlined, 'Visitor Reviews'),
          const AppText('Reviews from Google Maps · selected by Google', style: TextStyle(fontSize: 12)),
          for (final review in reviews) Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_text(_map(review['authorAttribution'])['displayName'])!, style: const TextStyle(fontWeight: FontWeight.bold)),
              if (review['rating'] is num || _text(review['relativePublishTimeDescription']) != null)
                Text([if (review['rating'] is num) '${review['rating']} / 5', if (_text(review['relativePublishTimeDescription']) != null) _text(review['relativePublishTimeDescription'])!].join(' · ')),
              if (_localized(review['text']) != null) Text(_localized(review['text'])!),
              _link(context, 'Reviewer profile', _map(review['authorAttribution'])['uri']),
              _link(context, 'Read on Google Maps', review['googleMapsUri'] ?? d['googleMapsUri']),
              _link(context, 'Report review', review['flagContentUri']),
            ],
          ))),
          _link(context, 'Google Maps review policy', 'https://support.google.com/contributionpolicy/answer/7400114'),
        ],
        if (d.isNotEmpty) ...[
          const SizedBox(height: 8), const AppText('Place information provided by Google Maps', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
          for (final credit in _list(d['attributions']).map(_map))
            if (_text(credit['provider']) != null) ...[
              Text(_text(credit['provider'])!, style: const TextStyle(fontSize: 11)),
              _link(context, 'Source', credit['providerUri']),
            ],
          _link(context, 'View place on Google Maps', d['googleMapsUri']),
        ],
      ]);
    },
  );
}
