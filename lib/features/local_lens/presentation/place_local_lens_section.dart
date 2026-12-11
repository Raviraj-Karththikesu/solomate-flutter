import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../app/solo_services_scope.dart';
import '../../../core/config/api_config.dart';
import '../domain/local_lens_models.dart';
import '../infrastructure/local_lens_api_repository.dart';

/// A listing image fetched with the traveler's session (the server only
/// serves published listings' images to signed-in travelers).
class LocalLensImage extends StatelessWidget {
  const LocalLensImage({
    super.key,
    required this.listing,
    this.height = 140,
    this.mediaId,
  });

  final LocalLensListing listing;
  final double height;

  /// Which image to show; the listing's first image when null.
  final String? mediaId;

  @override
  Widget build(BuildContext context) {
    final mediaId = this.mediaId ?? listing.imageMediaId;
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
        key: Key('local_lens_image_${listing.id}_$mediaId'),
        headers: {'Authorization': 'Bearer $token'},
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        // A photo that cannot load keeps its space, so cards never look broken.
        errorBuilder: (context, error, stack) => Container(
          height: height,
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          alignment: Alignment.center,
          child: const Icon(Icons.image_not_supported_outlined),
        ),
      ),
    );
  }
}

/// All of a listing's photos, swiped sideways, with a "2 / 5" counter.
class LocalLensGallery extends StatefulWidget {
  const LocalLensGallery({super.key, required this.listing, this.height = 160});

  final LocalLensListing listing;
  final double height;

  @override
  State<LocalLensGallery> createState() => _LocalLensGalleryState();
}

class _LocalLensGalleryState extends State<LocalLensGallery> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final images = widget.listing.images;
    if (images.isEmpty) return const SizedBox.shrink();
    if (images.length == 1) {
      return LocalLensImage(
        listing: widget.listing,
        mediaId: images.first,
        height: widget.height,
      );
    }

    return SizedBox(
      key: Key('local_lens_gallery_${widget.listing.id}'),
      height: widget.height,
      child: Stack(
        children: [
          PageView.builder(
            itemCount: images.length,
            onPageChanged: (page) => setState(() => _page = page),
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: LocalLensImage(
                listing: widget.listing,
                mediaId: images[index],
                height: widget.height,
              ),
            ),
          ),
          Positioned(
            right: 10,
            bottom: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                child: Text(
                  '${_page + 1} / ${images.length}',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One service: photos, name, business, distance, description and price.
class LocalLensServiceCard extends StatelessWidget {
  const LocalLensServiceCard({super.key, required this.listing, this.onTap});

  final LocalLensListing listing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final distance = listing.distanceLabel;
    final place = listing.locationLabel;

    return InkWell(
      key: Key('local_lens_service_${listing.id}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LocalLensGallery(listing: listing),
            const SizedBox(height: 6),
            Text(
              listing.title,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              [
                listing.categoryName,
                listing.businessName,
                if (distance != null) '$distance away',
              ].where((part) => part.isNotEmpty).join(' · '),
              style: const TextStyle(fontSize: 12),
            ),
            if (place != null && place.isNotEmpty)
              Text(place, style: const TextStyle(fontSize: 12)),
            if (listing.description != null && listing.description!.isNotEmpty)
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
    );
  }
}

/// Shows one service in a bottom sheet (for example after tapping its map pin).
Future<void> showLocalLensService(
  BuildContext context,
  LocalLensListing listing,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: LocalLensServiceCard(listing: listing),
    ),
  ),
);

/// The Local Lens services for one place, shown inside the Trip Planning place
/// sheet: the ones linked to a catalogue place, or for any other place (such as
/// a Google place) the ones within [radiusKm] of it. Read-only: the trip draft
/// is never touched here. When there is nothing, or the service is
/// unavailable, the section simply stays out of the way.
class PlaceLocalLensSection extends StatefulWidget {
  const PlaceLocalLensSection({
    super.key,
    required this.repository,
    this.attractionId,
    this.latitude,
    this.longitude,
    this.radiusKm = 2,
  });

  final LocalLensApiRepository repository;
  final String? attractionId;
  final double? latitude;
  final double? longitude;
  final double radiusKm;

  /// Whether this place can show anything at all.
  static bool canShow({
    String? attractionId,
    double? latitude,
    double? longitude,
  }) =>
      (attractionId != null && attractionId.isNotEmpty) ||
      (latitude != null && longitude != null);

  @override
  State<PlaceLocalLensSection> createState() => _PlaceLocalLensSectionState();
}

class _PlaceLocalLensSectionState extends State<PlaceLocalLensSection> {
  bool get _nearby =>
      widget.attractionId == null || widget.attractionId!.isEmpty;

  late final Future<List<LocalLensListing>> _listings =
      (_nearby
              ? widget.repository.listings(
                  latitude: widget.latitude,
                  longitude: widget.longitude,
                  radiusKm: widget.radiusKm,
                  pageSize: 10,
                )
              : widget.repository.listings(
                  attractionId: widget.attractionId,
                  pageSize: 10,
                ))
          // A nearby result without a distance means the server ignored the
          // point (an older server); show nothing rather than everything.
          .then(
            (page) => _nearby
                ? page.items.where((l) => l.distanceKm != null).toList()
                : page.items,
          );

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
            AppText(
              _nearby ? 'Local services nearby' : 'Local Lens at this place',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            for (final listing in items) LocalLensServiceCard(listing: listing),
          ],
        );
      },
    );
  }
}
