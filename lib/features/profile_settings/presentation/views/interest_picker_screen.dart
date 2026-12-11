import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../core/theme/solo_tokens.dart';
import '../../../../shared/state/loadable.dart';
import '../../../../shared/widgets/loadable_view.dart';
import '../../../../shared/widgets/solo_feedback_widgets.dart';
import '../../../trip_planning/domain/trip_models.dart';
import '../view_models/profile_collections_view_model.dart';
import '../../../../core/theme/solo_colors.dart';

/// Pick travel interests from the server's catalogue. Interests feed Connect Me
/// matching, so changes here change who you are matched with.
final class InterestPickerScreen extends StatefulWidget {
  const InterestPickerScreen({
    super.key,
    required this.viewModel,
    required this.loadCatalogue,
  });

  final ProfileCollectionsViewModel viewModel;
  final Future<List<CatalogueItem>> Function() loadCatalogue;

  @override
  State<InterestPickerScreen> createState() => _InterestPickerScreenState();
}

final class _InterestPickerScreenState extends State<InterestPickerScreen> {
  late final Loadable<List<CatalogueItem>> _catalogue = Loadable(
    widget.loadCatalogue,
  );
  Set<String>? _selected;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await widget.viewModel.loadInterests();
      if (!mounted) return;
      setState(
        () => _selected = widget.viewModel.interests
            .map((interest) => interest.interestId)
            .toSet(),
      );
    });
  }

  @override
  void dispose() {
    _catalogue.dispose();
    super.dispose();
  }

  Future<void> _save(List<CatalogueItem> items) async {
    final ids = _selected;
    if (ids == null || _saving) return;

    if (widget.viewModel.interestsStatus != CollectionStatus.ready) {
      await widget.viewModel.loadInterests();
      if (!mounted) return;
      if (widget.viewModel.interestsStatus == CollectionStatus.ready) {
        setState(() => _selected = widget.viewModel.interests
            .map((interest) => interest.interestId)
            .toSet());
      }
      SoloNotice.of(context).show(
        const NoticeMessage(kind: NoticeKind.warning, content: Text('Reloaded interests if available. Please check your selection and try again.')),
      );
      return;
    }
    setState(() => _saving = true);
    final saved = await widget.viewModel.replaceInterests(
      ids.toList(),
      catalogueIds: items.map((item) => item.id),
    );
    if (!mounted) return;
    setState(() => _saving = false);

    if (saved) {
      Navigator.of(context).pop();
    } else {
      SoloNotice.of(context).show(
        NoticeMessage(kind: NoticeKind.error, 
          content: Text(
            widget.viewModel.mutationError?.userMessage ??
                'Unable to save interests.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const AppText('Travel interests')),
      body: SafeArea(
        child: _selected == null
            ? const SoloLoadingIndicator(message: 'Loading your interests...')
            : LoadableView<List<CatalogueItem>>(
                source: _catalogue,
                isEmpty: (items) => items.isEmpty,
                emptyTitle: 'No interests available',
                emptyMessage: 'The interest list is empty right now.',
                builder: (context, items) => ListView(
                  padding: const EdgeInsets.all(SoloDimensions.screenPadding),
                  children: [
                    const Text(
                      'Choose what you enjoy. Connect Me uses this to show how well you match other travelers.',
                    ),
                    const SizedBox(height: SoloSpacing.md),
                    Wrap(
                      spacing: SoloSpacing.sm,
                      runSpacing: SoloSpacing.xs,
                      children: [
                        for (final item in items)
                          FilterChip(
                            label: Text(item.name),
                            selected: _selected!.contains(item.id),
                            selectedColor: SoloColors.surfaceMuted,
                            onSelected: (on) => setState(() {
                              on
                                  ? _selected!.add(item.id)
                                  : _selected!.remove(item.id);
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: SoloSpacing.lg),
                    SoloButton(
                      label: 'Save interests',
                      isLoading: _saving,
                      onPressed: _saving ? null : () => _save(items),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
