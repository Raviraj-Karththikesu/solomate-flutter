import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';

import '../../application/destination_catalog.dart';
import '../../application/saved_places_store.dart';
import 'destination_photo.dart';
import '../../../../core/theme/solo_colors.dart';

/// A heart that reads and writes the shared [SavedPlacesStore], so every screen
/// agrees. A failed save is rolled back and explained, never shown as success.
final class SaveHeart extends StatelessWidget {
  const SaveHeart({super.key, required this.store, required this.destination});

  final SavedPlacesStore store;
  final Destination destination;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final saved = store.isSaved(destination.id);

        return Semantics(
          button: true,
          label: saved
              ? 'Remove ${destination.name} from saved places'
              : 'Save ${destination.name}',
          child: Material(
            color: SoloColors.surface,
            shape: const CircleBorder(),
            elevation: 2,
            child: InkWell(
              key: Key('save_heart_${destination.id}'),
              customBorder: const CircleBorder(),
              onTap: store.isPending(destination.id)
                  ? null
                  : () async {
                      final messenger = SoloNotice.of(context);
                      final problem = await store.toggle(destination.id);
                      if (problem != null) {
                        messenger
                          ..hide()
                          ..show(NoticeMessage(kind: NoticeKind.error, content: Text(problem)));
                      }
                    },
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(
                  saved ? Icons.favorite : Icons.favorite_border,
                  size: 20,
                  color: saved ? const Color(0xFFD7263D) : Colors.black54,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A destination card: photo, heart, name and district. No rating is shown
/// because the platform has no verified rating source.
final class DestinationCard extends StatelessWidget {
  const DestinationCard({
    super.key,
    required this.destination,
    required this.store,
    required this.onTap,
    this.width,
    this.height = 176,
  });

  final Destination destination;
  final SavedPlacesStore store;
  final VoidCallback onTap;
  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: width,
      child: Card(
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
        child: InkWell(
          key: Key('destination_${destination.id}'),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: height - 60,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    DestinationPhoto(
                      name: destination.name,
                      district: destination.districtName,
                      imageUrl: destination.imageUrl,
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: SaveHeart(store: store, destination: destination),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      destination.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          Icons.place_outlined,
                          size: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Text(
                            destination.districtName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
