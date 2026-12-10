import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../core/theme/solo_palette.dart';
import '../../../../core/theme/solo_tokens.dart';
import '../view_models/profile_collections_view_model.dart';
import 'emergency_contacts_view.dart';
import 'saved_places_view.dart';
import 'travel_interests_view.dart';
import '../../../../core/theme/solo_colors.dart';

/// Feature-local navigation. Shared app router and bottom navigation remain lead-owned.
final class ProfileCollectionsHubView extends StatelessWidget {
  const ProfileCollectionsHubView({
    super.key,
    required this.viewModel,
    this.isPreview = false,
  });

  final ProfileCollectionsViewModel viewModel;
  final bool isPreview;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('My travel profile')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(SoloSpacing.md),
        children: [
          if (isPreview) ...[
            const Text(
              'DESIGN PREVIEW — no live account or API',
              style: TextStyle(
                color: SoloPalette.warning,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: SoloSpacing.md),
          ],
          Card(
            child: ListTile(
              leading: Icon(
                Icons.contact_emergency_outlined,
                color: SoloColors.brand,
              ),
              title: const AppText('Emergency contacts'),
              subtitle: const Text('View and manage your trusted contacts'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => EmergencyContactsView(
                    viewModel: viewModel,
                    allowMutations: !isPreview,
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
              subtitle: const Text(
                'View saved attractions and remove bookmarks',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SavedPlacesView(viewModel: viewModel),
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
              subtitle: const Text('Review existing interest selections'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TravelInterestsView(viewModel: viewModel),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
