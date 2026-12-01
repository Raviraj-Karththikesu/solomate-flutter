import 'dart:async';

import 'package:flutter/material.dart';

import '../core/auth/solo_session_scope.dart';
import '../core/routing/solo_router.dart';
import '../core/theme/solo_palette.dart';
import '../features/connect_me/infrastructure/connect_me_api_repository.dart';
import '../features/connect_me/presentation/chat_inbox_view.dart';
import '../features/connect_me/presentation/connect_me_tab.dart';
import '../features/help_me/infrastructure/help_me_api_repository.dart';
import '../features/help_me/presentation/help_me_tab.dart';
import '../features/home/application/use_cases/get_home_dashboard.dart';
import '../features/home/infrastructure/repositories/home_dashboard_api_repository.dart';
import '../features/home/presentation/view_models/home_dashboard_view_model.dart';
import '../features/home/presentation/views/home_dashboard_view.dart';
import '../features/home/presentation/widgets/home_explore_section.dart';
import '../features/permissions_notifications/infrastructure/notifications_api_repository.dart';
import '../features/permissions_notifications/presentation/notifications_screen.dart';
import '../features/profile_settings/application/use_cases/profile_collections_use_cases.dart';
import '../features/profile_settings/application/use_cases/profile_settings_use_cases.dart';
import '../features/profile_settings/infrastructure/repositories/profile_collections_api_repository.dart';
import '../features/profile_settings/infrastructure/repositories/profile_settings_api_repository.dart';
import '../features/profile_settings/presentation/view_models/profile_collections_view_model.dart';
import '../features/profile_settings/presentation/view_models/profile_settings_view_model.dart';
import '../features/profile_settings/presentation/views/interest_picker_screen.dart';
import '../features/profile_settings/presentation/views/profile_settings_view.dart';
import '../features/trip_planning/infrastructure/trip_planning_api_repository.dart';
import '../features/trip_planning/presentation/trips_tab.dart';
import '../shared/widgets/solo_navigation_bar.dart';
import 'solo_services_scope.dart';

/// The signed-in traveler experience: Home, Trips, Connect Me, HelpMe and
/// Profile behind the shared navigation bar. Every feature uses the one
/// protected [ApiClient] owned by the application services.
final class SoloShell extends StatefulWidget {
  const SoloShell({
    super.key,
    this.initialRoute = SoloRoutes.home,
    required this.onSignOut,
  });

  final String initialRoute;

  /// Ends the session and returns to sign-in.
  final VoidCallback onSignOut;

  @override
  State<SoloShell> createState() => _SoloShellState();
}

final class _SoloShellState extends State<SoloShell> {
  static const _routes = [
    SoloRoutes.home,
    SoloRoutes.tripPlanning,
    SoloRoutes.connectMe,
    SoloRoutes.helpMe,
    SoloRoutes.profileSettings,
  ];

  late String _route = _routes.contains(widget.initialRoute)
      ? widget.initialRoute
      : SoloRoutes.home;
  final Set<String> _visited = {};
  bool _ready = false;

  late TripPlanningApiRepository _trips;
  late ConnectMeApiRepository _connect;
  late HelpMeApiRepository _help;
  late NotificationsApiRepository _notifications;
  late ProfileCollectionsApiRepository _collections;
  late HomeDashboardViewModel _home;
  late ProfileSettingsViewModel _profile;
  late ProfileCollectionsViewModel _profileCollections;

  int _unread = 0;
  Timer? _unreadTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;

    final api = SoloServicesScope.of(context).protectedApi;
    _trips = TripPlanningApiRepository(api);
    _connect = ConnectMeApiRepository(api);
    _help = HelpMeApiRepository(api);
    _notifications = NotificationsApiRepository(api);
    _collections = ProfileCollectionsApiRepository(api);
    _home = HomeDashboardViewModel(
      GetHomeDashboard(HomeDashboardApiRepository(api)),
    );
    _profile = ProfileSettingsViewModel(
      ProfileSettingsUseCases(ProfileSettingsApiRepository(api)),
    );
    _profileCollections = ProfileCollectionsViewModel(
      ProfileCollectionsUseCases(_collections),
    );

    _visited.add(_route);
    _refreshUnread();
    _unreadTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _refreshUnread(),
    );
  }

  @override
  void dispose() {
    _unreadTimer?.cancel();
    if (_ready) {
      _home.dispose();
      _profile.dispose();
      _profileCollections.dispose();
    }
    super.dispose();
  }

  Future<void> _refreshUnread() async {
    try {
      final count = await _notifications.unreadCount();
      if (mounted && count != _unread) setState(() => _unread = count);
    } on Object {
      // The bell simply keeps its last count.
    }
  }

  void _go(String route) {
    setState(() {
      _route = route;
      _visited.add(route);
    });
  }

  String get _myUserId => SoloSessionScope.of(context).identity?.userId ?? '';

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationsScreen(
          repository: _notifications,
          onOpenTarget: (type, _) {
            final lower = type.toLowerCase();

            if (lower.contains('help')) {
              _go(SoloRoutes.helpMe);
            } else if (lower.contains('message') || lower.contains('chat')) {
              _openMessages();
            } else {
              _go(SoloRoutes.connectMe);
            }
          },
        ),
      ),
    );
    if (mounted) await _refreshUnread();
  }

  Future<void> _openMessages() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          ChatInboxScreen(repository: _connect, myUserId: _myUserId),
    ),
  );

  Widget _tab(String route) {
    if (!_visited.contains(route)) return const SizedBox.shrink();

    switch (route) {
      case SoloRoutes.home:
        return HomeDashboardView(
          viewModel: _home,
          onOpenTrips: () => _go(SoloRoutes.tripPlanning),
          onOpenProfile: () => _go(SoloRoutes.profileSettings),
          onOpenNotifications: _openNotifications,
          onOpenMessages: _openMessages,
          unreadNotifications: _unread,
          footer: HomeExploreSection(trips: _trips, profile: _collections),
        );
      case SoloRoutes.tripPlanning:
        return TripsTab(repository: _trips);
      case SoloRoutes.connectMe:
        return ConnectMeTab(repository: _connect, myUserId: _myUserId);
      case SoloRoutes.helpMe:
        return HelpMeTab(repository: _help);
      default:
        return ProfileSettingsView(
          viewModel: _profile,
          collectionsViewModel: _profileCollections,
          appBarActions: [
            TextButton(
              key: const Key('profile_sign_out'),
              onPressed: widget.onSignOut,
              child: const Text('Sign out'),
            ),
          ],
          extraSettings: [
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.interests_outlined,
                  color: SoloPalette.forest,
                ),
                title: const Text('Choose travel interests'),
                subtitle: const Text('Used to match you with other travelers'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => InterestPickerScreen(
                      viewModel: _profileCollections,
                      loadCatalogue: _trips.interests,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.notifications_outlined,
                  color: SoloPalette.forest,
                ),
                title: const Text('Notifications'),
                subtitle: const Text('Inbox and alert preferences'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _openNotifications,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.logout, color: SoloPalette.forest),
                title: const Text('Sign out'),
                onTap: widget.onSignOut,
              ),
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final index = _routes.indexOf(_route);

    return Scaffold(
      body: IndexedStack(
        index: index,
        children: [for (final route in _routes) _tab(route)],
      ),
      bottomNavigationBar: SoloNavigationBar(
        selectedRoute: _route,
        availableRoutes: _routes.toSet(),
        onNavigate: _go,
      ),
    );
  }
}
