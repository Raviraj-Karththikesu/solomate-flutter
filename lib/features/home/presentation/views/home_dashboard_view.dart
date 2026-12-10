import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

import '../../../../core/theme/solo_palette.dart';
import '../../../../core/theme/solo_tokens.dart';
import '../../../../shared/widgets/solo_feedback_widgets.dart';
import '../../domain/entities/home_dashboard.dart';
import '../view_models/home_dashboard_view_model.dart';
import '../widgets/home_journey_hero.dart';

/// Feature-only view. Shared navigation and root routing remain lead-owned.
/// Optional callbacks only appear when an approved route has been wired.
final class HomeDashboardView extends StatefulWidget {
  const HomeDashboardView({
    super.key,
    required this.viewModel,
    this.onOpenTrips,
    this.onOpenProfile,
    this.onOpenNotifications,
    this.onOpenMessages,
    this.unreadNotifications = 0,
    this.footer,
    this.isPreview = false,
  });

  final HomeDashboardViewModel viewModel;
  final VoidCallback? onOpenTrips;
  final VoidCallback? onOpenProfile;

  /// Header actions (HOME-J09): the notification bell and the messages entry.
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onOpenMessages;
  final int unreadNotifications;

  /// Extra content shown under the upcoming trips (for example Explore).
  final Widget? footer;
  final bool isPreview;

  @override
  State<HomeDashboardView> createState() => _HomeDashboardViewState();
}

final class _HomeDashboardViewState extends State<HomeDashboardView> {
  @override
  void initState() {
    super.initState();
    _scheduleLoad();
  }

  @override
  void didUpdateWidget(covariant HomeDashboardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.viewModel, widget.viewModel)) _scheduleLoad();
  }

  void _scheduleLoad() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.viewModel.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SoloPalette.cream,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.viewModel,
          builder: (context, _) {
            final viewModel = widget.viewModel;
            switch (viewModel.status) {
              case HomeLoadStatus.idle:
              case HomeLoadStatus.loading:
                return const SoloLoadingIndicator(
                  message: 'Loading your home...',
                );
              case HomeLoadStatus.failed:
                return SoloErrorState(
                  failure: viewModel.failure!,
                  onRetry: viewModel.load,
                );
              case HomeLoadStatus.ready:
                return _DashboardBody(
                  dashboard: viewModel.dashboard!,
                  onRefresh: viewModel.load,
                  onOpenTrips: widget.onOpenTrips,
                  onOpenProfile: widget.onOpenProfile,
                  onOpenNotifications: widget.onOpenNotifications,
                  onOpenMessages: widget.onOpenMessages,
                  unreadNotifications: widget.unreadNotifications,
                  footer: widget.footer,
                  isPreview: widget.isPreview,
                );
            }
          },
        ),
      ),
    );
  }
}

final class _DashboardBody extends StatelessWidget {
  const _DashboardBody({
    required this.dashboard,
    required this.onRefresh,
    required this.isPreview,
    this.onOpenTrips,
    this.onOpenProfile,
    this.onOpenNotifications,
    this.onOpenMessages,
    this.unreadNotifications = 0,
    this.footer,
  });

  final HomeDashboard dashboard;
  final Future<void> Function() onRefresh;
  final VoidCallback? onOpenTrips;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onOpenMessages;
  final int unreadNotifications;
  final Widget? footer;
  final bool isPreview;

  @override
  Widget build(BuildContext context) {
    final name = dashboard.traveler.fullName;
    final firstName = name.trim().split(RegExp(r'\s+')).first;
    final textTheme = Theme.of(context).textTheme;

    return RefreshIndicator(
      onRefresh: onRefresh,
      color: SoloPalette.forest,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          SoloDimensions.screenPadding,
          SoloSpacing.md,
          SoloDimensions.screenPadding,
          SoloSpacing.xxl,
        ),
        children: [
          if (isPreview) ...[
            Container(
              key: const Key('home-preview-label'),
              padding: const EdgeInsets.all(SoloSpacing.sm),
              decoration: BoxDecoration(
                color: SoloPalette.warningSurface,
                borderRadius: BorderRadius.circular(SoloRadius.md),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 18,
                    color: SoloPalette.warning,
                  ),
                  SizedBox(width: SoloSpacing.sm),
                  Expanded(
                    child: Text(
                      'Design preview — no live authentication or API',
                      style: TextStyle(
                        color: SoloPalette.warning,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: SoloSpacing.md),
          ],
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: SoloPalette.forest,
                  borderRadius: BorderRadius.circular(SoloRadius.md),
                ),
                child: const Icon(
                  Icons.explore_outlined,
                  color: SoloPalette.lime,
                ),
              ),
              const SizedBox(width: SoloSpacing.sm),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SoloMate',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: SoloPalette.darkForest,
                        letterSpacing: -.3,
                      ),
                    ),
                    Text(
                      'YOUR TRAVEL COMPANION',
                      style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w700,
                        color: SoloPalette.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
              if (onOpenMessages != null)
                IconButton(
                  key: const Key('home-messages'),
                  tooltip: 'Messages',
                  onPressed: onOpenMessages,
                  icon: const Icon(Icons.chat_bubble_outline),
                ),
              if (onOpenNotifications != null)
                IconButton(
                  key: const Key('home-bell'),
                  tooltip: unreadNotifications > 0
                      ? 'Notifications, $unreadNotifications unread'
                      : 'Notifications',
                  onPressed: onOpenNotifications,
                  icon: Badge(
                    isLabelVisible: unreadNotifications > 0,
                    label: Text(
                      unreadNotifications > 9 ? '9+' : '$unreadNotifications',
                    ),
                    child: const Icon(Icons.notifications_none),
                  ),
                ),
              if (onOpenProfile != null)
                IconButton.filledTonal(
                  tooltip: 'Open profile',
                  onPressed: onOpenProfile,
                  icon: const Icon(Icons.person_outline),
                )
              else
                CircleAvatar(
                  backgroundColor: SoloPalette.sage,
                  foregroundColor: SoloPalette.forest,
                  child: Text(
                    firstName.substring(0, 1).toUpperCase(),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
            ],
          ),
          const SizedBox(height: SoloSpacing.xl),
          AppText(
            'Welcome back,',
            style: textTheme.bodyMedium?.copyWith(color: SoloPalette.mutedText),
          ),
          const SizedBox(height: SoloSpacing.xs),
          Text(
            '$firstName!',
            key: const Key('home-traveler-greeting'),
            style: textTheme.headlineMedium?.copyWith(
              fontSize: 30,
              letterSpacing: -.8,
              fontWeight: FontWeight.w800,
              color: SoloPalette.darkForest,
            ),
          ),
          const SizedBox(height: SoloSpacing.lg),
          const HomeJourneyHero(),
          const SizedBox(height: SoloSpacing.xl),
          Row(
            children: [
              Expanded(
                child: AppText(
                  'Your upcoming trips',
                  style: textTheme.titleLarge?.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: SoloPalette.darkForest,
                  ),
                ),
              ),
              if (onOpenTrips != null)
                TextButton.icon(
                  onPressed: onOpenTrips,
                  label: const AppText('View trips'),
                  icon: const Icon(Icons.arrow_forward, size: 17),
                ),
            ],
          ),
          const SizedBox(height: SoloSpacing.md),
          _UpcomingTripsSection(trips: dashboard.upcomingTrips),
          if (footer != null) ...[
            const SizedBox(height: SoloSpacing.xl),
            footer!,
          ],
          const SizedBox(height: SoloSpacing.xl),
          Container(
            padding: const EdgeInsets.all(SoloSpacing.md),
            decoration: BoxDecoration(
              color: SoloPalette.sage,
              borderRadius: BorderRadius.circular(SoloRadius.lg),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.shield_outlined,
                  color: SoloPalette.forest,
                  size: 26,
                ),
                SizedBox(width: SoloSpacing.md),
                Expanded(
                  child: Text(
                    'Plan thoughtfully. Travel confidently.',
                    style: TextStyle(
                      color: SoloPalette.darkForest,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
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

final class _UpcomingTripsSection extends StatelessWidget {
  const _UpcomingTripsSection({required this.trips});

  final List<HomeUpcomingTrip>? trips;

  @override
  Widget build(BuildContext context) {
    final upcoming = trips;
    if (upcoming == null) {
      return const _TripStatusCard(
        key: Key('home-trips-unavailable'),
        icon: Icons.route_outlined,
        title: 'Trip summary not available yet',
        message:
            'Your upcoming trips will appear when Trip Planning is connected.',
      );
    }
    if (upcoming.isEmpty) {
      return const _TripStatusCard(
        key: Key('home-trips-empty'),
        icon: Icons.luggage_outlined,
        title: 'No upcoming trips yet',
        message: 'Your next adventure will appear here once it is planned.',
      );
    }
    return Column(
      key: const Key('home-trips-list'),
      children: [
        for (final trip in upcoming) ...[
          _TripSummaryCard(trip: trip),
          const SizedBox(height: SoloSpacing.sm),
        ],
      ],
    );
  }
}

final class _TripStatusCard extends StatelessWidget {
  const _TripStatusCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(SoloSpacing.lg),
      decoration: BoxDecoration(
        color: SoloPalette.white,
        border: Border.all(color: SoloPalette.border),
        borderRadius: BorderRadius.circular(SoloRadius.xl),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(SoloSpacing.md),
            decoration: const BoxDecoration(
              color: SoloPalette.sage,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: SoloPalette.forest, size: 28),
          ),
          const SizedBox(height: SoloSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(height: SoloSpacing.sm),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              color: SoloPalette.mutedText,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

final class _TripSummaryCard extends StatelessWidget {
  const _TripSummaryCard({required this.trip});

  final HomeUpcomingTrip trip;

  static const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String _date(DateTime date) =>
      '${months[date.month - 1]} ${date.day}, ${date.year}';

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(SoloSpacing.md),
      decoration: BoxDecoration(
        color: SoloPalette.white,
        border: Border.all(color: SoloPalette.border),
        borderRadius: BorderRadius.circular(SoloRadius.lg),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: SoloPalette.sage,
              borderRadius: BorderRadius.circular(SoloRadius.md),
            ),
            child: const Icon(
              Icons.landscape_outlined,
              color: SoloPalette.forest,
            ),
          ),
          const SizedBox(width: SoloSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trip.tripName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: SoloSpacing.xs),
                Text(
                  '${_date(trip.startDate)} – ${_date(trip.endDate)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: SoloPalette.mutedText,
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
