import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/features/home/application/use_cases/get_home_dashboard.dart';
import 'package:solomate_flutter/features/home/domain/entities/home_dashboard.dart';
import 'package:solomate_flutter/features/home/domain/repositories/home_dashboard_repository.dart';
import 'package:solomate_flutter/features/home/presentation/view_models/home_dashboard_view_model.dart';

const _fixture = HomeDashboard(
  traveler: HomeTraveler(
    userId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    fullName: 'Asha Kumar',
  ),
  upcomingTrips: null,
);

final class _Repository implements HomeDashboardRepository {
  _Repository(this.handle);

  final Future<HomeDashboard> Function() handle;
  int calls = 0;

  @override
  Future<HomeDashboard> getDashboard() {
    calls++;
    return handle();
  }
}

void main() {
  test('initial state is idle with no invented dashboard', () {
    final viewModel = HomeDashboardViewModel(
      GetHomeDashboard(_Repository(() async => _fixture)),
    );
    expect(viewModel.status, HomeLoadStatus.idle);
    expect(viewModel.dashboard, isNull);
    viewModel.dispose();
  });

  test('load transitions through loading to ready', () async {
    final pending = Completer<HomeDashboard>();
    final viewModel = HomeDashboardViewModel(
      GetHomeDashboard(_Repository(() => pending.future)),
    );
    final task = viewModel.load();
    expect(viewModel.status, HomeLoadStatus.loading);
    expect(viewModel.dashboard, isNull);
    pending.complete(_fixture);
    await task;
    expect(viewModel.status, HomeLoadStatus.ready);
    expect(viewModel.dashboard?.traveler.fullName, 'Asha Kumar');
    viewModel.dispose();
  });

  test(
    'centralized API failure is retained without raw exception details',
    () async {
      final repository = _Repository(
        () async => throw const ApiFailure(ApiErrorKind.unavailable),
      );
      final viewModel = HomeDashboardViewModel(GetHomeDashboard(repository));
      await viewModel.load();
      expect(viewModel.status, HomeLoadStatus.failed);
      expect(viewModel.failure?.kind, ApiErrorKind.unavailable);
      expect(viewModel.dashboard, isNull);
      viewModel.dispose();
    },
  );

  test('unexpected repository exceptions use safe transport failure', () async {
    final repository = _Repository(
      () async => throw StateError('private details'),
    );
    final viewModel = HomeDashboardViewModel(GetHomeDashboard(repository));
    await viewModel.load();
    expect(viewModel.status, HomeLoadStatus.failed);
    expect(viewModel.failure?.kind, ApiErrorKind.transport);
    viewModel.dispose();
  });

  test('retry GET triggers another repository call', () async {
    var attempt = 0;
    final repository = _Repository(() async {
      attempt++;
      if (attempt == 1) throw const ApiFailure(ApiErrorKind.unavailable);
      return _fixture;
    });
    final viewModel = HomeDashboardViewModel(GetHomeDashboard(repository));
    await viewModel.load();
    expect(viewModel.status, HomeLoadStatus.failed);
    await viewModel.load();
    expect(viewModel.status, HomeLoadStatus.ready);
    expect(repository.calls, 2);
    viewModel.dispose();
  });

  test('out-of-order GET completion cannot replace newer result', () async {
    final first = Completer<HomeDashboard>();
    final second = Completer<HomeDashboard>();
    var request = 0;
    final repository = _Repository(() {
      request++;
      return request == 1 ? first.future : second.future;
    });
    final viewModel = HomeDashboardViewModel(GetHomeDashboard(repository));
    final firstLoad = viewModel.load();
    final secondLoad = viewModel.load();
    second.complete(_fixture);
    await secondLoad;
    final newerDashboard = viewModel.dashboard;
    first.complete(
      const HomeDashboard(
        traveler: HomeTraveler(
          userId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
          fullName: 'Old Result',
        ),
        upcomingTrips: [],
      ),
    );
    await firstLoad;
    expect(viewModel.dashboard, same(newerDashboard));
    viewModel.dispose();
  });

  test('completion after dispose does not update listeners', () async {
    final pending = Completer<HomeDashboard>();
    final viewModel = HomeDashboardViewModel(
      GetHomeDashboard(_Repository(() => pending.future)),
    );
    final task = viewModel.load();
    viewModel.dispose();
    pending.complete(_fixture);
    await task;
  });
}
