import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../widgets/help_me_search_header.dart';
import '../widgets/help_me_search_radar.dart';
import '../../../../core/theme/solo_colors.dart';

class HelpMeSearchingScreen extends StatelessWidget {
  const HelpMeSearchingScreen({super.key, this.onCancel, this.live = false});

  final VoidCallback? onCancel;

  /// True when this shows a real request; the preview wording is replaced.
  final bool live;

  static const forest = Color(0xFF073F2C);
  static const green = Color(0xFF00A65A);
  static const mint = Color(0xFFE4F6EC);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SoloColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HelpMeSearchHeader(
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFEFA),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x18073F2C),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.radar, color: green, size: 34),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const AppText(
                                  'Finding your helper...',
                                  style: TextStyle(
                                    fontSize: 21,
                                    color: forest,
                                    fontWeight: FontWeight.w900,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  live
                                      ? 'We are asking eligible travelers near you.'
                                      : 'Nearby assistance search preview.',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF53636A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      const HelpMeSearchRadar(),
                      const SizedBox(height: 7),
                      _searchInformation(),
                      const SizedBox(height: 10),
                      _progressItem(
                        icon: Icons.check_circle_outline,
                        title: 'Help Request Created',
                        subtitle: live
                            ? 'Your request was sent.'
                            : 'Awaiting backend connection.',
                      ),
                      const SizedBox(height: 5),
                      _progressItem(
                        icon: Icons.radar,
                        title: 'Finding Nearby Helpers',
                        subtitle: live
                            ? 'Looking for nearby helpers now.'
                            : 'Live search is not connected.',
                        highlighted: true,
                      ),
                      const SizedBox(height: 5),
                      _progressItem(
                        icon: Icons.radio_button_unchecked,
                        title: 'Waiting for Acceptance',
                        subtitle: 'Awaiting a real helper response.',
                      ),
                      const SizedBox(height: 11),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: forest,
                          minimumSize: const Size.fromHeight(50),
                          side: const BorderSide(color: green, width: 1.5),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed:
                            onCancel ?? () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.close_rounded),
                        label: const AppText(
                          'Cancel Request',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchInformation() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: mint,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          _metric(Icons.location_on_outlined, 'Search Radius'),
          _metric(Icons.groups_outlined, 'Available Helpers'),
          _metric(Icons.access_time_rounded, 'Estimated Time'),
        ],
      ),
    );
  }

  Widget _metric(IconData icon, String title) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: green, size: 26),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: forest,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '--',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: forest,
            ),
          ),
        ],
      ),
    );
  }

  Widget _progressItem({
    required IconData icon,
    required String title,
    required String subtitle,
    bool highlighted = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: highlighted ? mint : Colors.transparent,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(icon, color: highlighted ? green : Colors.blueGrey, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: forest,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF53636A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
