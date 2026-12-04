import 'package:flutter/material.dart';

import '../../../../shared/widgets/api_image.dart';

/// Chooses a bundled, approved photo for a destination (BR-HOME-11). The
/// catalogue carries no images yet, so well-known places map to the photos from
/// the approved design and everything else uses a neutral landscape.
String destinationAsset(String name, [String district = '']) {
  final text = '$name $district'.toLowerCase();

  bool any(List<String> words) => words.any(text.contains);

  if (any(['ella', 'nine arch', 'badulla', 'adam'])) {
    return 'assets/images/home/dest_ella.jpg';
  }
  if (any(['kandy', 'tooth', 'peradeniya', 'bahirawa'])) {
    return 'assets/images/home/dest_kandy.jpg';
  }
  if (any([
    'galle',
    'unawatuna',
    'mirissa',
    'matara',
    'beach',
    'trinco',
    'nilaveli',
    'jaffna',
  ])) {
    return 'assets/images/home/dest_galle.jpg';
  }

  return 'assets/images/home/dest_default.jpg';
}

/// A destination photo that fills its box, with a graceful fallback colour.
final class DestinationPhoto extends StatelessWidget {
  const DestinationPhoto({
    super.key,
    required this.name,
    this.district = '',
    this.alignment = Alignment.center,
    this.imageUrl,
  });

  final String name;
  final String district;
  final Alignment alignment;

  /// Photo an administrator uploaded for the place; preferred when present.
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final bundled = Image.asset(
      destinationAsset(name, district),
      fit: BoxFit.cover,
      alignment: alignment,
      excludeFromSemantics: true,
      errorBuilder: (context, error, stack) =>
          ColoredBox(color: Theme.of(context).colorScheme.primaryContainer),
    );
    final uploaded = apiImage(imageUrl);
    if (uploaded == null) return bundled;

    return Image(
      image: uploaded,
      fit: BoxFit.cover,
      alignment: alignment,
      excludeFromSemantics: true,
      // Show the bundled photo while loading and if the upload is unavailable.
      frameBuilder: (context, child, frame, synchronous) =>
          frame == null && !synchronous ? bundled : child,
      errorBuilder: (context, error, stack) => bundled,
    );
  }
}
