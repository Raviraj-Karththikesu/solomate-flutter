import 'package:flutter/material.dart';

import '../../local_lens/domain/local_lens_models.dart';
import '../../local_lens/infrastructure/local_lens_api_repository.dart';
import '../../local_lens/presentation/place_local_lens_section.dart';
import 'trip_map.dart';

/// How far from a trip place a service may be to count as "along the trip".
const tripServiceRadiusKm = 3.0;

/// The most trip places searched, so a long trip stays a handful of requests.
const maxSearchedStops = 8;

/// Local Lens services near any of [stops]: each listed once (at its nearest
/// distance), nearest first, only those with a map point. A place whose search
/// fails is skipped; the rest still show.
Future<List<LocalLensListing>> nearbyServices(
  LocalLensApiRepository repository,
  List<MapStop> stops, {
  double radiusKm = tripServiceRadiusKm,
}) async {
  final searched = <String>{};
  final places = [
    for (final stop in stops)
      if (searched.add(
        '${stop.latitude.toStringAsFixed(3)},${stop.longitude.toStringAsFixed(3)}',
      ))
        stop,
  ].take(maxSearchedStops);

  final pages = await Future.wait([
    for (final stop in places)
      repository
          .listings(
            latitude: stop.latitude,
            longitude: stop.longitude,
            radiusKm: radiusKm,
            pageSize: 10,
          )
          .then((page) => page.items)
          .catchError((Object _) => const <LocalLensListing>[]),
  ]);

  final nearest = <String, LocalLensListing>{};
  for (final listing in pages.expand((items) => items)) {
    // No distance means the server ignored the point (an older server).
    if (listing.latitude == null ||
        listing.longitude == null ||
        listing.distanceKm == null) {
      continue;
    }
    final seen = nearest[listing.id];
    if (seen == null ||
        (listing.distanceKm ?? double.infinity) <
            (seen.distanceKm ?? double.infinity)) {
      nearest[listing.id] = listing;
    }
  }

  return nearest.values.toList()..sort(
    (a, b) => (a.distanceKm ?? double.infinity).compareTo(
      b.distanceKm ?? double.infinity,
    ),
  );
}

/// "Local services along your trip": the nearest few, with the rest one tap away.
final class ServicesAlongTrip extends StatefulWidget {
  const ServicesAlongTrip({super.key, required this.services});

  final List<LocalLensListing> services;

  @override
  State<ServicesAlongTrip> createState() => _ServicesAlongTripState();
}

final class _ServicesAlongTripState extends State<ServicesAlongTrip> {
  static const _collapsed = 3;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    final shown = _all ? services : services.take(_collapsed).toList();

    return Column(
      key: const Key('trip_local_services'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Row(
          children: [
            const Icon(Icons.storefront, color: serviceColor, size: 20),
            const SizedBox(width: 6),
            Text(
              'Local services along your trip (${services.length})',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final listing in shown)
          LocalLensServiceCard(
            listing: listing,
            onTap: () => showLocalLensService(context, listing),
          ),
        if (services.length > _collapsed)
          TextButton(
            key: const Key('trip_local_services_toggle'),
            onPressed: () => setState(() => _all = !_all),
            child: Text(_all ? 'Show fewer' : 'Show all ${services.length}'),
          ),
      ],
    );
  }
}
