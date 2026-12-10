import 'dart:async';

import 'package:flutter/material.dart';

import '../core/auth/solo_session_scope.dart';
import '../core/auth/session_store.dart';
import '../core/network/api_client.dart';
import '../core/routing/solo_router.dart';
import '../core/theme/theme_controller.dart';
import '../core/localization/app_language.dart';
import '../features/connect_me/infrastructure/connect_me_api_repository.dart';
import '../features/connect_me/presentation/chat_inbox_view.dart';
import '../features/connect_me/presentation/chat_screen.dart';
import '../features/connect_me/presentation/connect_me_home.dart';
import '../features/help_me/infrastructure/help_me_api_repository.dart';
import '../features/help_me/presentation/help_me_tab.dart';
import '../features/home/application/destination_catalog.dart';
import '../features/local_lens/infrastructure/local_lens_api_repository.dart';
import '../features/home/application/saved_places_store.dart';
import '../features/home/application/use_cases/get_home_dashboard.dart';
import '../features/home/infrastructure/repositories/home_dashboard_api_repository.dart';
import '../features/home/presentation/view_models/home_dashboard_view_model.dart';
import '../features/home/presentation/views/explore_tab.dart';
import '../features/home/presentation/views/home_screen.dart';
import '../features/permissions_notifications/infrastructure/notifications_api_repository.dart';
import '../features/permissions_notifications/application/notification_popup_policy.dart';
import '../features/permissions_notifications/presentation/widgets/notification_popup.dart';
import '../features/permissions_notifications/presentation/notifications_screen.dart';
import '../features/profile_settings/application/use_cases/profile_collections_use_cases.dart';
import '../features/profile_settings/application/use_cases/profile_settings_use_cases.dart';
import '../features/profile_settings/infrastructure/repositories/profile_collections_api_repository.dart';
import '../features/profile_settings/infrastructure/repositories/profile_settings_api_repository.dart';
import '../features/profile_settings/presentation/view_models/profile_collections_view_model.dart';
import '../features/profile_settings/presentation/view_models/profile_settings_view_model.dart';
import '../features/profile_settings/presentation/views/change_password_screen.dart';
import '../features/profile_settings/presentation/views/interest_picker_screen.dart';
import '../features/profile_settings/presentation/views/profile_screen.dart';
import '../features/trip_planning/infrastructure/trip_planning_api_repository.dart';
import '../features/trip_planning/presentation/trip_detail_screen.dart';
import '../features/trip_planning/presentation/trip_wizard_screen.dart';
import '../features/trip_planning/presentation/trips_tab.dart';
import '../shared/widgets/solo_navigation_bar.dart';
import 'solo_services_scope.dart';

/// The signed-in traveler experience: Home, Explore, Connect Me, Trip Planning
/// and Help Me behind the shared navigation bar. Profile opens from Home. Every
/// feature uses the one protected [ApiClient] owned by the application services.
final class SoloShell extends StatefulWidget {
  const SoloShell({
    super.key,
    this.initialRoute = SoloRoutes.home,
    required this.onSignOut,
    required this.themeController,
  });

  final String initialRoute;

  /// Ends the session and returns to sign-in.
  final VoidCallback onSignOut;

  /// App-wide theme; Profile changes it and the saved preference restores it.
  final ThemeController themeController;

  @override
  State<SoloShell> createState() => _SoloShellState();
}

final class _SoloShellState extends State<SoloShell> with WidgetsBindingObserver {
  static const _routes = [
    SoloRoutes.home,
    SoloRoutes.explore,
    SoloRoutes.connectMe,
    SoloRoutes.tripPlanning,
    SoloRoutes.helpMe,
  ];

  late String _route = _routes.contains(widget.initialRoute)
      ? widget.initialRoute
      : SoloRoutes.home;
  final Set<String> _visited = {};
  bool _ready = false;

  late ApiClient _api;
  late TripPlanningApiRepository _trips;
  late ConnectMeApiRepository _connect;
  late HelpMeApiRepository _help;
  late LocalLensApiRepository _localLens;
  late NotificationsApiRepository _notifications;
  late ProfileCollectionsApiRepository _collections;
  late DestinationCatalog _catalog;
  late SavedPlacesStore _saved;
  final ValueNotifier<String?> _districtRequest = ValueNotifier(null);
  late HomeDashboardViewModel _home;
  late ProfileSettingsViewModel _profile;
  late ProfileCollectionsViewModel _profileCollections;

  int _unread = 0;
  Timer? _unreadTimer;
  Timer? _popupTimer;
  OverlayEntry? _popup;
  final _popupPolicy = NotificationPopupPolicy();
  final List<NotificationItem> _pendingPopups = [];
  late SessionStore _notificationSession;
  late int _notificationGeneration;
  NotificationPreferences? _popupPreferences;
  NotificationItem? _activePopup;
  bool _pollingNotifications = false;
  bool _inboxOpen = false;
  bool _foreground = true;

  bool get _canNotify => mounted && _foreground &&
      _notificationSession.isAuthenticated &&
      _notificationSession.generation == _notificationGeneration;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      _clearPopups();
    } else if (_ready) {
      _refreshUnread();
    }
  }

  void _onNotificationSessionChanged() {
    if (!_canNotify) _clearPopups();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;

    final api = SoloServicesScope.of(context).protectedApi;
    _api = api;
    _trips = TripPlanningApiRepository(api);
    _connect = ConnectMeApiRepository(api);
    _help = HelpMeApiRepository(api);
    _localLens = LocalLensApiRepository(api);
    _notifications = NotificationsApiRepository(api);
    _notificationSession = SoloSessionScope.of(context);
    _notificationGeneration = _notificationSession.generation;
    _notificationSession.addListener(_onNotificationSessionChanged);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    _collections = ProfileCollectionsApiRepository(api);
    _catalog = DestinationCatalog(_trips);
    _saved = SavedPlacesStore(_collections);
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
    _connectRealtime();
    _restoreTheme();
    _refreshUnread();
    _unreadTimer = Timer.periodic(
      const Duration(seconds: 12),
      (_) => _refreshUnread(),
    );

    if (widget.initialRoute == SoloRoutes.profileSettings) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openProfile();
      });
    }
  }

  @override
  void dispose() {
    _unreadTimer?.cancel();
    _clearPopups();
    if (_ready) {
      WidgetsBinding.instance.removeObserver(this);
      _notificationSession.removeListener(_onNotificationSessionChanged);
      _home.dispose();
      _profile.dispose();
      _profileCollections.dispose();
      _saved.dispose();
      _districtRequest.dispose();
    }
    super.dispose();
  }

  /// Opens the chat hub right after sign-in. If it is unavailable the chat
  /// screens keep working by polling; a live connection is never faked.
  Future<void> _connectRealtime() async {
    try {
      await SoloServicesScope.of(context).realtime.connect();
    } on Object {
      // Chat falls back to polling.
    }
  }

  /// Applies the traveler's saved theme as soon as they are signed in.
  Future<void> _restoreTheme() async {
    final language = AppLanguageScope.maybeOf(context);
    await _profile.loadPreferences();
    if (mounted && _profile.preferences != null) {
      language?.select(_profile.preferences!.preferredLanguageCode);
    }
    final saved = _profile.preferences?.theme;
    if (mounted && saved != null) {
      widget.themeController.setMode(ThemeController.fromPreference(saved));
    }
  }

  Future<void> _refreshUnread() async {
    if (!_canNotify || _pollingNotifications) return;
    _pollingNotifications = true;
    try {
      final page = await _notifications.inbox(unreadOnly: true);
      if (!_canNotify) return;
      if (page.unreadCount != _unread) setState(() => _unread = page.unreadCount);
      // Use the same persisted alert preferences as the existing settings.
      // If preference lookup fails, fail closed for popups, not inbox history.
      NotificationPreferences? prefs;
      try { prefs = await _notifications.preferences(); } on Object { }
      if (!_canNotify) return;
      _popupPreferences = prefs;
      final unreadIds = page.items.where((item) => item.isUnread).map((item) => item.id).toSet();
      _pendingPopups.removeWhere((item) => !unreadIds.contains(item.id) ||
          !NotificationPopupPolicy.allows(item.category, prefs));
      final active = _activePopup;
      if (active != null && (!unreadIds.contains(active.id) ||
          !NotificationPopupPolicy.allows(active.category, prefs))) {
        _removePopup();
      }
      final fresh = _popupPolicy.observe(page, prefs, suppress: _inboxOpen);
      if (!_inboxOpen) {
        _pendingPopups.addAll(fresh);
        if (_pendingPopups.length > 3) {
          _pendingPopups.removeRange(0, _pendingPopups.length - 3);
        }
        _showNextPopup();
      }
    } on Object {
      // Keep the last bell count when connectivity is lost.
    } finally {
      _pollingNotifications = false;
    }
  }

  void _removePopup() {
    _popupTimer?.cancel();
    _popupTimer = null;
    final entry = _popup;
    _popup = null;
    _activePopup = null;
    if (entry != null) { entry.remove(); entry.dispose(); }
  }

  void _clearPopups() {
    _pendingPopups.clear();
    _removePopup();
  }

  void _showNextPopup() {
    if (!_canNotify || _inboxOpen || _popup != null || _pendingPopups.isEmpty) return;
    final item = _pendingPopups.removeAt(0);
    if (!NotificationPopupPolicy.allows(item.category, _popupPreferences)) {
      _showNextPopup();
      return;
    }
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    _activePopup = item;
    final entry = OverlayEntry(builder: (_) => Positioned(
      left: 0, right: 0, top: 0,
      child: NotificationPopup(
        item: item,
        onDismiss: () { _removePopup(); _showNextPopup(); },
        onOpen: () { _clearPopups(); if (_canNotify) _openNotifications(); },
      ),
    ));
    _popup = entry;
    overlay.insert(entry);
    _popupTimer = Timer(const Duration(seconds: 8), () {
      _removePopup();
      _showNextPopup();
    });
  }

  void _go(String route) {
    setState(() {
      _route = route;
      _visited.add(route);
    });
  }

  String get _myUserId => SoloSessionScope.of(context).identity?.userId ?? '';

  Future<void> _openNotifications() async {
    if (_inboxOpen || !_canNotify) return;
    _inboxOpen = true;
    _clearPopups();
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => NotificationsScreen(
            repository: _notifications,
            onOpenTarget: (type, targetId) {
              if (!_canNotify) return;
              final lower = type.toLowerCase();
              if (NotificationPopupPolicy.isConversation(lower)) {
                _openNotificationConversation(targetId);
              } else if (lower.contains('help')) {
                _go(SoloRoutes.helpMe);
                final shellRoute = ModalRoute.of(context);
                if (shellRoute != null) Navigator.of(context).popUntil((route) => route == shellRoute || route.isFirst);
              } else if (lower.contains('connection')) {
                _go(SoloRoutes.connectMe);
                final shellRoute = ModalRoute.of(context);
                if (shellRoute != null) Navigator.of(context).popUntil((route) => route == shellRoute || route.isFirst);
              }
            },
          ),
        ),
      );
    } finally {
      _inboxOpen = false;
      if (mounted) await _refreshUnread();
    }
  }

  Future<void> _openNotificationConversation(String? id) async {
    if (id != null) {
      // Use the authorized conversation list; never fabricate a traveler ID.
      try {
        final active = await _connect.inbox();
        if (!_canNotify) return;
        final conversations = active.any((chat) => chat.connectionId == id)
            ? active : await _connect.inbox(archived: true);
        if (!_canNotify) return;
        for (final chat in conversations) {
          if (chat.connectionId != id) continue;
          await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChatScreen(
            connectionId: chat.connectionId, travelerId: chat.travelerId,
            title: chat.fullName, repository: _connect, myUserId: _myUserId,
          )));
          return;
        }
      } on Object { /* open the authorized inbox instead */ }
    }
    if (_canNotify) await _openMessages();
  }

  Future<void> _openMessages() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          ChatInboxScreen(repository: _connect, myUserId: _myUserId),
    ),
  );

  Future<void> _openProfile() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (profileContext) => ProfileScreen(
        viewModel: _profile,
        collections: _profileCollections,
        saved: _saved,
        theme: widget.themeController,
        help: _help,
        notifications: _notifications,
        trips: _trips,
        connect: _connect,
        myUserId: _myUserId,
        changePassword: ChangePasswordRepository(_api),
        onSignOut: () {
          Navigator.of(profileContext).pop();
          widget.onSignOut();
        },
        onOpenInterests: () => Navigator.of(profileContext).push(
          MaterialPageRoute<void>(
            builder: (_) => InterestPickerScreen(
              viewModel: _profileCollections,
              loadCatalogue: _trips.interests,
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> _openDestination(Destination destination) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DestinationDetailScreen(
            destination: destination,
            saved: _saved,
            onPlanTrip: _planTrip,
          ),
        ),
      );

  Future<void> _planTrip() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => TripWizardScreen(repository: _trips),
    ),
  );

  Future<void> _openTrip(String tripId) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => TripDetailScreen(tripId: tripId, repository: _trips),
    ),
  );

  Widget _tab(String route) {
    if (!_visited.contains(route)) return const SizedBox.shrink();

    switch (route) {
      case SoloRoutes.home:
        return HomeScreen(
          viewModel: _home,
          catalog: _catalog,
          saved: _saved,
          unreadNotifications: _unread,
          onOpenProfile: _openProfile,
          onOpenNotifications: _openNotifications,
          onOpenExplore: () => _go(SoloRoutes.explore),
          onOpenDistrict: (name) {
            _districtRequest.value = name;
            _go(SoloRoutes.explore);
          },
          onOpenDestination: _openDestination,
          onOpenTripPlanning: () => _go(SoloRoutes.tripPlanning),
          onOpenConnectMe: () => _go(SoloRoutes.connectMe),
          onOpenHelpMe: () => _go(SoloRoutes.helpMe),
          onOpenTrip: _openTrip,
          onPlanTrip: _planTrip,
        );
      case SoloRoutes.explore:
        return ExploreTab(
          catalog: _catalog,
          saved: _saved,
          onOpenDestination: _openDestination,
          districtRequest: _districtRequest,
          localLens: _localLens,
        );
      case SoloRoutes.tripPlanning:
        return TripsTab(repository: _trips);
      case SoloRoutes.connectMe:
        return ConnectMeHome(
          repository: _connect,
          myUserId: _myUserId,
          loadTrips: _trips.trips,
        );
      default:
        return HelpMeTab(repository: _help, active: _route == SoloRoutes.helpMe);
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
