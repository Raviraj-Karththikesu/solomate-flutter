import 'package:flutter/material.dart';

import '../../../../core/theme/solo_colors.dart';
import '../../infrastructure/connect_me_api_repository.dart';
import '../connect_me_controller.dart';
import '../widgets/traveler_card.dart';
import 'chat_conversation_screen.dart';

/// "Report and Support": a Connect Me chat with the SoloMate team. The backend
/// gives every traveler one support conversation; administrators answer it from
/// the admin console. Everything else (history, read ticks, photos, live
/// updates) is the normal Connect Me chat.
final class SupportChatScreen extends StatefulWidget {
  const SupportChatScreen({
    super.key,
    required this.repository,
    required this.myUserId,
  });

  final ConnectMeApiRepository repository;
  final String myUserId;

  @override
  State<SupportChatScreen> createState() => _SupportChatScreenState();
}

final class _SupportChatScreenState extends State<SupportChatScreen> {
  late final ConnectMeController _live = ConnectMeController(
    repository: widget.repository,
    myUserId: widget.myUserId,
  );
  TravelerCardData? _support;
  String? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    setState(() => _error = null);
    try {
      final conversation = await widget.repository.supportConversation();
      _live.start();
      // The chat screen finds the conversation through the controller.
      for (
        var i = 0;
        i < 20 && _live.connectionIdFor(conversation.supportUserId) == null;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
      if (!mounted) return;
      setState(() {
        _support = TravelerCardData(
          id: conversation.supportUserId,
          name: conversation.name,
          subtitle: 'Report a problem or ask for help',
          interests: const [],
          isVerified: true,
        );
      });
    } on Object {
      if (!mounted) return;
      setState(
        () => _error = 'Support chat could not be opened. Check your connection and try again.',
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
    final support = _support;
    if (support != null) {
      return ConnectMeScope(
        controller: _live,
        child: ChatConversationScreen(
          traveler: support,
          headerSubtitle: 'SoloMate team',
        ),
      );
    }

    return Scaffold(
      backgroundColor: SoloColors.background,
      appBar: AppBar(title: const Text('Report and Support')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _error == null
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.headset_mic_outlined,
                      size: 48,
                      color: SoloColors.brand,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _error!,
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
