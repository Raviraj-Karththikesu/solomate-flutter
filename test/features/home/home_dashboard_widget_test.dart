import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/core/theme/solo_theme.dart';
import 'package:solomate_flutter/features/home/application/use_cases/get_home_dashboard.dart';
import 'package:solomate_flutter/features/home/domain/entities/home_dashboard.dart';
import 'package:solomate_flutter/features/home/domain/repositories/home_dashboard_repository.dart';
import 'package:solomate_flutter/features/home/presentation/views/home_dashboard_view.dart';
import 'package:solomate_flutter/features/home/presentation/view_models/home_dashboard_view_model.dart';

final class _Repository implements HomeDashboardRepository {
  _Repository(this.load);
  final Future<HomeDashboard> Function() load;

  @override
  Future<HomeDashboard> getDashboard() => load();
}

const _traveler = HomeTraveler(
  userId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  fullName: 'Asha Kumar',
);

Future<void> pumpHome(
  WidgetTester tester,
  HomeDashboardViewModel vm, {
  bool isPreview = false,
  VoidCallback? onOpenTrips,
}) async {
  await tester.binding.setSurfaceSize(const Size(390, 844));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: SoloTheme.light,
      home: HomeDashboardView(
        viewModel: vm,
        isPreview: isPreview,
        onOpenTrips: onOpenTrips,
      ),
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'unavailable upcoming-trip adapter is not misrepresented as empty',
    (tester) async {
      final vm = HomeDashboardViewModel(
        GetHomeDashboard(
          _Repository(
            () async =>
                const HomeDashboard(traveler: _traveler, upcomingTrips: null),
          ),
        ),
      );
      addTearDown(vm.dispose);
      await pumpHome(tester, vm);
      expect(find.text('Asha!'), findsOneWidget);
      expect(find.byKey(const Key('home-trips-unavailable')), findsOneWidget);
      expect(find.text('No upcoming trips yet'), findsNothing);
      expect(find.text('View trips'), findsNothing);
    },
  );

  testWidgets('actual empty upcoming-trip list displays truthful empty state', (
    tester,
  ) async {
    final vm = HomeDashboardViewModel(
      GetHomeDashboard(
        _Repository(
          () async =>
              const HomeDashboard(traveler: _traveler, upcomingTrips: []),
        ),
      ),
    );
    addTearDown(vm.dispose);
    await pumpHome(tester, vm);
    expect(find.byKey(const Key('home-trips-empty')), findsOneWidget);
    expect(find.byKey(const Key('home-trips-unavailable')), findsNothing);
  });

  testWidgets('real upcoming trip data is presented without fake totals', (
    tester,
  ) async {
    final vm = HomeDashboardViewModel(
      GetHomeDashboard(
        _Repository(
          () async => HomeDashboard(
            traveler: _traveler,
            upcomingTrips: [
              HomeUpcomingTrip(
                tripId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
                tripName: 'Ella Adventure',
                startDate: DateTime.utc(2026, 12, 2),
                endDate: DateTime.utc(2026, 12, 5),
              ),
            ],
          ),
        ),
      ),
    );
    addTearDown(vm.dispose);
    await pumpHome(tester, vm);
    expect(find.text('Ella Adventure'), findsOneWidget);
    expect(find.byKey(const Key('home-trips-list')), findsOneWidget);
  });

  testWidgets('unwired routes are hidden; approved callback works', (
    tester,
  ) async {
    final vm = HomeDashboardViewModel(
      GetHomeDashboard(
        _Repository(
          () async =>
              const HomeDashboard(traveler: _traveler, upcomingTrips: []),
        ),
      ),
    );
    addTearDown(vm.dispose);
    var navigationCount = 0;
    await pumpHome(tester, vm, onOpenTrips: () => navigationCount++);
    expect(find.text('View trips'), findsOneWidget);
    await tester.tap(find.text('View trips'));
    await tester.pump();
    expect(navigationCount, 1);
  });

  testWidgets('preview is clearly labeled and does not claim live API', (
    tester,
  ) async {
    final vm = HomeDashboardViewModel(
      GetHomeDashboard(
        _Repository(
          () async =>
              const HomeDashboard(traveler: _traveler, upcomingTrips: null),
        ),
      ),
    );
    addTearDown(vm.dispose);
    await pumpHome(tester, vm, isPreview: true);
    expect(find.byKey(const Key('home-preview-label')), findsOneWidget);
    expect(
      find.textContaining('no live authentication or API'),
      findsOneWidget,
    );
  });

  testWidgets('safe unavailable API failure shows only retryable error state', (
    tester,
  ) async {
    final vm = HomeDashboardViewModel(
      GetHomeDashboard(
        _Repository(
          () async => throw const ApiFailure(ApiErrorKind.unavailable),
        ),
      ),
    );
    addTearDown(vm.dispose);
    await pumpHome(tester, vm);
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
}
