import 'package:flutter/material.dart';

import '../infrastructure/connect_me_api_repository.dart';
import 'connect_me_controller.dart';
import 'views/explore_travelers_screen.dart';

/// The Connect Me tab: the redesigned Explore Travelers screen on live data.
/// Owns the [ConnectMeController] so every screen opened from here (details,
/// requests, messages, chat) shares one source of truth.
final class ConnectMeHome extends StatefulWidget {
  const ConnectMeHome({
    super.key,
    required this.repository,
    required this.myUserId,
  });

  final ConnectMeApiRepository repository;
  final String myUserId;

  @override
  State<ConnectMeHome> createState() => _ConnectMeHomeState();
}

final class _ConnectMeHomeState extends State<ConnectMeHome> {
  late final ConnectMeController _controller = ConnectMeController(
    repository: widget.repository,
    myUserId: widget.myUserId,
  )..start();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ConnectMeScope(
      controller: _controller,
      child: const ExploreTravelersScreen(requireLive: true),
    );
  }
}
