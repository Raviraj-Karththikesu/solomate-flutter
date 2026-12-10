import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../shared/widgets/api_image.dart';
import '../../../../core/theme/solo_palette.dart';
import '../../../../core/theme/solo_tokens.dart';
import '../../../../shared/widgets/solo_feedback_widgets.dart';
import '../../domain/entities/profile_details.dart';
import '../view_models/profile_settings_view_model.dart';
import 'profile_editor_view.dart';
import 'emergency_contacts_view.dart';
import 'saved_places_view.dart';
import 'travel_interests_view.dart';
import '../view_models/profile_collections_view_model.dart';
import 'traveler_preferences_view.dart';
import '../../../../core/theme/solo_colors.dart';

/// Profile-first screen. Feature route registration remains lead-owned.
final class ProfileSettingsView extends StatefulWidget {
  const ProfileSettingsView({
    super.key,
    required this.viewModel,
    this.isPreview = false,
    this.collectionsViewModel,
    this.extraSettings = const [],
    this.appBarActions = const [],
  });

  final ProfileSettingsViewModel viewModel;
  final bool isPreview;
  final ProfileCollectionsViewModel? collectionsViewModel;

  /// Extra rows appended to the Settings section by the application shell.
  final List<Widget> extraSettings;

  /// Actions for the app bar (for example sign out), set by the shell.
  final List<Widget> appBarActions;

  @override
  State<ProfileSettingsView> createState() => _ProfileSettingsViewState();
}

final class _ProfileSettingsViewState extends State<ProfileSettingsView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.viewModel.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    return Scaffold(
      appBar: AppBar(
        title: const AppText('My Profile'),
        actions: widget.appBarActions,
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: vm,
          builder: (context, _) {
            switch (vm.status) {
              case ProfileScreenStatus.idle:
              case ProfileScreenStatus.loading:
                return const SoloLoadingIndicator(
                  message: 'Loading your profile...',
                );
              case ProfileScreenStatus.failed:
                final failure = vm.failure;
                return failure == null
                    ? const Center(child: AppText('Profile unavailable.'))
                    : SoloErrorState(failure: failure, onRetry: vm.load);
              case ProfileScreenStatus.missing:
                return _buildMissing(context);
              case ProfileScreenStatus.ready:
                final profile = vm.profile;
                return profile == null
                    ? const Center(child: AppText('Profile unavailable.'))
                    : _buildProfile(context, profile);
            }
          },
        ),
      ),
    );
  }

  Widget _buildMissing(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(SoloSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.account_circle_outlined,
            size: 56,
            color: SoloColors.brand,
          ),
          const SizedBox(height: SoloSpacing.md),
          const Text('Your traveler profile is not set up yet.'),
          const SizedBox(height: SoloSpacing.md),
          SoloButton(label: 'Create profile', onPressed: () => _edit(context)),
        ],
      ),
    ),
  );

  Widget _buildProfile(
    BuildContext context,
    ProfileDetails profile,
  ) => ListView(
    padding: const EdgeInsets.all(SoloSpacing.md),
    children: [
      if (widget.isPreview) ...[
        const Text(
          'DESIGN PREVIEW — no live account or API',
          style: TextStyle(
            color: SoloPalette.warning,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: SoloSpacing.md),
      ],
      Container(
        padding: const EdgeInsets.all(SoloSpacing.lg),
        decoration: BoxDecoration(
          color: SoloColors.surface,
          borderRadius: BorderRadius.circular(SoloRadius.xl),
          border: Border.all(color: SoloColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SoloAvatar(
              name: profile.displayName,
              photoUrl: profile.photoUrl,
              radius: 44,
              backgroundColor: SoloPalette.sage,
              foregroundColor: SoloPalette.forest,
            ),
            const SizedBox(height: SoloSpacing.md),
            Text(
              profile.displayName,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: SoloSpacing.xs),
            Text(
              profile.fullName,
              textAlign: TextAlign.center,
              style: TextStyle(color: SoloColors.textMuted),
            ),
            const SizedBox(height: SoloSpacing.sm),
            if (profile.isEmailVerified)
              const Chip(
                label: AppText('Email verified'),
                avatar: Icon(Icons.verified_outlined, size: 18),
              ),
            const SizedBox(height: SoloSpacing.sm),
            Text(
              [
                profile.city,
                profile.countryCode,
              ].where((s) => s != null && s.isNotEmpty).join(' · '),
            ),
            if ((profile.bio ?? '').isNotEmpty) ...[
              const SizedBox(height: SoloSpacing.md),
              Text(profile.bio!, textAlign: TextAlign.center),
            ],
            const SizedBox(height: SoloSpacing.lg),
            SoloButton(label: 'Edit profile', onPressed: () => _edit(context)),
          ],
        ),
      ),
      const SizedBox(height: SoloSpacing.lg),
      if (widget.collectionsViewModel != null) ...[
        AppText(
          'My travel tools',
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: SoloSpacing.sm),
        Card(
          child: ListTile(
            leading: Icon(
              Icons.contact_emergency_outlined,
              color: SoloColors.brand,
            ),
            title: const AppText('Emergency contacts'),
            subtitle: const AppText('Manage your trusted contacts'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => EmergencyContactsView(
                  viewModel: widget.collectionsViewModel!,
                  allowMutations: !widget.isPreview,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: SoloSpacing.sm),
        Card(
          child: ListTile(
            leading: const Icon(
              Icons.bookmarks_outlined,
              color: SoloPalette.forest,
            ),
            title: const AppText('Saved places'),
            subtitle: const Text('View your saved attractions'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    SavedPlacesView(viewModel: widget.collectionsViewModel!),
              ),
            ),
          ),
        ),
        const SizedBox(height: SoloSpacing.sm),
        Card(
          child: ListTile(
            leading: const Icon(
              Icons.interests_outlined,
              color: SoloPalette.forest,
            ),
            title: const AppText('Travel interests'),
            subtitle: const Text('Review your saved interests'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => TravelInterestsView(
                  viewModel: widget.collectionsViewModel!,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: SoloSpacing.lg),
      ],

      AppText(
        'Settings',
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: SoloSpacing.sm),
      Card(
        child: ListTile(
          leading: const Icon(Icons.tune, color: SoloPalette.forest),
          title: const AppText('Language & appearance'),
          subtitle: const AppText('Save your preferences'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  TravelerPreferencesView(viewModel: widget.viewModel),
            ),
          ),
        ),
      ),
      const SizedBox(height: SoloSpacing.sm),
      Card(
        child: ListTile(
          leading: Icon(Icons.lock_outline, color: SoloColors.brand),
          title: Text('Privacy & account'),
          subtitle: Text('Additional controls require approved integration'),
        ),
      ),
      ...widget.extraSettings,
    ],
  );

  Future<void> _edit(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProfileEditorView(viewModel: widget.viewModel),
      ),
    );
  }
}
