import 'package:solomate_flutter/shared/widgets/solo_notice.dart';
import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/auth/solo_session_scope.dart';
import '../core/auth/session_store.dart';
import '../core/network/api_client.dart';
import '../core/routing/solo_router.dart';
import '../core/theme/theme_controller.dart';
import '../core/localization/app_language.dart';
import '../features/connect_me/infrastructure/connect_me_api_repository.dart';
import '../features/connect_me/presentation/connect_me_entry_screen.dart';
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
import '../features/permissions_notifications/application/live_alert_tracker.dart';
import '../features/permissions_notifications/application/chat_alert_preview.dart';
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
import '../shared/widgets/solo_home_drawer.dart';
import '../features/pack_checker/pack_checker_screen.dart';
import '../features/profile_settings/presentation/views/saved_places_view.dart';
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

final class _SoloShellState extends State<SoloShell>
    with WidgetsBindingObserver {
  final _shellScaffoldKey = GlobalKey<ScaffoldState>();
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
  Object? _popup;
  SoloNotice? _noticeHost;
  final _popupPolicy = NotificationPopupPolicy();
  final _liveAlerts = LiveAlertTracker();
  final _helperTabRequest = ValueNotifier<int>(0);
  final List<NotificationItem> _pendingPopups = [];
  late SessionStore _notificationSession;
  late int _notificationGeneration;
  NotificationPreferences? _popupPreferences;
  NotificationItem? _activePopup;
  bool _pollingNotifications = false;
  bool _inboxOpen = false;
  bool _foreground = true;

  // On web, an unfocused but visible window is inactive, not hidden.
  bool _isVisible(AppLifecycleState? state) =>
      state == null ||
      state == AppLifecycleState.resumed ||
      (kIsWeb && state == AppLifecycleState.inactive);

  bool get _canNotify =>
      mounted &&
      _foreground &&
      _notificationSession.isAuthenticated &&
      _notificationSession.generation == _notificationGeneration;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = _isVisible(state);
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
    _noticeHost = SoloNotice.maybeOf(context);
    _notificationSession = SoloSessionScope.of(context);
    _notificationGeneration = _notificationSession.generation;
    _notificationSession.addListener(_onNotificationSessionChanged);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = _isVisible(lifecycle);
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
      const Duration(seconds: 5),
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
      _helperTabRequest.dispose();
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

  // These read-only feeds already power the feature screens. They are
  // independent of the worker that creates persisted notification rows.
  Future<void> _refreshUnread() async {
    if (!_canNotify || _pollingNotifications) return;
    _pollingNotifications = true;
    try {
      NotificationPreferences? prefs;
      try {
        prefs = await _notifications.preferences();
      } on Object catch (error) {
        debugPrint('[SoloNotifications] Preferences failed: ${error.runtimeType}');
      }
      if (!_canNotify) return;
      _popupPreferences = prefs;
      if (prefs == null) {
        // Do not consume event IDs when settings could not be read.
        _clearPopups();
        await _refreshNotificationInbox(null, const <String>{});
        return;
      }
      _pendingPopups.removeWhere(
        (item) => !NotificationPopupPolicy.allows(item.category, prefs),
      );
      final active = _activePopup;
      if (active != null && !NotificationPopupPolicy.allows(active.category, prefs)) {
        _removePopup();
      }
      final healthy = await Future.wait<String?>([
        _pollLive('help_me', () async {
          final offers = await _help.offers();
          return [for (final offer in offers) if (offer.isPending)
            NotificationItem(
              id: 'live:help_me:${offer.offerId}',
              category: 'help_me',
              summary: 'A traveler nearby needs help.',
              createdAt: offer.sentAt,
            ),
          ];
        }, prefs, showInitial: true),
        _pollLive('connect_me', () async {
          final requests = await _connect.requests();
          return [for (final request in requests)
            if (request.isPending && request.recipientId == _notificationSession.identity?.userId)
              NotificationItem(
                id: 'live:connect_me:${request.requestId}',
                category: 'connect_me',
                summary: 'You have a new connection request.',
                createdAt: request.createdAt,
              ),
          ];
        }, prefs),
        _pollLive('chat', () async {
          final chats = await _connect.inbox();
          return [for (final chat in chats)
            if (chat.unreadCount > 0 && !chat.isMuted && !chat.isBlocked &&
                !chat.isArchived && chat.lastMessageAt != null)
              NotificationItem(
                id: 'live:chat:${chat.connectionId}:${chat.lastMessageAt!.millisecondsSinceEpoch}',
                category: 'chat',
                summary: 'You have a new message.',
                createdAt: chat.lastMessageAt!,
              ),
          ];
        }, prefs),
      ]);
      if (!_canNotify) return;
      await _refreshNotificationInbox(prefs, healthy.whereType<String>().toSet());
    } on Object catch (error) {
      debugPrint('[SoloNotifications] Refresh failed: ${error.runtimeType}');
    } finally {
      _pollingNotifications = false;
    }
  }

  Future<String?> _pollLive(
    String category,
    Future<List<NotificationItem>> Function() fetch,
    NotificationPreferences prefs, {
    bool showInitial = false,
  }) async {
    try {
      final items = await fetch();
      if (!_canNotify) return null;
      final ids = items.map((item) => item.id).toSet();
      bool stale(NotificationItem item) =>
          LiveAlertTracker.isLive(item) && item.category == category && !ids.contains(item.id);
      _pendingPopups.removeWhere(stale);
      final active = _activePopup;
      if (active != null && stale(active)) _removePopup();
      final fresh = _liveAlerts.observe(category, items,
        showInitial: showInitial,
        allowed: NotificationPopupPolicy.allows(category, prefs),
        suppress: _inboxOpen,
      );
      debugPrint('[SoloNotifications] live $category pending=${items.length} fresh=${fresh.length} enabled=${NotificationPopupPolicy.allows(category, prefs)}');
      _queuePopups(fresh);
      return category;
    } on Object catch (error) {
      debugPrint('[SoloNotifications] live $category failed: ${error.runtimeType}');
      return null;
    }
  }

  Future<void> _refreshNotificationInbox(
    NotificationPreferences? prefs, Set<String> healthy,
  ) async {
    try {
      final page = await _notifications.inbox(unreadOnly: true);
      if (!_canNotify) return;
      if (page.unreadCount != _unread) setState(() => _unread = page.unreadCount);
      if (prefs == null) return;
      final unreadIds = page.items.where((item) => item.isUnread).map((item) => item.id).toSet();
      bool stale(NotificationItem item) => !LiveAlertTracker.isLive(item) &&
          (!unreadIds.contains(item.id) ||
           LiveAlertTracker.coveredByLiveFeed(item, healthy));
      _pendingPopups.removeWhere(stale);
      final active = _activePopup;
      if (active != null && stale(active)) _removePopup();
      final fresh = _popupPolicy.observe(page, prefs, suppress: _inboxOpen)
          .where((item) => !LiveAlertTracker.coveredByLiveFeed(item, healthy));
      debugPrint('[SoloNotifications] inbox unread=${page.unreadCount} fresh=${fresh.length} push=${prefs.pushEnabled} help=${prefs.helpMePush} connect=${prefs.connectMePush} chat=${prefs.chatPush}');
      _queuePopups(fresh);
    } on Object catch (error) {
      debugPrint('[SoloNotifications] Inbox failed: ${error.runtimeType}');
    }
  }

  void _queuePopups(Iterable<NotificationItem> items) {
    if (!_canNotify || _inboxOpen) return;
    _pendingPopups.addAll(items);
    // Help offers expire, so show them before less time-sensitive events.
    _pendingPopups.sort((a, b) {
      final priority = (b.category == 'help_me' ? 1 : 0).compareTo(a.category == 'help_me' ? 1 : 0);
      return priority != 0 ? priority : b.createdAt.compareTo(a.createdAt);
    });
    if (_pendingPopups.length > 6) _pendingPopups.removeRange(6, _pendingPopups.length);
    _showNextPopup();
  }

  void _removePopup() {
    _popupTimer?.cancel();
    _popupTimer = null;
    final entry = _popup;
    _popup = null;
    _activePopup = null;
    if (entry != null) _noticeHost?.clearIncoming(entry);
  }

  void _clearPopups() {
    _pendingPopups.clear();
    _removePopup();
  }

  Future<ChatAlertPreview?> _loadChatPreview(NotificationItem item, Object token) async {
    final id = ChatAlertPreview.connectionId(item);
    if (id == null) return null;
    bool stillVisible() => _canNotify && identical(_popup, token) &&
        NotificationPopupPolicy.allows('chat', _popupPreferences);
    try {
      if (!stillVisible()) return null;
      final chats = await _connect.inbox().timeout(const Duration(seconds: 2));
      if (!stillVisible()) return null;
      for (final chat in chats) {
        if (chat.connectionId != id || !ChatAlertPreview.eligible(chat)) continue;
        if (chat.lastMessageAt?.millisecondsSinceEpoch !=
            item.createdAt.millisecondsSinceEpoch) return null;
        final messages = await _connect.messages(id).timeout(const Duration(seconds: 2));
        if (!stillVisible()) return null;
        return ChatAlertPreview.resolve(item: item, chat: chat,
          myUserId: _notificationSession.identity?.userId ?? '', messages: messages);
      }
    } on Object {
      // Generic alert remains usable when message details cannot be verified.
    }
    return null;
  }

  void _showNextPopup() {
    if (!_canNotify || _inboxOpen || _popup != null || _pendingPopups.isEmpty)
      return;
    final host = _noticeHost;
    if (host == null) return;
    final item = _pendingPopups.removeAt(0);
    if (!NotificationPopupPolicy.allows(item.category, _popupPreferences)) {
      _showNextPopup();
      return;
    }
    final token = Object();
    _activePopup = item;
    _popup = token;
    debugPrint('[SoloNotifications] Displaying ${item.category} popup');
    host.showIncoming(token, NotificationPopup(
      key: ObjectKey(token),
      item: item,
      chatPreview: ChatAlertPreview.connectionId(item) == null
          ? null : _loadChatPreview(item, token),
      onDismiss: () { _removePopup(); _showNextPopup(); },
      actionLabel: LiveAlertTracker.isLive(item) ? switch (item.category) {
        'help_me' => 'Help Me',
        'connect_me' => 'Connect Me',
        _ => 'Messages',
      } : 'Open notifications',
      onOpen: () {
        _clearPopups();
        if (!_canNotify) return;
        if (LiveAlertTracker.isLive(item)) {
          _openLiveTarget(item);
        } else {
          _openNotifications();
        }
      },
    ));
    _popupTimer = Timer(const Duration(seconds: 8), () {
      _removePopup();
      _showNextPopup();
    });
  }

  void _openLiveTarget(NotificationItem item) {
    final shellRoute = ModalRoute.of(context);
    if (shellRoute != null) {
      Navigator.of(context).popUntil((route) => route == shellRoute || route.isFirst);
    }
    if (!_canNotify) return;
    switch (item.category) {
      case 'help_me':
        _helperTabRequest.value++;
        _go(SoloRoutes.helpMe);
        break;
      case 'connect_me':
        _go(SoloRoutes.connectMe);
        break;
      case 'chat':
        unawaited(_openNotificationConversation(ChatAlertPreview.connectionId(item)));
        break;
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
                if (shellRoute != null)
                  Navigator.of(
                    context,
                  ).popUntil((route) => route == shellRoute || route.isFirst);
              } else if (lower.contains('connection')) {
                _go(SoloRoutes.connectMe);
                final shellRoute = ModalRoute.of(context);
                if (shellRoute != null)
                  Navigator.of(
                    context,
                  ).popUntil((route) => route == shellRoute || route.isFirst);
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
    if (!_canNotify) return;
    final userId = _myUserId;
    if (userId.isEmpty) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ConnectMeEntryScreen(
          repository: _connect,
          session: _notificationSession,
          myUserId: userId,
          connectionId: id,
          loadTrips: _trips.trips,
        ),
      ),
    );
  }

  Future<void> _openMessages() => _openNotificationConversation(null);

  Future<void> _openProfile({ProfileScreenSection section = ProfileScreenSection.profile}) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (profileContext) => ProfileScreen(
          section: section,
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
          onOpenMenu: () => _shellScaffoldKey.currentState?.openDrawer(),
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
        return HelpMeTab(
          repository: _help,
          active: _route == SoloRoutes.helpMe,
          helperTabRequest: _helperTabRequest,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final index = _routes.indexOf(_route);

    return Scaffold(
      key: _shellScaffoldKey,
      drawerEnableOpenDragGesture: false,
      drawer: _route == SoloRoutes.home ? ListenableBuilder(
        listenable: _home,
        builder: (_, _) {
          final traveler = _home.dashboard?.traveler;
          return SoloHomeDrawer(
            name: traveler?.fullName ?? '', photoUrl: traveler?.photoUrl,
            unread: _unread,
            onProfile: _openProfile,
            onSaved: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => SavedPlacesView(viewModel: _profileCollections),
            )),
            onPack: () => openPackChecker(context),
            onMessages: _openMessages,
            onNotifications: _openNotifications,
            onSettings: () => _openProfile(section: ProfileScreenSection.settings),
            onSafety: () => _openProfile(section: ProfileScreenSection.safety),
            onSupport: () => _openProfile(section: ProfileScreenSection.support),
          );
        },
      ) : null,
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
