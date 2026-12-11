import 'package:flutter/material.dart';

import '../../../core/auth/session_store.dart';
import '../../../core/localization/app_language.dart';
import '../../trip_planning/domain/trip_models.dart';
import '../domain/connect_models.dart';
import '../infrastructure/connect_me_api_repository.dart';
import 'connect_me_controller.dart';
import 'connect_me_messages_page.dart';
import 'views/chat_conversation_screen.dart';
import 'widgets/traveler_card.dart';

/// Opens the same live messaging UI as ConnectMe from outside its tab.
/// This route owns its controller; it does not depend on the tab being visited.
final class ConnectMeEntryScreen extends StatefulWidget {
  const ConnectMeEntryScreen({
    super.key,
    required this.repository,
    required this.session,
    required this.myUserId,
    this.connectionId,
    this.loadTrips,
  });

  final ConnectMeApiRepository repository;
  final SessionStore session;
  final String myUserId;
  final String? connectionId;
  final Future<List<TripListItem>> Function()? loadTrips;

  @override
  State<ConnectMeEntryScreen> createState() => _ConnectMeEntryScreenState();
}

final class _ConnectMeEntryScreenState extends State<ConnectMeEntryScreen> {
  late final int _generation;
  late final ConnectMeController _live = ConnectMeController(
    repository: widget.repository,
    myUserId: widget.myUserId,
    loadTrips: widget.loadTrips,
  );
  bool _loading = true;
  bool _showInbox = false;
  bool _started = false;
  bool _disposedController = false;
  bool _targetUnavailable = false;
  String? _error;
  TravelerCardData? _traveler;

  bool get _authorized => widget.session.isAuthenticated &&
      widget.session.generation == _generation &&
      widget.session.identity?.userId == widget.myUserId &&
      widget.myUserId.isNotEmpty;

  @override
  void initState() {
    super.initState();
    // Capture the generation now, not after an async request.
    _generation = widget.session.generation;
    widget.session.addListener(_sessionChanged);
    if (_authorized) {
      _open();
    } else {
      _loading = false;
    }
  }

  void _sessionChanged() {
    if (_authorized || !mounted) return;
    _disposeController();
    setState(() {});
  }

  void _disposeController() {
    if (_disposedController) return;
    _disposedController = true;
    _live.dispose();
  }

  @override
  void dispose() {
    widget.session.removeListener(_sessionChanged);
    _disposeController();
    super.dispose();
  }

  void _startPolling() {
    if (_started || _disposedController || !_authorized) return;
    _started = true;
    _live.start();
  }

  ChatConversation? _target(String id) {
    for (final chat in [..._live.chats, ..._live.archivedChats]) {
      if (chat.connectionId == id &&
          chat.travelerId.isNotEmpty &&
          chat.travelerId != widget.myUserId &&
          !chat.isBlocked &&
          !_live.blocked.any((b) => b.travelerId == chat.travelerId) &&
          _live.connectionIdFor(chat.travelerId) == id) {
        return chat;
      }
    }
    return null;
  }

  Future<void> _open() async {
    if (!_authorized || _disposedController) return;
    setState(() {
      _loading = true;
      _error = null;
      _targetUnavailable = false;
    });
    try {
      await _live.refresh();
      if (!mounted || !_authorized || _disposedController) return;
      if (_live.relationsFailure != null) {
        setState(() {
          _error = _live.relationsFailure!.userMessage;
          _loading = false;
        });
        return;
      }
      final id = widget.connectionId;
      if (id == null || id.trim().isEmpty) {
        _startPolling();
        setState(() {
          _showInbox = true;
          _loading = false;
        });
        return;
      }
      final chat = _target(id);
      if (chat == null) {
        setState(() {
          _targetUnavailable = true;
          _loading = false;
        });
        return;
      }
      final fallback = _live.cardFor(chat.travelerId, chat.fullName);
      final profile = await _live.profile(fallback);
      if (!mounted || !_authorized || _disposedController) return;
      if (_target(id)?.travelerId != chat.travelerId) {
        setState(() {
          _targetUnavailable = true;
          _loading = false;
        });
        return;
      }
      _startPolling();
      setState(() {
        _traveler = profile.id == chat.travelerId ? profile : fallback;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted || !_authorized || _disposedController) return;
      setState(() {
        _error = ConnectMeController.explain(error);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_authorized) {
      return Scaffold(
        appBar: AppBar(title: const AppText('Messages')),
        body: const Center(child: AppText('Sign-in required')),
      );
    }
    if (_showInbox) {
      return ConnectMeScope(
        controller: _live,
        child: const ConnectMeMessagesPage(),
      );
    }
    final traveler = _traveler;
    if (traveler != null) {
      // The regular chat initializes its connection from this live scope.
      return ConnectMeScope(
        controller: _live,
        child: ChatConversationScreen(traveler: traveler),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const AppText('Messages')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _loading
              ? const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    AppText('Loading messages...'),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.chat_bubble_outline, size: 44),
                    const SizedBox(height: 12),
                    if (_targetUnavailable)
                      const AppText('This conversation is no longer available.',
                          textAlign: TextAlign.center)
                    else
                      Text(_error ?? 'Unable to load messages.',
                          textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _open,
                      child: const AppText('Try again'),
                    ),
                    if (_targetUnavailable)
                      TextButton(
                        onPressed: () {
                          _startPolling();
                          setState(() => _showInbox = true);
                        },
                        child: const AppText('Open messages'),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
