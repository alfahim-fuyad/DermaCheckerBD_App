/// Renders DashboardScreen headlessly at phone size and saves a golden
/// image so layout bugs (e.g. the blank white card at the top) can be
/// seen and verified without an emulator:
///   flutter test test/dashboard_golden_test.dart --update-goldens
import 'package:derma_checker_bd/core/network/api_client.dart';
import 'package:derma_checker_bd/models/app_models.dart';
import 'package:derma_checker_bd/models/prediction_models.dart';
import 'package:derma_checker_bd/models/user_models.dart';
import 'package:derma_checker_bd/providers/providers.dart';
import 'package:derma_checker_bd/screens/dashboard/dashboard_screen.dart';
import 'package:derma_checker_bd/services/content_services.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuth extends AuthController {
  @override
  AuthState build() => const AuthState(
        token: 'test-token',
        user: DCUser(id: 1, username: 'alfahim', firstName: 'Al'),
        bootstrapped: true,
      );
}

class _FakeDashboardService extends DashboardService {
  _FakeDashboardService() : super(ApiClient());

  static const _record = PredictionRecord(
    referenceId: 'DC-TEST-001',
    imageName: 'lesion_back.jpg',
    predictedClass: 'nv',
    predictedName: 'Melanocytic Nevi',
    category: 'benign',
    confidence: 0.93,
    confidencePercent: 93,
    createdAt: '2026-12-14T10:00:00Z',
  );

  @override
  Future<DashboardData> load({required String token}) async {
    return const DashboardData(
      stats: DashboardStats(
        totalPredictions: 12,
        trackedLesions: 3,
        reportsAvailable: 5,
      ),
      dailyCounts: [
        DailyCount(date: '2026-12-09', count: 2),
        DailyCount(date: '2026-12-10', count: 1),
        DailyCount(date: '2026-12-11', count: 0),
        DailyCount(date: '2026-12-12', count: 3),
        DailyCount(date: '2026-12-13', count: 1),
        DailyCount(date: '2026-12-14', count: 4),
        DailyCount(date: '2026-12-15', count: 1),
      ],
      classDistribution: [
        ClassDistribution(code: 'nv', name: 'Melanocytic Nevi', category: 'benign', count: 8),
        ClassDistribution(code: 'mel', name: 'Melanoma', category: 'malignant', count: 2),
        ClassDistribution(code: 'bcc', name: 'Basal Cell Carcinoma', category: 'malignant', count: 1),
        ClassDistribution(code: 'bkl', name: 'Benign Keratosis-like Lesions', category: 'benign', count: 1),
      ],
      recentPredictions: [_record, _record, _record],
    );
  }
}

void main() {
  testWidgets('dashboard renders fully at phone size', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(_FakeAuth.new),
          dashboardServiceProvider.overrideWithValue(_FakeDashboardService()),
        ],
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 2));

    await expectLater(
      find.byType(DashboardScreen),
      matchesGoldenFile('goldens/dashboard_phone.png'),
    );
  });
}
