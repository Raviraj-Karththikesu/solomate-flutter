import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/errors/api_failure.dart';
import '../../../shared/state/loadable.dart';
import '../../trip_planning/domain/trip_models.dart';
import '../domain/connect_models.dart';
import '../infrastructure/connect_me_api_repository.dart';
import 'widgets/traveler_card.dart';

/// How the signed-in traveler stands with another traveler.
enum TravelerRelation { none, requestSent, requestReceived, connected }

/// Live Connect Me data for the redesigned screens. It reads and changes
/// everything through [ConnectMeApiRepository] (the backend is the source of
/// truth); nothing here is invented. Screens that find no controller in scope
/// keep showing their preview data.
final class ConnectMeController extends ChangeNotifier {
  ConnectMeController({
    required this.repository,
    required this.myUserId,
    this.loadTrips,
  });

  final ConnectMeApiRepository repository;
  final String myUserId;

  /// The signed-in traveler's trips, for "Share Trip Plan" in a chat. Null
  /// when this build has no Trip Planning (the menu item then explains it).
  final Future<List<TripListItem>> Function()? loadTrips;

  List<TravelerCardData> travelers = const [];
  List<ConnectionRequest> _requests = const [];
  List<Connection> connections = const [];
  List<ChatConversation> chats = const [];
  List<ChatConversation> archivedChats = const [];
  List<BlockedTraveler> blocked = const [];
  final Map<String, TravelerCardData> _known = {};

  ApiFailure? failure;
  ApiFailure? relationsFailure;
  ApiFailure? preferencesFailure;
  DiscoveryPreferences? preferences;
  bool loadingPreferences = false;
  bool savingPreferences = false;
  bool loading = true;
  bool loadingMore = false;
  String? _nextCursor;
  int _discoveryGeneration = 0;
  bool get hasMoreTravelers => _nextCursor != null;
  String _search = '';
  Timer? _poll;
  bool _disposed = false;
  int _generation = 0;

  List<ConnectionRequest> get receivedRequests => _requests
      .where((r) => r.isPending && r.recipientId == myUserId)
      .toList(growable: false);

  List<ConnectionRequest> get sentRequests => _requests
      .where((r) => r.isPending && r.senderId == myUserId)
      .toList(growable: false);

  int get unreadMessages => chats.fold(0, (sum, c) => sum + c.unreadCount);

  void start() {
    refresh();
    loadPreferences();
    // Poll relationship state without resetting discovery pagination.
    _poll ??= Timer.periodic(
      const Duration(seconds: 10), (_) => _refreshRelations(),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> search(String text) {
    final query = text.trim();
    if (_search == query) return Future<void>.value();
    _search = query;
    return _refreshDiscovery();
  }

  Future<void> loadPreferences() async {
    if (_disposed || loadingPreferences || savingPreferences) return;
    loadingPreferences = true;
    preferencesFailure = null;
    _notify();
    try {
      final result = await repository.discoveryPreferences();
      if (!_disposed) preferences = result;
    } on Object catch (error) {
      if (!_disposed) preferencesFailure = failureOf(error);
    } finally {
      loadingPreferences = false;
      _notify();
    }
  }

  Future<void> setDiscoveryEnabled(bool enabled) async {
    final current = preferences;
    if (_disposed || current == null || savingPreferences || loadingPreferences) return;
    savingPreferences = true;
    preferencesFailure = null;
    _notify();
    try {
      final result = await repository.setDiscoveryPreferences(
        DiscoveryPreferences(
          discoveryEnabled: enabled,
          showOnlineStatus: current.showOnlineStatus,
          nearMeEnabled: current.nearMeEnabled,
        ),
      );
      if (_disposed) return;
      preferences = result;
      await _refreshDiscovery();
    } on Object catch (error) {
      if (!_disposed) preferencesFailure = failureOf(error);
    } finally {
      savingPreferences = false;
      _notify();
    }
  }

  Future<void> refresh() async {
    await Future.wait<void>([_refreshDiscovery(), _refreshRelations()]);
  }

  Future<void> _refreshDiscovery() async {
    if (_disposed) return;
    final generation = ++_discoveryGeneration;
    loading = true;
    loadingMore = false;
    failure = null;
    _nextCursor = null;
    travelers = const [];
    _notify();
    try {
      final page = await repository.travelers(search: _search);
      if (_disposed || generation != _discoveryGeneration) return;
      travelers = _cardsFor(page);
      _nextCursor = page.hasMore ? page.nextCursor : null;
    } on Object catch (error) {
      if (_disposed || generation != _discoveryGeneration) return;
      failure = failureOf(error);
    }
    loading = false;
    _notify();
  }

  List<TravelerCardData> _cardsFor(TravelerPage page) => [
    for (final t in page.travelers)
      _remember(_card(
        id: t.userId,
        name: t.fullName,
        country: t.country,
        interests: t.interests,
        match: t.matchPercentage,
        verified: t.emailVerified,
      )),
  ];

  Future<void> loadMoreTravelers() async {
    final cursor = _nextCursor;
    if (_disposed || loading || loadingMore || cursor == null) return;
    final generation = _discoveryGeneration;
    loadingMore = true;
    failure = null;
    _notify();
    try {
      final page = await repository.travelers(search: _search, cursor: cursor);
      if (_disposed || generation != _discoveryGeneration) return;
      final byId = {for (final card in travelers) card.id: card};
      for (final card in _cardsFor(page)) {
        byId[card.id] = card;
      }
      travelers = byId.values.toList(growable: false);
      _nextCursor = page.hasMore && page.nextCursor != cursor
          ? page.nextCursor : null;
    } on Object catch (error) {
      if (_disposed || generation != _discoveryGeneration) return;
      failure = failureOf(error);
    }
    loadingMore = false;
    _notify();
  }

  Future<void> _refreshRelations() async {
    if (_disposed) return;
    final generation = ++_generation;
    try {
      final results = await Future.wait<Object>([
        repository.requests(),
        repository.connections(),
        repository.inbox(),
        repository.inbox(archived: true),
        repository.blocks(),
      ]);
      if (_disposed || generation != _generation) return;
      _requests = results[0] as List<ConnectionRequest>;
      connections = results[1] as List<Connection>;
      chats = _pinnedFirst(results[2] as List<ChatConversation>);
      archivedChats = results[3] as List<ChatConversation>;
      blocked = results[4] as List<BlockedTraveler>;
      relationsFailure = null;
    } on Object catch (error) {
      if (_disposed || generation != _generation) return;
      relationsFailure = failureOf(error);
    }
    _notify();
  }

  static List<ChatConversation> _pinnedFirst(List<ChatConversation> chats) {
    final pinned = chats.where((c) => c.isPinned);
    final rest = chats.where((c) => !c.isPinned);

    return [...pinned, ...rest];
  }

  TravelerCardData _remember(TravelerCardData card) {
    final id = card.id;
    if (id != null) _known[id] = card;

    return card;
  }

  static TravelerCardData _card({
    required String id,
    required String name,
    String? country,
    List<String> interests = const [],
    int? match,
    bool verified = false,
    String? bio,
  }) {
    return TravelerCardData(
      id: id,
      name: name,
      subtitle: country == null || country.isEmpty
          ? 'Solo Traveler'
          : '${_countryName(country)} | Solo Traveler',
      interests: interests,
      isVerified: verified,
      biography: bio,
      tripMatchPercentage: match,
      // Served only to signed-in travelers; a 404 falls back to the initial.
      photoUrl: '/api/v1/users/$id/photo',
    );
  }

  static const _countries = {
    'LK': 'Sri Lanka',
    'IN': 'India',
    'GB': 'United Kingdom',
    'US': 'United States',
    'AU': 'Australia',
    'DE': 'Germany',
    'FR': 'France',
    'CA': 'Canada',
    'SG': 'Singapore',
    'MV': 'Maldives',
    'JP': 'Japan',
    'AE': 'United Arab Emirates',
    'NL': 'Netherlands',
    'IT': 'Italy',
    'ES': 'Spain',
    'NZ': 'New Zealand',
    'CN': 'China',
    'PK': 'Pakistan',
    'BD': 'Bangladesh',
    'NP': 'Nepal',
  };

  static String _countryName(String code) =>
      _countries[code.trim().toUpperCase()] ?? code;

  /// A card for any traveler we know of, from discovery or from the lists.
  TravelerCardData cardFor(String id, String name) =>
      _known[id] ?? _card(id: id, name: name);

  /// The full profile (adds the biography) for the details screen.
  Future<TravelerCardData> profile(TravelerCardData card) async {
    final id = card.id;
    if (id == null) return card;

    try {
      final p = await repository.traveler(id);

      return _remember(
        _card(
          id: p.userId,
          name: p.fullName,
          country: p.country,
          interests: p.interests,
          match: p.matchPercentage,
          verified: p.emailVerified,
          bio: p.bio,
        ),
      );
    } on Object {
      return card;
    }
  }

  // ---- Relations -----------------------------------------------------------

  TravelerRelation relationOf(String travelerId) {
    if (connections.any((c) => c.travelerId == travelerId)) {
      return TravelerRelation.connected;
    }
    if (sentRequests.any((r) => r.recipientId == travelerId)) {
      return TravelerRelation.requestSent;
    }
    if (receivedRequests.any((r) => r.senderId == travelerId)) {
      return TravelerRelation.requestReceived;
    }

    return TravelerRelation.none;
  }

  String? connectionIdFor(String travelerId) {
    for (final c in connections) {
      if (c.travelerId == travelerId) return c.connectionId;
    }
    for (final c in [...chats, ...archivedChats]) {
      if (c.travelerId == travelerId) return c.connectionId;
    }

    return null;
  }

  ChatConversation? chatFor(String travelerId) {
    for (final c in [...chats, ...archivedChats]) {
      if (c.travelerId == travelerId) return c;
    }

    return null;
  }

  ConnectionRequest? _receivedFrom(String travelerId) {
    for (final r in receivedRequests) {
      if (r.senderId == travelerId) return r;
    }

    return null;
  }

  ConnectionRequest? _sentTo(String travelerId) {
    for (final r in sentRequests) {
      if (r.recipientId == travelerId) return r;
    }

    return null;
  }

  // ---- Actions (each one refreshes from the server) -------------------------

  Future<void> _then(Future<void> Function() action) async {
    await action();
    await refresh();
  }

  Future<void> sendRequest(String travelerId) =>
      _then(() => repository.sendRequest(travelerId));

  Future<void> cancelRequestTo(String travelerId) => _then(() async {
    final request = _sentTo(travelerId);
    if (request != null) await repository.cancelRequest(request);
  });

  Future<void> accept(String travelerId) => _then(() async {
    final request = _receivedFrom(travelerId);
    if (request != null) await repository.accept(request);
  });

  Future<void> decline(String travelerId) => _then(() async {
    final request = _receivedFrom(travelerId);
    if (request != null) await repository.decline(request);
  });

  Future<void> block(String travelerId) =>
      _then(() => repository.block(travelerId));

  Future<void> report(String travelerId, String category) => _then(
    () => repository.report(travelerId: travelerId, category: category),
  );

  Future<void> disconnect(String travelerId) => _then(() async {
    final id = connectionIdFor(travelerId);
    if (id != null) await repository.disconnect(id);
  });

  Future<void> setMuted(ChatConversation chat, bool muted) =>
      _then(() => repository.setPreferences(chat, muted: muted));

  Future<void> setPinned(ChatConversation chat, bool value) =>
      _then(() => repository.setPreferences(chat, pinned: value));

  Future<void> setArchived(ChatConversation chat, bool value) =>
      _then(() => repository.setPreferences(chat, archived: value));

  Future<void> markUnread(ChatConversation chat) =>
      _then(() => repository.setPreferences(chat, markedUnread: true));

  Future<void> unblock(String travelerId) =>
      _then(() => repository.unblock(travelerId));

  Future<void> clearChat(ChatConversation chat) =>
      _then(() => repository.clearChat(chat));

  Future<void> deleteChat(ChatConversation chat) =>
      _then(() => repository.deleteChat(chat));

  /// A clear sentence for a failed action.
  static String explain(Object error) {
    final failure = failureOf(error);

    return switch (failure.kind) {
      ApiErrorKind.forbidden => 'This is not allowed right now (the connection may have ended or one of you blocked the other).',
      ApiErrorKind.conflict => 'This changed in the meantime. It has been refreshed; please try again.',
      _ => failure.userMessage,
    };
  }
}

/// A page route that keeps the live controller in scope (pushed routes sit
/// below the navigator, outside the scope the Connect Me home provides).
Route<T> connectMeRoute<T>(BuildContext context, WidgetBuilder builder) {
  final live = ConnectMeScope.maybeOf(context);

  return MaterialPageRoute<T>(
    builder: (inner) => live == null
        ? builder(inner)
        : ConnectMeScope(controller: live, child: builder(inner)),
  );
}

/// Makes the live controller available to the redesigned screens.
final class ConnectMeScope extends InheritedNotifier<ConnectMeController> {
  const ConnectMeScope({
    super.key,
    required ConnectMeController controller,
    required super.child,
  }) : super(notifier: controller);

  /// The live controller, or null when the screens run on preview data.
  static ConnectMeController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ConnectMeScope>()?.notifier;
}
