import 'package:flutter/material.dart';

import '../shared/services/solo_services.dart';
import 'solo_services_scope.dart';
import '../core/auth/solo_session_scope.dart';
import '../core/routing/solo_router.dart';
import '../core/theme/solo_palette.dart';
import '../core/theme/solo_theme.dart';
import '../core/theme/solo_tokens.dart';

class SoloApp extends StatefulWidget {
  const SoloApp({super.key});

  @override
  State<SoloApp> createState() => _SoloAppState();
}

class _SoloAppState extends State<SoloApp> {
  final SoloServices _services = SoloServices.disabled();

  @override
  void dispose() {
    _services.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SoloServicesScope(
      services: _services,
      child: SoloSessionScope(
        session: _services.session,
        child: MaterialApp(
          title: 'SoloMate',
          debugShowCheckedModeBanner: false,
          theme: SoloTheme.light,
          themeMode: ThemeMode.light,
          initialRoute: SoloRoutes.root,
          home: const _FoundationStatusScreen(),
          onGenerateRoute: SoloRouter(_services.session).onGenerateRoute,
        ),
      ),
    );
  }
}

class _FoundationStatusScreen extends StatelessWidget {
  const _FoundationStatusScreen();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(SoloSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(SoloSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          'SoloMate',
                          textAlign: TextAlign.center,
                          style: textTheme.headlineLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: SoloPalette.forest,
                          ),
                        ),
                      ),
                      const SizedBox(height: SoloSpacing.sm),
                      Text(
                        'Solo Travel',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: SoloPalette.mutedText,
                        ),
                      ),
                      const SizedBox(height: SoloSpacing.lg),
                      const Divider(),
                      const SizedBox(height: SoloSpacing.lg),
                      Text(
                        'Welcome to SoloMate',
                        textAlign: TextAlign.center,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: SoloSpacing.sm),
                      Text(
                        'Sign-in is not available yet.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: SoloPalette.mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
