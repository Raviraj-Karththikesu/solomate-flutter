import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../trip_planning/presentation/place_detail_screen.dart';
import '../../application/destination_catalog.dart';
import '../../application/popular_destination.dart';
import '../../application/saved_places_store.dart';
import 'destination_widgets.dart';
import '../../../../core/theme/solo_colors.dart';

final class PopularDestinationCard extends StatefulWidget {
  const PopularDestinationCard({super.key, required this.place, required this.catalog,
    required this.saved, required this.onOpen});
  final PopularDestination place;
  final DestinationCatalog catalog;
  final SavedPlacesStore saved;
  final ValueChanged<Destination> onOpen;

  // Compact at normal text size; expand for accessibility text scaling.
  static const double cardWidth = 176;
  static const double imageHeight = 104;
  static double heightFor(BuildContext context) {
    final extra = (MediaQuery.textScalerOf(context).scale(14) - 14)
        .clamp(0.0, double.infinity)
        .toDouble();
    return 232 + extra * 9;
  }

  @override
  State<PopularDestinationCard> createState() => _PopularDestinationCardState();
}

final class _PopularDestinationCardState extends State<PopularDestinationCard> {
  late Future<String?> _photo = _load();
  Future<String?> _load() async {
    final name = widget.place.photoName;
    if (name == null) return null;
    try { return await widget.catalog.popularPhoto(name); } on Object { return null; }
  }

  @override
  void didUpdateWidget(covariant PopularDestinationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.place.photoName != widget.place.photoName || oldWidget.catalog != widget.catalog) _photo = _load();
  }

  Uri? _safe(String? value) {
    final uri = value == null ? null : Uri.tryParse(value);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty && uri.userInfo.isEmpty ? uri : null;
  }

  Uri get _maps => _safe(widget.place.mapsUri) ?? Uri.https('www.google.com', '/maps/search/', {
    'api': '1', 'query': widget.place.name, 'query_place_id': widget.place.id,
  });

  void _details() {
    final p = widget.place;
    showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (sheet) => SafeArea(
      child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.name, style: Theme.of(sheet).textTheme.titleLarge),
          const SizedBox(height: 8), Text(p.address),
          Text('${p.rating.toStringAsFixed(1)} / 5 · ${p.reviewCount} Google reviews'),
          const Text('Google Maps'),
          TextButton(onPressed: () => openTripLink(sheet, _maps), child: const AppText('View on Google Maps')),
          if (p.catalogue != null) TextButton(onPressed: () {
            Navigator.pop(sheet); widget.onOpen(p.catalogue!);
          }, child: const Text('Open SoloMate attraction')),
          if (p.catalogue == null) const Text('Not yet in the saved-place catalogue.'),
        ])),
    ));
  }

  Widget _credit(Map<String, Object?> row) {
    final name = row['provider'] ?? row['displayName'];
    if (name is! String || name.trim().isEmpty) return const SizedBox.shrink();
    final raw = row['providerUri'] ?? row['uri'];
    final uri = _safe(raw is String ? raw : null);
    final label = Text(name, style: const TextStyle(fontSize: 10, height: 1.2));
    return uri == null ? label : InkWell(onTap: () => openTripLink(context, uri), child: label);
  }

  Widget _placeholder() => ColoredBox(color: Color(0xFFE0F1E9),
    child: Center(child: Icon(Icons.landscape_outlined, color: SoloColors.brand, size: 32)));

  @override
  Widget build(BuildContext context) {
    final p = widget.place;
    return SizedBox(width: PopularDestinationCard.cardWidth, child: Card(clipBehavior: Clip.antiAlias, margin: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: PopularDestinationCard.imageHeight, child: Stack(fit: StackFit.expand, children: [
          InkWell(onTap: _details, child: FutureBuilder<String?>(future: _photo, builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator(strokeWidth: 2));
            final uri = _safe(snapshot.data);
            return uri == null ? _placeholder() : Image.network(uri.toString(), fit: BoxFit.cover,
              semanticLabel: p.name, webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
              errorBuilder: (_, _, _) => _placeholder());
          })),
          if (p.catalogue != null) Positioned(top: 7, right: 7, child: SaveHeart(store: widget.saved, destination: p.catalogue!)),
        ])),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  onTap: _details,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        p.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, height: 1.2),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '★ ${p.rating.toStringAsFixed(1)} · ${p.reviewCount} reviews',
                        style: const TextStyle(
                          fontSize: 11,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Google Maps',
                  style: TextStyle(fontSize: 11, height: 1.2, fontWeight: FontWeight.w600),
                ),
                for (final credit in p.credits) _credit(credit),
                if (_safe(p.photoMapsUri) != null)
                  InkWell(
                    onTap: () => openTripLink(context, _safe(p.photoMapsUri)!),
                    child: const Text(
                      'View source photo',
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.2,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ]),
    ));
  }
}
