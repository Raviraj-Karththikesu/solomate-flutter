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

  // Compact photo-first cards. Reserve only the space needed by actual text
  // and the full provider/author attribution, including larger text scales.
  static const double cardWidth = 176;
  static const double imageHeight = 112;
  static const double _bodyPadding = 10;
  static const double _textWidth = cardWidth - 2 * _bodyPadding - 2;

  static TextStyle _style(BuildContext context, double size, double height,
      {FontWeight weight = FontWeight.w400, Color? color, TextDecoration? decoration}) =>
      (Theme.of(context).textTheme.bodyMedium ?? const TextStyle()).copyWith(
        fontSize: size, height: height, fontWeight: weight,
        color: color, decoration: decoration,
      );

  static String _rating(PopularDestination p) =>
      '${p.rating.toStringAsFixed(1)} · ${p.reviewCount} reviews';

  static Uri? _safeUri(String? value) {
    final uri = value == null ? null : Uri.tryParse(value);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty &&
        uri.userInfo.isEmpty ? uri : null;
  }

  static double heightFor(BuildContext context,
      [List<PopularDestination> items = const []]) {
    double measure(String text, TextStyle style,
        {double width = _textWidth, int? maxLines}) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
        maxLines: maxLines,
        ellipsis: maxLines == null ? null : '…',
      )..layout(maxWidth: width);
      final result = painter.height.ceilToDouble();
      painter.dispose();
      return result;
    }
    final title = _style(context, 14, 1.2, weight: FontWeight.w800);
    final secondary = _style(context, 12, 1.2);
    final rating = _style(context, 12, 1.2, weight: FontWeight.w700);
    final credit = _style(context, 11, 1.2);
    final provider = _style(context, 11, 1.2, weight: FontWeight.w600);
    var maxBody = 0.0;
    for (final p in items) {
      var body = 20 + measure(p.name, title, maxLines: 2) + 2 +
          measure(p.address, secondary, maxLines: 1) + 4 +
          measure(_rating(p), rating, width: _textWidth - 18) +
          4 + 1 + 4 + measure('Google Maps', provider) + 4;
      for (final row in p.credits) {
        final name = row['provider'] ?? row['displayName'];
        if (name is String && name.trim().isNotEmpty) {
          body += measure(name, credit) + 2;
        }
      }
      if (_safeUri(p.photoMapsUri) != null) {
        body += measure('View source photo', credit);
      }
      if (body > maxBody) maxBody = body;
    }
    // Never cut off long author credits or enlarged accessibility text.
    final minimum = 88 + (MediaQuery.textScalerOf(context).scale(14) - 14)
        .clamp(0.0, double.infinity).toDouble() * 6;
    return imageHeight + (maxBody > minimum ? maxBody : minimum);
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
    return PopularDestinationCard._safeUri(value);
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
    final label = Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Text(name, style: PopularDestinationCard._style(context, 11, 1.2)),
    );
    return uri == null ? label : InkWell(onTap: () => openTripLink(context, uri), child: label);
  }

  Widget _placeholder() => ColoredBox(color: Color(0xFFE0F1E9),
    child: Center(child: Icon(Icons.landscape_outlined, color: SoloColors.brand, size: 32)));

  @override
  Widget build(BuildContext context) {
    final p = widget.place;
    final colors = Theme.of(context).colorScheme;
    final card = SizedBox(
      width: PopularDestinationCard.cardWidth,
      child: Card(
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: PopularDestinationCard.imageHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  InkWell(
                    onTap: _details,
                    child: FutureBuilder<String?>(
                      future: _photo,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return _placeholder();
                        }
                        final uri = _safe(snapshot.data);
                        return uri == null ? _placeholder() : Image.network(
                          uri.toString(), fit: BoxFit.cover,
                          semanticLabel: p.name,
                          webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                          errorBuilder: (_, _, _) => _placeholder(),
                        );
                      },
                    ),
                  ),
                  if (p.catalogue != null)
                    Positioned(top: 7, right: 7, child: SaveHeart(
                      store: widget.saved, destination: p.catalogue!,
                    )),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(PopularDestinationCard._bodyPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: _details,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: PopularDestinationCard._style(context, 14, 1.2,
                              weight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(p.address, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: PopularDestinationCard._style(context, 12, 1.2,
                              color: colors.onSurfaceVariant)),
                          const SizedBox(height: 4),
                          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Icon(Icons.star_rounded, color: Color(0xFFD69C19), size: 14),
                            const SizedBox(width: 4),
                            Expanded(child: Text(PopularDestinationCard._rating(p),
                              style: PopularDestinationCard._style(context, 12, 1.2,
                                weight: FontWeight.w700))),
                          ]),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Divider(height: 1, color: colors.outlineVariant),
                    const SizedBox(height: 4),
                    Text('Google Maps', style: PopularDestinationCard._style(
                      context, 11, 1.2, weight: FontWeight.w600)),
                    for (final credit in p.credits) _credit(credit),
                    if (_safe(p.photoMapsUri) != null)
                      InkWell(
                        onTap: () => openTripLink(context, _safe(p.photoMapsUri)!),
                        child: Text('View source photo', style: PopularDestinationCard._style(
                          context, 11, 1.2, decoration: TextDecoration.underline)),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    // A short, finite reveal, with no timer or automatic carousel movement.
    // Honor the platform's reduced-motion accessibility preference.
    if (MediaQuery.disableAnimationsOf(context)) return card;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      child: card,
      builder: (context, value, child) => Transform.translate(
        offset: Offset(0, 8 * (1 - value)),
        child: Opacity(opacity: 0.65 + 0.35 * value, child: child),
      ),
    );
  }
}
