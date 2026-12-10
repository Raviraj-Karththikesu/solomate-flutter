import 'package:flutter/material.dart';

import '../auth/session_store.dart';
import '../theme/solo_tokens.dart';

abstract final class SoloRoutes {
  static const root = '/';
  static const login = '/login';
  static const home = '/home';
  static const explore = '/explore';
  static const tripPlanning = '/trip-planning';
  static const connectMe = '/connect-me';
  static const helpMe = '/help-me';
  static const profileSettings = '/profile-settings';
  static const notifications = '/notifications';

  static const protectedRoutes = <String, String>{
    home: 'Home',
    explore: 'Explore',
    tripPlanning: 'Trip Planning',
    connectMe: 'Connect Me',
    helpMe: 'HelpMe',
    profileSettings: 'Profile & Settings',
    notifications: 'Notifications',
  };
}

final class SoloRouter {
  SoloRouter(
    this._session, {
    Map<String, WidgetBuilder> featureBuilders = const {},
    this.onSessionEnded,
  }) : _featureBuilders = Map.unmodifiable(featureBuilders);

  final SessionStore _session;
  final Map<String, WidgetBuilder> _featureBuilders;

  /// Called once when a signed-in screen finds the session has ended (for
  /// example it expired or the account was suspended), to go to sign-in.
  final void Function(BuildContext context)? onSessionEnded;

  Route<void> onGenerateRoute(RouteSettings settings) {
    final name = settings.name;

    if (name == SoloRoutes.login) {
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const _RouteStatusScreen(
          title: 'Sign-in',
          message: 'Sign-in is not available yet.',
        ),
      );
    }

    final featureName = SoloRoutes.protectedRoutes[name];

    if (featureName == null) {
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const _RouteStatusScreen(
          title: 'Page not found',
          message: 'The requested page is unavailable.',
        ),
      );
    }

    final generation = _session.generation;
    final initiallyAuthorized = _session.isAuthenticated;
    final featureBuilder = _featureBuilders[name];

    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => _ProtectedRoute(
        session: _session,
        generation: generation,
        initiallyAuthorized: initiallyAuthorized,
        onSessionEnded: onSessionEnded,
        featureBuilder:
            featureBuilder ??
            (_) => _RouteStatusScreen(
              title: featureName,
              message: 'This feature is not available yet.',
            ),
      ),
    );
  }
}

final class _ProtectedRoute extends StatelessWidget {
  const _ProtectedRoute({
    required this.session,
    required this.generation,
    required this.initiallyAuthorized,
    required this.featureBuilder,
    this.onSessionEnded,
  });

  final SessionStore session;
  final int generation;
  final bool initiallyAuthorized;
  final WidgetBuilder featureBuilder;
  final void Function(BuildContext context)? onSessionEnded;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, child) {
        final authorized =
            initiallyAuthorized &&
            session.isAuthenticated &&
            session.generation == generation;

        if (!authorized) {
          final ended = onSessionEnded;
          if (ended != null) {
            // Only while this screen is in front (not during a sign-out
            // that is already leaving it).
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted &&
                  (ModalRoute.of(context)?.isCurrent ?? false)) {
                ended(context);
              }
            });
          }
          return const _RouteStatusScreen(
            title: 'Sign-in required',
            message: 'An active Traveler session is required.',
          );
        }

        return featureBuilder(context);
      },
    );
  }
}

final class _RouteStatusScreen extends StatelessWidget {
  const _RouteStatusScreen({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('SoloMate')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(SoloSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall,
                  ),
                ),
                const SizedBox(height: SoloSpacing.md),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
