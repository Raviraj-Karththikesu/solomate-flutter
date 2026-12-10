import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../core/theme/solo_tokens.dart';
import '../../../../shared/widgets/solo_feedback_widgets.dart';
import '../view_models/profile_collections_view_model.dart';
import '../../../../core/theme/solo_colors.dart';

final class SavedPlacesView extends StatefulWidget {
  const SavedPlacesView({super.key, required this.viewModel});
  final ProfileCollectionsViewModel viewModel;

  @override
  State<SavedPlacesView> createState() => _SavedPlacesViewState();
}

final class _SavedPlacesViewState extends State<SavedPlacesView> {
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.viewModel.loadSavedPlaces();
    });
  }

  Future<void> _remove(String id, String name) async {
    final confirmed = await showSoloConfirmationDialog(
      context: context,
      title: 'Remove saved place?',
      message: 'Remove $name from your saved places?',
      confirmLabel: 'Remove',
    );
    if (!confirmed || !mounted) return;
    final success = await widget.viewModel.removeSavedPlace(id);
    if (!mounted || success) return;
    SoloNotice.of(context).show(
      NoticeMessage(kind: NoticeKind.error, 
        content: Text(
          widget.viewModel.mutationError?.userMessage ??
              'Unable to remove place.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Saved places')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: widget.viewModel,
        builder: (context, _) {
          final vm = widget.viewModel;
          if (vm.placesStatus == CollectionStatus.idle ||
              vm.placesStatus == CollectionStatus.loading) {
            return const SoloLoadingIndicator(
              message: 'Loading saved places...',
            );
          }
          if (vm.placesStatus == CollectionStatus.failed) {
            return SoloErrorState(
              failure: vm.placesError!,
              onRetry: vm.loadSavedPlaces,
            );
          }
          final matches = vm.savedPlaces
              .where(
                (place) =>
                    place.name.toLowerCase().contains(_query.toLowerCase()),
              )
              .toList();
          return ListView(
            padding: const EdgeInsets.all(SoloSpacing.md),
            children: [
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  label: AppText('Search saved places'),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: SoloSpacing.md),
              if (vm.savedPlaces.isEmpty)
                const SoloEmptyState(
                  title: 'Nothing saved yet',
                  message: 'Places saved through approved Trip Planning will appear here.',
                ),
              if (vm.savedPlaces.isNotEmpty && matches.isEmpty)
                const SoloEmptyState(
                  title: 'No matches',
                  message: 'Try a different search.',
                ),
              for (final place in matches)
                Padding(
                  padding: const EdgeInsets.only(bottom: SoloSpacing.sm),
                  child: Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(
                            Icons.place_outlined,
                            color: SoloColors.brand,
                          ),
                          title: Text(place.name),
                          subtitle: Text(
                            place.description?.trim().isNotEmpty == true
                                ? place.description!
                                : (place.isActive
                                      ? 'Saved attraction'
                                      : 'Currently unavailable'),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            icon: const Icon(Icons.bookmark_remove_outlined),
                            label: const AppText('Remove'),
                            onPressed: vm.busy
                                ? null
                                : () => _remove(place.attractionId, place.name),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}
