import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../core/theme/solo_tokens.dart';
import '../../../../shared/widgets/solo_feedback_widgets.dart';
import '../view_models/profile_collections_view_model.dart';
import '../../../../core/theme/solo_colors.dart';

final class TravelInterestsView extends StatefulWidget {
  const TravelInterestsView({super.key, required this.viewModel});
  final ProfileCollectionsViewModel viewModel;

  @override
  State<TravelInterestsView> createState() => _TravelInterestsViewState();
}

final class _TravelInterestsViewState extends State<TravelInterestsView> {
  Set<String>? _selected;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await widget.viewModel.loadInterests();
      if (!mounted ||
          widget.viewModel.interestsStatus != CollectionStatus.ready) {
        return;
      }
      setState(
        () => _selected = widget.viewModel.interests
            .map((interest) => interest.interestId)
            .toSet(),
      );
    });
  }

  Future<void> _save() async {
    final ids = _selected;
    if (ids == null) return;
    final saved = await widget.viewModel.replaceInterests(ids.toList());
    if (!mounted) return;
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Travel interests')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: widget.viewModel,
        builder: (context, _) {
          final vm = widget.viewModel;
          if (vm.interestsStatus == CollectionStatus.idle ||
              vm.interestsStatus == CollectionStatus.loading) {
            return const SoloLoadingIndicator(
              message: 'Loading travel interests...',
            );
          }
          if (vm.interestsStatus == CollectionStatus.failed) {
            return SoloErrorState(
              failure: vm.interestsError!,
              onRetry: vm.loadInterests,
            );
          }
          final initial = vm.interests
              .map((interest) => interest.interestId)
              .toSet();
          final selected = _selected ?? initial;
          final modified =
              !selected.containsAll(initial) || !initial.containsAll(selected);
          return ListView(
            padding: const EdgeInsets.all(SoloSpacing.md),
            children: [
              AppText(
                'Your saved interests',
                style: TextStyle(
                  color: SoloColors.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: SoloSpacing.sm),
              Text(
                'You can remove existing interests here. Adding new interests will be available when the approved interests catalogue is connected.',
                style: TextStyle(color: SoloColors.textMuted),
              ),
              const SizedBox(height: SoloSpacing.md),
              if (vm.interests.isEmpty)
                const SoloEmptyState(
                  title: 'No saved interests',
                  message: 'There are no selected interests on this account.',
                ),
              for (final interest in vm.interests)
                Card(
                  child: CheckboxListTile(
                    value: selected.contains(interest.interestId),
                    title: Text(interest.name),
                    onChanged: vm.busy
                        ? null
                        : (checked) {
                            setState(() {
                              _selected = {...selected};
                              if (checked == true) {
                                _selected!.add(interest.interestId);
                              } else {
                                _selected!.remove(interest.interestId);
                              }
                            });
                          },
                  ),
                ),
              if (modified) ...[
                const SizedBox(height: SoloSpacing.lg),
                SoloButton(
                  label: 'Save interests',
                  onPressed: vm.busy ? null : _save,
                  isLoading: vm.busy,
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}
