import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../trip_planning/presentation/place_detail_screen.dart';
import '../../domain/entities/home_dashboard.dart';
import '../view_models/home_dashboard_view_model.dart';
import '../../../../core/theme/solo_colors.dart';

/// Only mounted Home cards load photos. No per-poll photo fetching or storage.
final class HomeTripCoverView extends StatefulWidget {
  const HomeTripCoverView({super.key, required this.tripId, required this.viewModel});
  final String tripId;
  final HomeDashboardViewModel viewModel;

  @override
  State<HomeTripCoverView> createState() => _HomeTripCoverViewState();
}

final class _HomeTripCoverViewState extends State<HomeTripCoverView> {
  late Future<HomeTripCover?> _cover = widget.viewModel.loadTripCover(widget.tripId);

  @override
  void didUpdateWidget(covariant HomeTripCoverView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tripId != widget.tripId || oldWidget.viewModel != widget.viewModel) {
      _cover = widget.viewModel.loadTripCover(widget.tripId);
    }
  }

  Widget _placeholder({bool loading = false}) => ColoredBox(
    color: const Color(0xFFE0F1E9),
    child: Center(child: loading
      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
      : Icon(Icons.landscape_outlined, color: SoloColors.brand, size: 30)),
  );

  Widget _frame(Widget child) => ClipRRect(
    borderRadius: BorderRadius.circular(11),
    child: SizedBox(width: double.infinity, height: 82, child: child),
  );

  Widget _credit(BuildContext context, Map<String, Object?> row) {
    final name = row['provider'] ?? row['displayName'];
    if (name is! String || name.trim().isEmpty) return const SizedBox.shrink();
    final link = row['providerUri'] ?? row['uri'];
    final uri = link is String ? Uri.tryParse(link) : null;
    final label = Text(name, style: const TextStyle(fontSize: 10));
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
      ? InkWell(onTap: () => openTripLink(context, uri), child: label) : label;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<HomeTripCover?>(
    future: _cover,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return _frame(_placeholder(loading: true));
      }
      final cover = snapshot.data;
      if (cover == null || snapshot.hasError) {
        return Column(mainAxisSize: MainAxisSize.min, children: [
          _frame(_placeholder()),
          TextButton(onPressed: () => setState(() {
            _cover = widget.viewModel.loadTripCover(widget.tripId);
          }), style: TextButton.styleFrom(padding: EdgeInsets.zero,
            minimumSize: const Size(0, 26), visualDensity: VisualDensity.compact),
            child: const AppText('Retry photo', style: TextStyle(fontSize: 10))),
        ]);
      }
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _frame(Image.network(cover.photoUri, fit: BoxFit.cover,
            semanticLabel: cover.placeName,
            webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
            errorBuilder: (_, _, _) => _placeholder())),
          const Text('Google Maps', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
          for (final row in cover.credits) _credit(context, row),
        ],
      );
    },
  );
}
