import 'package:flutter/material.dart';

import '../../../../core/theme/solo_theme.dart';
import '../../application/use_cases/get_home_dashboard.dart';
import '../../domain/entities/home_dashboard.dart';
import '../../domain/repositories/home_dashboard_repository.dart';
import '../view_models/home_dashboard_view_model.dart';
import 'home_dashboard_view.dart';

/// Feature-only design preview. Run with:
/// flutter run -d chrome -t lib/features/home/presentation/views/home_preview.dart
/// This entrypoint never activates login, live APIs or central routing.
void main() => runApp(const HomePreviewApp());

final class HomePreviewApp extends StatefulWidget {
  const HomePreviewApp({super.key});

  @override
  State<HomePreviewApp> createState() => _HomePreviewAppState();
}

final class _HomePreviewAppState extends State<HomePreviewApp> {
  late final HomeDashboardViewModel _viewModel = HomeDashboardViewModel(
    GetHomeDashboard(const _PreviewHomeRepository()),
  );

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SoloMate Home · Design Preview',
      debugShowCheckedModeBanner: false,
      theme: SoloTheme.light,
      home: HomeDashboardView(viewModel: _viewModel, isPreview: true),
    );
  }
}

final class _PreviewHomeRepository implements HomeDashboardRepository {
  const _PreviewHomeRepository();

  @override
  Future<HomeDashboard> getDashboard() async {
    // Identifies itself as preview data; never presented as a live account.
    return const HomeDashboard(
      traveler: HomeTraveler(
        userId: '00000000-0000-4000-8000-000000000001',
        fullName: 'Preview Traveler',
      ),
      upcomingTrips: null,
    );
  }
}
