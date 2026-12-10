import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';

import 'package:flutter/material.dart';
import 'package:solomate_flutter/core/theme/solo_colors.dart';

import '../../../pack_checker/pack_checker_screen.dart';
import '../../../pack_checker/pack_dashboard.dart';
import '../../../../shared/widgets/api_image.dart';
import '../../../../shared/state/loadable.dart';
import '../../application/destination_catalog.dart';
import '../../application/popular_destination.dart';
import '../widgets/popular_destination_card.dart';
import '../../application/home_trip_sections.dart';
import '../../application/saved_places_store.dart';
import '../../domain/entities/home_dashboard.dart';
import '../view_models/home_dashboard_view_model.dart';
import '../widgets/destination_widgets.dart';
import '../widgets/home_trip_cover.dart';
import '../widgets/shortcut_animated_art.dart';

enum SearchScope { all, places, districts }

/// The Home screen from the approved design: hero greeting with profile and
/// notification buttons, the three product shortcuts, search, an Explore
/// banner, Popular Destinations and the traveler's next trip.
final class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.viewModel,
    required this.catalog,
    required this.saved,
    required this.unreadNotifications,
    required this.onOpenProfile,
    required this.onOpenNotifications,
    required this.onOpenExplore,
    required this.onOpenDistrict,
    required this.onOpenDestination,
    required this.onOpenTripPlanning,
    required this.onOpenConnectMe,
    required this.onOpenHelpMe,
    required this.onOpenTrip,
    required this.onPlanTrip,
  });

  final HomeDashboardViewModel viewModel;
  final DestinationCatalog catalog;
  final SavedPlacesStore saved;
  final int unreadNotifications;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenNotifications;
  final VoidCallback onOpenExplore;
  final ValueChanged<String> onOpenDistrict;
  final ValueChanged<Destination> onOpenDestination;
  final VoidCallback onOpenTripPlanning;
  final VoidCallback onOpenConnectMe;
  final VoidCallback onOpenHelpMe;
  final ValueChanged<String> onOpenTrip;
  final VoidCallback onPlanTrip;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

final class _HomeScreenState extends State<HomeScreen>
    with WidgetsBindingObserver {
  late final Loadable<List<PopularDestination>> _popular = Loadable(
    () => widget.catalog.livePopular(),
  );
  final _query = TextEditingController();
  Timer? _debounce;
  Timer? _autoRefresh;
  SearchScope _scope = SearchScope.all;
  Future<List<Destination>>? _results;
  Future<List<String>>? _districtResults;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.viewModel.load();
    _popular.load();
    widget.saved.load();
    _autoRefresh = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _refreshTripsIfIdle(),
    );
  }

  void _refreshTripsIfIdle() {
    if (mounted && widget.viewModel.status != HomeLoadStatus.loading) {
      unawaited(widget.viewModel.load());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshTripsIfIdle();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _debounce?.cancel();
    _autoRefresh?.cancel();
    _query.dispose();
    _popular.dispose();
    super.dispose();
  }

  void _onQuery(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _runSearch);
    setState(() {});
  }

  void _runSearch() {
    final text = _query.text.trim();

    setState(() {
      if (text.isEmpty) {
        _results = null;
        _districtResults = null;
        return;
      }
      _results = _scope == SearchScope.districts
          ? Future.value(const [])
          : widget.catalog.search(text);
      _districtResults = _scope == SearchScope.places
          ? Future.value(const [])
          : widget.catalog.districts().then(
              (all) => [
                for (final d in all)
                  if (d.name.toLowerCase().contains(text.toLowerCase())) d.name,
              ],
            );
    });
  }

  Future<void> _refresh() async {
    await Future.wait([widget.viewModel.load(), _popular.load()]);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final searching = _query.text.trim().isNotEmpty;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          _Hero(
            viewModel: widget.viewModel,
            unread: widget.unreadNotifications,
            onProfile: widget.onOpenProfile,
            onBell: widget.onOpenNotifications,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Transform.translate(
                  offset: const Offset(0, -26),
                  child: _ShortcutRow(
                    onTrips: widget.onOpenTripPlanning,
                    onConnect: widget.onOpenConnectMe,
                    onHelp: widget.onOpenHelpMe,
                  ),
                ),
                _SearchBar(
                  controller: _query,
                  scope: _scope,
                  onChanged: _onQuery,
                  onScope: (scope) {
                    setState(() => _scope = scope);
                    _runSearch();
                  },
                  onClear: () {
                    _query.clear();
                    _runSearch();
                  },
                ),
                const SizedBox(height: 16),
                if (searching)
                  _SearchResults(
                    places: _results,
                    districts: _districtResults,
                    saved: widget.saved,
                    onDestination: widget.onOpenDestination,
                    onDistrict: widget.onOpenDistrict,
                  )
                else ...[
                  _ExploreBanner(onTap: widget.onOpenExplore),
                  const SizedBox(height: 20),
                  _SectionHeader(
                    title: 'Popular Destinations',
                    action: 'Explore',
                    onAction: widget.onOpenExplore,
                  ),
                  const SizedBox(height: 10),
                  _PopularRow(
                    popular: _popular,
                    catalog: widget.catalog,
                    saved: widget.saved,
                    onOpen: widget.onOpenDestination,
                  ),
                  const SizedBox(height: 20),
                  AppText(
                    'Upcoming Trip',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: _UpcomingTrip(
                      viewModel: widget.viewModel,
                      onOpenTrip: widget.onOpenTrip,
                      onPlanTrip: widget.onPlanTrip,
                      onRefresh: _refresh,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  PackFeatureCard(onOpen: () => openPackChecker(context)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

final class _Hero extends StatelessWidget {
  const _Hero({
    required this.viewModel,
    required this.unread,
    required this.onProfile,
    required this.onBell,
  });

  final HomeDashboardViewModel viewModel;
  final int unread;
  final VoidCallback onProfile;
  final VoidCallback onBell;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 270,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/home/home_hero.jpg',
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            excludeFromSemantics: true,
            errorBuilder: (context, error, stack) =>
                ColoredBox(color: SoloColors.brand),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x99000000),
                  Color(0x22000000),
                  Color(0xAA073F2C),
                ],
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'SoloMate',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                        ),
                      ),
                      const Spacer(),
                      _CircleButton(
                        buttonKey: const Key('home_bell'),
                        label: unread > 0
                            ? 'Notifications, $unread unread'
                            : 'Notifications',
                        icon: Icons.notifications_none,
                        showDot: unread > 0,
                        onTap: onBell,
                      ),
                      const SizedBox(width: 8),
                      ListenableBuilder(
                        listenable: viewModel,
                        builder: (context, _) {
                          final traveler = viewModel.dashboard?.traveler;
                          final photo = traveler?.photoUrl;
                          if (traveler == null || photo == null) {
                            return _CircleButton(
                              buttonKey: const Key('home_profile_button'),
                              label: 'My profile',
                              icon: Icons.person_outline,
                              onTap: onProfile,
                            );
                          }
                          return Semantics(
                            button: true,
                            label: 'My profile',
                            child: InkWell(
                              key: const Key('home_profile_button'),
                              customBorder: const CircleBorder(),
                              onTap: onProfile,
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: SoloAvatar(
                                  name: traveler.fullName,
                                  photoUrl: photo,
                                  radius: 20,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const Spacer(),
                  ListenableBuilder(
                    listenable: viewModel,
                    builder: (context, _) {
                      final traveler = viewModel.dashboard?.traveler;
                      final first = (traveler?.fullName ?? '')
                          .trim()
                          .split(RegExp(r'\s+'))
                          .first;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            first.isEmpty ? 'Hello!' : 'Hello, $first!',
                            key: const Key('home_greeting'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const AppText(
                            'Where would you like to go next?',
                            style: TextStyle(color: Colors.white, fontSize: 15),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

final class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.buttonKey,
    required this.label,
    required this.icon,
    required this.onTap,
    this.showDot = false,
  });

  final Key buttonKey;
  final String label;
  final IconData icon;
  final bool showDot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.white24,
        shape: const CircleBorder(),
        child: InkWell(
          key: buttonKey,
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, color: Colors.white),
                if (showDot)
                  Positioned(
                    top: 10,
                    right: 11,
                    child: Container(
                      key: const Key('home_bell_dot'),
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF4D4F),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({
    required this.onTrips,
    required this.onConnect,
    required this.onHelp,
  });

  final VoidCallback onTrips;
  final VoidCallback onConnect;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        key: 'shortcut_trip_planning',
        icon: Icons.event_note,
        title: 'Trip Planning',
        sub: 'Plan your route',
        tap: onTrips,
        cardColor: const Color(0xFFF4FCE8),
        iconColor: const Color(0xFF2E7D32),
        iconBackground: const Color(0xFFD7F57A),
      ),
      (
        key: 'shortcut_connect_me',
        icon: Icons.groups,
        title: 'Connect Me',
        sub: 'Meet travelers',
        tap: onConnect,
        cardColor: const Color(0xFFEAF8FF),
        iconColor: const Color(0xFF1565C0),
        iconBackground: const Color(0xFFB9E8FF),
      ),
      (
        key: 'shortcut_help_me',
        icon: Icons.health_and_safety,
        title: 'Help Me',
        sub: 'Get or give help',
        tap: onHelp,
        cardColor: const Color(0xFFFFF3EA),
        iconColor: const Color(0xFFEF6C00),
        iconBackground: const Color(0xFFFFD7B5),
      ),
    ];

    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Card(
              margin: EdgeInsets.zero,
              elevation: 3,
              color: items[i].cardColor,
              shadowColor: Colors.black.withValues(alpha: 0.18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: items[i].iconBackground.withValues(alpha: 0.55),
                ),
              ),
              child: InkWell(
                key: Key(items[i].key),
                borderRadius: BorderRadius.circular(16),
                onTap: items[i].tap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 8,
                  ),
                  child: Column(
                    children: [
                      ShortcutAnimatedArt(
                        index: i,
                        fallbackIcon: items[i].icon,
                        fallbackColor: items[i].iconColor,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        items[i].title,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        items[i].sub,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

final class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.scope,
    required this.onChanged,
    required this.onScope,
    required this.onClear,
  });

  final TextEditingController controller;
  final SearchScope scope;
  final ValueChanged<String> onChanged;
  final ValueChanged<SearchScope> onScope;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            key: const Key('home_search'),
            controller: controller,
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hint: AppText('Search places or districts'),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close),
                      onPressed: onClear,
                    ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        PopupMenuButton<SearchScope>(
          key: const Key('home_search_filter'),
          tooltip: 'Filter search',
          initialValue: scope,
          onSelected: onScope,
          itemBuilder: (_) => const [
            PopupMenuItem(value: SearchScope.all, child: AppText('Everything')),
            PopupMenuItem(value: SearchScope.places, child: AppText('Places')),
            PopupMenuItem(
              value: SearchScope.districts,
              child: AppText('Districts'),
            ),
          ],
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: SoloColors.brand,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.tune,
              color: scope == SearchScope.all
                  ? Colors.white
                  : const Color(0xFFC9EC74),
            ),
          ),
        ),
      ],
    );
  }
}

final class _SearchResults extends StatelessWidget {
  const _SearchResults({
    required this.places,
    required this.districts,
    required this.saved,
    required this.onDestination,
    required this.onDistrict,
  });

  final Future<List<Destination>>? places;
  final Future<List<String>>? districts;
  final SavedPlacesStore saved;
  final ValueChanged<Destination> onDestination;
  final ValueChanged<String> onDistrict;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(List<Destination>, List<String>)>(
      future: Future.wait([
        places ?? Future.value(<Destination>[]),
        districts ?? Future.value(<String>[]),
      ]).then((r) => (r[0] as List<Destination>, r[1] as List<String>)),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: AppText('Search is unavailable right now. Try again.'),
          );
        }
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final (found, matchedDistricts) = snapshot.data!;
        if (found.isEmpty && matchedDistricts.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              key: Key('home_search_empty'),
              child: AppText('No places or districts match your search.'),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final name in matchedDistricts)
              ListTile(
                key: Key('district_result_$name'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.map_outlined),
                title: Text(name),
                subtitle: const AppText('District'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => onDistrict(name),
              ),
            for (final item in found)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DestinationCard(
                  destination: item,
                  store: saved,
                  height: 190,
                  onTap: () => onDestination(item),
                ),
              ),
          ],
        );
      },
    );
  }
}

final class _ExploreBanner extends StatelessWidget {
  const _ExploreBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: const Key('home_explore_banner'),
        onTap: onTap,
        child: SizedBox(
          height: 120,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/home/home_explore_banner.jpg',
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                errorBuilder: (context, error, stack) =>
                    const ColoredBox(color: Color(0xFF159447)),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xCC073F2C), Color(0x00073F2C)],
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppText(
                      'Explore Sri Lanka',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    AppText(
                      'Discover places, district by district',
                      style: TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.action,
    required this.onAction,
    this.actionKey = const Key('home_see_all'),
  });

  final String title;
  final String action;
  final VoidCallback onAction;
  final Key actionKey;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        TextButton(
          key: actionKey,
          onPressed: onAction,
          child: Text(action),
        ),
      ],
    );
  }
}

final class _PopularRow extends StatelessWidget {
  const _PopularRow({
    required this.popular,
    required this.catalog,
    required this.saved,
    required this.onOpen,
  });

  final Loadable<List<PopularDestination>> popular;
  final DestinationCatalog catalog;
  final SavedPlacesStore saved;
  final ValueChanged<Destination> onOpen;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: popular,
      builder: (context, _) {
        final items = popular.data;

        if (items == null) {
          if (popular.failure != null) {
            return Row(
              children: [
                const Expanded(child: AppText('Destinations could not load.')),
                TextButton(
                  key: const Key('home_popular_retry'),
                  onPressed: popular.load,
                  child: const AppText('Retry'),
                ),
              ],
            );
          }
          return const SizedBox(
            height: 150,
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (items.isEmpty) {
          return const AppText('No destinations are available yet.');
        }

        return SizedBox(
          height: PopularDestinationCard.heightFor(context),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) => PopularDestinationCard(
              key: ValueKey(items[index].id),
              place: items[index],
              catalog: catalog,
              saved: saved,
              onOpen: onOpen,
            ),
          ),
        );
      },
    );
  }
}

final class _UpcomingTrip extends StatelessWidget {
  const _UpcomingTrip({
    required this.viewModel,
    required this.onOpenTrip,
    required this.onPlanTrip,
    required this.color,
    required this.onRefresh,
  });

  final HomeDashboardViewModel viewModel;
  final ValueChanged<String> onOpenTrip;
  final VoidCallback onPlanTrip;
  final Color color;
  final VoidCallback onRefresh;

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String _date(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final trips = viewModel.dashboard?.upcomingTrips;

        if (viewModel.status == HomeLoadStatus.failed ||
            viewModel.dashboard?.tripListFailed == true) {
          return Card(
            child: ListTile(
              leading: const Icon(Icons.cloud_off),
              title: const AppText('Trips could not load'),
              trailing: TextButton(
                key: const Key('home_trips_retry'),
                onPressed: viewModel.load,
                child: const AppText('Retry'),
              ),
            ),
          );
        }

        if (viewModel.dashboard == null) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        if (trips == null) {
          return const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Trip planning is not available right now'),
            ),
          );
        }

        final recent = recentHomeTrips(viewModel.dashboard!);
        if (recent.isEmpty) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Icon(Icons.luggage_outlined, size: 36),
                  const SizedBox(height: 8),
                  const AppText(
                    'No upcoming or active trips',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  const AppText('Plan a new trip or view your saved trips.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('home_plan_trip'),
                    onPressed: onPlanTrip,
                    child: const AppText('Plan a trip'),
                  ),
                ],
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final trip in recent)
              _tripCard(trip),
            Align(alignment: Alignment.centerRight, child: TextButton.icon(
              key: const Key('home_trips_refresh'),
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh, size: 16),
              label: const AppText('Refresh'),
            )),
          ],
        );
      },
    );
  }

  Widget _tripCard(HomeUpcomingTrip trip) {
    final days = trip.endDate.difference(trip.startDate).inDays + 1;
    final district = trip.districtName;
    final owner = viewModel.dashboard?.traveler.userId;
    final revision = trip.updatedAtUtc?.toIso8601String() ?? '';
    return Card(
      key: ValueKey('home_trip_${trip.tripId}'),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onOpenTrip(trip.tripId),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            SizedBox(width: 100, child: HomeTripCoverView(
              key: ValueKey('$owner:${trip.tripId}:$revision'),
              tripId: trip.tripId, viewModel: viewModel,
            )),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(trip.tripName, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700)),
              if (district != null && district.isNotEmpty) Text(district),
              Text('${_date(trip.startDate)} – ${_date(trip.endDate)}',
                style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 4),
              Text('$days ${days == 1 ? 'day' : 'days'} · ${trip.statusLabel}',
                style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
            ])),
            const Icon(Icons.chevron_right),
          ]),
        ),
      ),
    );
  }
}
