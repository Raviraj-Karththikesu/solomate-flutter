import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../core/errors/api_failure.dart';

import '../domain/trip_models.dart';
import '../infrastructure/trip_planning_api_repository.dart';
import 'place_detail_screen.dart';
import 'trip_ui.dart';

/// Loads one immediate-use photo per mounted nearby catalogue card. No GPS,
/// API key, or provider photo data is stored by this widget.
class NearbyAttractionPhoto extends StatefulWidget {
  const NearbyAttractionPhoto({super.key, required this.repository,
    required this.place, this.asset, this.height = 82, this.radius = 11});
  final TripPlanningApiRepository repository;
  final Attraction place;
  final String? asset;
  final double height;
  final double radius;

  @override
  State<NearbyAttractionPhoto> createState() => _NearbyAttractionPhotoState();
}

class _NearbyAttractionPhotoState extends State<NearbyAttractionPhoto> {
  late Future<Map<String, Object?>?> _photo;

  @override
  void initState() {
    super.initState();
    _photo = _load();
  }

  @override
  void didUpdateWidget(covariant NearbyAttractionPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.place.attractionId != widget.place.attractionId ||
        oldWidget.repository != widget.repository) {
      _photo = _load();
    }
  }

  Future<Map<String, Object?>?> _load() async {
    try {
      return await widget.repository.cataloguePhoto(widget.place.attractionId);
    } on ApiFailure catch (failure) {
      final payload = failure.payload;
      final raw = payload is Map ? payload['photoCode'] : null;
      final code = raw is String && RegExp(r'^[A-Z_]{1,40}$').hasMatch(raw)
          ? raw : 'NO_PHOTO_CODE';
      debugPrint('SoloMate nearby photo: HTTP ${failure.statusCode}, $code');
      return null;
    } on Object catch (error) {
      debugPrint('SoloMate nearby photo: ${error.runtimeType}');
      return null;
    }
  }

  Widget _placeholder() => const ColoredBox(
    color: tripMint,
    child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.landscape_outlined, color: tripGreen, size: 25),
      AppText('Photo unavailable', textAlign: TextAlign.center,
        style: TextStyle(fontSize: 10)),
    ])),
  );

  Widget _fallback() => widget.asset == null ? _placeholder() : Image.asset(
    widget.asset!, fit: BoxFit.cover,
    errorBuilder: (_, _, _) => _placeholder(),
  );

  Widget _frame(Widget child) => ClipRRect(
    borderRadius: BorderRadius.circular(widget.radius),
    child: SizedBox(width: double.infinity, height: widget.height, child: child),
  );

  List<Map<String, Object?>> _rows(Object? value) => value is List
      ? value.whereType<Map>().map((row) => Map<String, Object?>.from(row)).toList()
      : const [];

  Widget _credit(Map<String, Object?> row) {
    final name = row['provider'] ?? row['displayName'];
    if (name is! String || name.trim().isEmpty) return const SizedBox.shrink();
    final link = row['providerUri'] ?? row['uri'];
    final uri = link is String ? Uri.tryParse(link) : null;
    final validLink = uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
    final label = Text(name, style: TextStyle(fontSize: 10,
      decoration: validLink ? TextDecoration.underline : null));
    return validLink ? InkWell(onTap: () => openTripLink(context, uri!), child: label) : label;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, Object?>?>(
    future: _photo,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return _frame(const ColoredBox(color: tripMint, child: Center(
          child: SizedBox(width: 22, height: 22,
            child: CircularProgressIndicator(strokeWidth: 2)),
        )));
      }
      final data = snapshot.data;
      final value = data?['photoUri'];
      final uri = value is String ? Uri.tryParse(value) : null;
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        if (data != null) debugPrint('SoloMate nearby photo: INVALID_PHOTO_URI');
        return Column(mainAxisSize: MainAxisSize.min, children: [
          _frame(_fallback()),
          TextButton(onPressed: () => setState(() => _photo = _load()),
            style: TextButton.styleFrom(padding: EdgeInsets.zero,
              minimumSize: const Size(0, 24), visualDensity: VisualDensity.compact),
            child: const AppText('Retry photo', style: TextStyle(fontSize: 10))),
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min, children: [
          _frame(Image.network(uri.toString(), fit: BoxFit.cover,
            webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
            errorBuilder: (_, error, _) {
              debugPrint('SoloMate nearby photo: IMAGE_LOAD_FAILED ${error.runtimeType}');
              return _placeholder();
            })),
          const Text('Google Maps', style: TextStyle(fontSize: 10,
            fontWeight: FontWeight.w600)),
          for (final row in [..._rows(data?['authors']), ..._rows(data?['attributions'])])
            _credit(row),
        ]);
    },
  );
}
