import 'package:flutter/material.dart';

import '../../../core/theme/solo_colors.dart';
import '../../connect_me/infrastructure/connect_me_api_repository.dart';
import '../../connect_me/presentation/connect_me_controller.dart';
import '../../connect_me/presentation/views/chat_conversation_screen.dart';
import '../../connect_me/presentation/widgets/traveler_card.dart';
import '../domain/local_lens_models.dart';

/// The chat with a Local Lens business. The backend gives each business one chat
/// account, so this is the normal Connect Me chat (photos, PDFs, location, read
/// ticks and live updates); the business answers it from the provider site.
final class ProviderChatScreen extends StatefulWidget {
  const ProviderChatScreen({
    super.key,
    required this.chat,
    required this.repository,
    required this.myUserId,
    this.initialDraft,
  });

  final ProviderChatStart chat;
  final ConnectMeApiRepository repository;
  final String myUserId;
  final String? initialDraft;

  @override
  State<ProviderChatScreen> createState() => _ProviderChatScreenState();
}

final class _ProviderChatScreenState extends State<ProviderChatScreen> {
  late final ConnectMeController _live = ConnectMeController(
    repository: widget.repository,
    myUserId: widget.myUserId,
  );
  TravelerCardData? _provider;
  String? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    setState(() => _error = null);
    try {
      _live.start();
      // The chat screen finds the conversation through the controller.
      for (
        var i = 0;
        i < 20 && _live.connectionIdFor(widget.chat.chatUserId) == null;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      if (!mounted) return;
      if (_live.connectionIdFor(widget.chat.chatUserId) == null) {
        setState(
          () => _error =
              'The chat could not be opened. Check your connection and try again.',
        );
        return;
      }
      setState(() {
        _provider = TravelerCardData(
          id: widget.chat.chatUserId,
          name: widget.chat.displayName,
          subtitle: 'Local Lens business',
          interests: const [],
          isVerified: true,
        );
      });
    } on Object {
      if (!mounted) return;
      setState(
        () => _error =
            'The chat could not be opened. Check your connection and try again.',
      );
    }
  }

  @override
  void dispose() {
    _live.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = _provider;
    if (provider != null) {
      return ConnectMeScope(
        controller: _live,
        child: ChatConversationScreen(
          traveler: provider,
          headerSubtitle: 'Local Lens business',
          initialDraft: widget.initialDraft,
        ),
      );
    }

    return Scaffold(
      backgroundColor: SoloColors.background,
      appBar: AppBar(title: Text(widget.chat.displayName)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _error == null
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.storefront_outlined,
                      size: 48,
                      color: SoloColors.brand,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      key: const Key('provider_chat_error'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: SoloColors.text),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _open,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
