import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/auth/solo_session_scope.dart';
import '../../app/solo_services_scope.dart';
import 'pack_api.dart';
import 'item_sheets.dart';
import 'pack_alerts.dart';
import 'pack_dashboard.dart';
import 'pack_items.dart';
import 'pack_map.dart';
import 'pack_models.dart';
import 'pack_store.dart';
import 'pack_style.dart';

void openPackChecker(BuildContext context) {
  final session = SoloSessionScope.of(context);
  final id = session.identity?.userId;
  if (id == null) return;
  final generation = session.generation;
  final services = context
      .dependOnInheritedWidgetOfExactType<SoloServicesScope>()
      ?.services;
  final api = services == null
      ? null
      : PackApi(
          services.protectedApi,
          () =>
              session.generation == generation &&
              session.identity?.userId == id,
        );
  final localNavigator = GlobalKey<NavigatorState>();
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ListenableBuilder(
        listenable: session,
        builder: (c, _) =>
            session.generation == generation && session.identity?.userId == id
            ? NavigatorPopHandler<void>(
                onPopWithResult: (_) => localNavigator.currentState?.maybePop(),
                child: Navigator(
                  key: localNavigator,
                  onGenerateRoute: (_) => MaterialPageRoute<void>(
                    builder: (_) => PackCheckerScreen(
                      traveler: id,
                      api: api,
                      onExit: () => Navigator.of(c).pop(),
                    ),
                  ),
                ),
              )
            : const Scaffold(
                body: Center(child: Text('Sign in to open your packing list.')),
              ),
      ),
    ),
  );
}

class PackCheckerScreen extends StatefulWidget {
  const PackCheckerScreen({
    super.key,
    required this.traveler,
    this.store,
    this.api,
    this.onExit,
  });
  final String traveler;
  final PackStore? store;
  final PackApi? api;
  final VoidCallback? onExit;
  @override
  State<PackCheckerScreen> createState() => _PackCheckerScreenState();
}

class _PackCheckerScreenState extends State<PackCheckerScreen>
    with WidgetsBindingObserver {
  late final store =
      widget.store ?? PackStore(widget.traveler, api: widget.api);
  int tab = 0, gpsGeneration = 0;
  bool locating = false, canExit = false;
  String gpsStatus = '';
  Timer? clock;
  StreamSubscription<Position>? positions;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (store.trip == null) store.load();
    clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && tab == 3) setState(() {});
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clock?.cancel();
    gpsGeneration++;
    positions?.cancel();
    if (widget.store == null) store.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(store.sync());
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      gpsGeneration++;
      positions?.cancel();
      positions = null;
      locating = false;
      if (mounted && gpsStatus.isNotEmpty) {
        setState(
          () => gpsStatus = 'Location paused. Tap Current location to resume.',
        );
      }
    }
  }

  Future<void> locate() async {
    if (locating) return;
    final generation = ++gpsGeneration;
    bool active() => mounted && generation == gpsGeneration;
    setState(() {
      locating = true;
      gpsStatus = 'Checking phone location…';
    });
    await positions?.cancel();
    positions = null;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const _GpsIssue(
          'Location is off. You can enter a manual location below.',
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (!active()) return;
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const _GpsIssue(
          'Location permission unavailable. Use manual location and departure below.',
        );
      }
      const settings = LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 25,
      );
      final first = await Geolocator.getCurrentPosition(
        locationSettings: settings,
      ).timeout(const Duration(seconds: 15));
      if (!active()) return;
      void record(Position p) {
        if (active()) {
          store.observe(PackPoint(p.latitude, p.longitude), p.timestamp);
        }
      }

      record(first);
      setState(
        () => gpsStatus = 'Phone location active while Pack Checker is open.',
      );
      positions = Geolocator.getPositionStream(locationSettings: settings)
          .listen(
            record,
            onError: (_) {
              if (active()) {
                setState(
                  () => gpsStatus =
                      'Location interrupted. Retry or use manual location.',
                );
              }
            },
            cancelOnError: true,
          );
    } on Object catch (e) {
      if (active()) {
        setState(
          () => gpsStatus = e is _GpsIssue
              ? e.message
              : 'Phone location unavailable. Retry or use manual location.',
        );
      }
    } finally {
      if (active()) setState(() => locating = false);
    }
  }

  void go(int i) => setState(() => tab = i);
  Future<void> back() async {
    if (canExit) return;
    if (tab != 0) {
      go(0);
      return;
    }
    await store.flushed;
    if (!mounted) return;
    if (store.saveError != null &&
        !await confirmItem(
          context,
          'Leave without saving?',
          store.saveError!,
          'Leave',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() => canExit = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final exit = widget.onExit;
      if (exit != null) {
        exit();
      } else {
        Navigator.of(context).pop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: forest,
        primary: forest,
        surface: paper,
      ),
      scaffoldBackgroundColor: paper,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        foregroundColor: ink,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: tint(emerald),
      ),
    );
    return Theme(
      data: theme,
      child: Builder(
        builder: (c) => PopScope(
          canPop: canExit,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) back();
          },
          child: ListenableBuilder(
            listenable: store,
            builder: (ctx, _) => Scaffold(
              appBar: AppBar(
                leading: IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: back,
                ),
                title: Text(
                  [
                    'Pack Checker',
                    'My Items',
                    'Trip Mode',
                    'Smart Alerts',
                  ][tab],
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                actions: [
                  if (store.api != null)
                    IconButton(
                      tooltip: 'Sync packing list',
                      onPressed: store.sync,
                      icon: const Icon(Icons.sync),
                    ),
                  IconButton(
                    tooltip: 'Smart alerts',
                    onPressed: () => go(3),
                    icon: Badge(
                      isLabelVisible:
                          store.trip?.items.any(
                            (i) =>
                                store.trip!.warning(i) ||
                                store.trip!.dueNow(i, DateTime.now()),
                          ) ??
                          false,
                      child: const Icon(Icons.notifications_outlined),
                    ),
                  ),
                ],
              ),
              body: SafeArea(
                child: Column(
                  children: [
                    if (store.syncMessage != null)
                      MaterialBanner(
                        content: Text(store.syncMessage!),
                        actions: [
                          if (store.conflict == null)
                            TextButton(
                              onPressed: store.sync,
                              child: const Text('Retry sync'),
                            )
                          else
                            TextButton(
                              onPressed: () async {
                                final keep = await showDialog<bool>(
                                  context: ctx,
                                  builder: (c) => AlertDialog(
                                    title: const Text('Choose a packing list'),
                                    content: const Text(
                                      'Keeping this device replaces the server list. Using the server replaces the pending edits on this device.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(c),
                                        child: const AppText('Cancel'),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(c, false),
                                        child: const Text('Use server'),
                                      ),
                                      FilledButton(
                                        onPressed: () => Navigator.pop(c, true),
                                        child: const Text('Keep this device'),
                                      ),
                                    ],
                                  ),
                                );
                                if (keep != null && mounted) {
                                  await store.resolveConflict(keepDevice: keep);
                                }
                              },
                              child: const AppText('Review'),
                            ),
                        ],
                      ),
                    if (store.saveError != null)
                      MaterialBanner(
                        content: Text(store.saveError!),
                        actions: [
                          TextButton(
                            onPressed: store.save,
                            child: const Text('Retry save'),
                          ),
                        ],
                      ),
                    Expanded(
                      child: store.trip == null
                          ? Center(
                              child: store.loadError == null
                                  ? const CircularProgressIndicator()
                                  : Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(store.loadError!),
                                        TextButton(
                                          onPressed: store.load,
                                          child: const AppText('Retry'),
                                        ),
                                      ],
                                    ),
                            )
                          : switch (tab) {
                              0 => PackDashboard(
                                store: store,
                                go: go,
                                add: (multi) =>
                                    editPackItem(ctx, store, multiple: multi),
                              ),
                              1 => PackItems(store),
                              2 => PackMap(
                                store,
                                onAlerts: () => go(3),
                                locate: locate,
                                gpsStatus: gpsStatus,
                              ),
                              _ => PackAlerts(store, go: go),
                            },
                    ),
                  ],
                ),
              ),
              bottomNavigationBar: NavigationBar(
                selectedIndex: tab,
                onDestinationSelected: go,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.backpack_outlined),
                    label: 'Dashboard',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.checklist),
                    label: 'My Items',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.map_outlined),
                    label: 'Trip Mode',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.notifications_none),
                    label: 'Alerts',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GpsIssue {
  const _GpsIssue(this.message);
  final String message;
}
