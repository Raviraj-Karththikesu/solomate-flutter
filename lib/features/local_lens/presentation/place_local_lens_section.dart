import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../app/solo_services_scope.dart';
import '../../../core/config/api_config.dart';
import '../domain/local_lens_models.dart';
import '../infrastructure/local_lens_api_repository.dart';

/// A listing image fetched with the traveler's session (the server only
/// serves published listings' images to signed-in travelers).
class LocalLensImage extends StatelessWidget {
  const LocalLensImage({super.key, required this.listing, this.height = 140});

  final LocalLensListing listing;
  final double height;

  @override
  Widget build(BuildContext context) {
    final mediaId = listing.imageMediaId;
    final config = ApiConfig.fromEnvironment();
    final token = context
        .dependOnInheritedWidgetOfExactType<SoloServicesScope>()
        ?.services
        .session
        .accessTokenForRequest();

    if (mediaId == null || config == null || token == null) {
      return const SizedBox.shrink();
    }

    final url = config.endpoint([
      'v1',
      'local-lens',
      'listings',
      listing.id,
      'media',
      mediaId,
    ]);

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        url.toString(),
        key: Key('local_lens_image_${listing.id}'),
        headers: {'Authorization': 'Bearer $token'},
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) => const SizedBox.shrink(),
      ),
    );
  }
}

/// The Local Lens content that belongs to one catalogue place, shown inside
/// the Trip Planning place sheet. Read-only: the traveler keeps choosing the
/// place (or goes back to the itinerary) exactly as before, so the trip draft
/// is never touched here. When there is nothing for the place, or the service
/// is unavailable, the section simply stays out of the way.
class PlaceLocalLensSection extends StatefulWidget {
  const PlaceLocalLensSection({
    super.key,
    required this.repository,
    required this.attractionId,
  });

  final LocalLensApiRepository repository;
  final String attractionId;

  @override
  State<PlaceLocalLensSection> createState() => _PlaceLocalLensSectionState();
}

class _PlaceLocalLensSectionState extends State<PlaceLocalLensSection> {
  late final Future<List<LocalLensListing>> _listings = widget.repository
      .listings(attractionId: widget.attractionId, pageSize: 10)
      .then((page) => page.items);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<LocalLensListing>>(
      future: _listings,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(minHeight: 2),
          );
        }
        final items = snapshot.data ?? const <LocalLensListing>[];
        if (items.isEmpty) return const SizedBox.shrink();

        return Column(
          key: const Key('place_local_lens'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            const AppText(
              'Local Lens at this place',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            for (final listing in items) ...[
              LocalLensImage(listing: listing),
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      listing.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${listing.categoryName} · ${listing.businessName}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    if (listing.description != null &&
                        listing.description!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(listing.description!),
                      ),
                    if (listing.priceLabel != null)
                      Text(
                        listing.priceLabel!,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
