import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mally/data/dashboard/dashboard_models.dart';
import 'package:mally/data/dashboard/dashboard_repository.dart';
import 'package:mally/data/dashboard/demo_dashboard.dart';
import 'package:mally/features/dashboard/dashboard_controller.dart';

/// Opening the home page: this month's figures as last loaded on the phone show at once, then the current ones
/// replace them; a failed refresh keeps the saved ones on screen; no saved copy → the usual loading state.
class _Repo implements DashboardRepository {
  _Repo(this.saved);

  final DashboardData? saved;
  final fresh = Completer<DashboardData>();

  @override
  Future<DashboardData> fetchOverview({required int year, required int month}) => fresh.future;

  @override
  Future<DashboardData?> savedOverview({required int year, required int month}) async => saved;
}

void main() {
  final now = DateTime(2026, 12, 22);
  final old = demoDashboard(now, year: 2026, month: 12);
  final current = demoEmptyDashboard(now, year: 2026, month: 12);

  test('the saved figures show at once, then the current ones replace them', () async {
    final repo = _Repo(old);
    final c = DashboardController(repo, year: 2026, month: 12);
    final loading = c.load();
    await Future<void>.delayed(Duration.zero);
    expect(c.value, isA<DashboardLoaded>().having((s) => s.data, 'data', same(old)).having((s) => s.refreshing, 'refreshing', true));
    repo.fresh.complete(current);
    await loading;
    expect(c.value, isA<DashboardLoaded>().having((s) => s.data, 'data', same(current)).having((s) => s.refreshing, 'refreshing', false));
  });

  test('a failed refresh keeps the saved figures', () async {
    final repo = _Repo(old);
    final c = DashboardController(repo, year: 2026, month: 12);
    final loading = c.load();
    await Future<void>.delayed(Duration.zero);
    repo.fresh.completeError(const DashboardLoadFailure('تعذر الاتصال بالخادم. حاول مرة أخرى بعد قليل.'));
    await loading;
    expect(c.value, isA<DashboardLoaded>().having((s) => s.data, 'data', same(old)));
  });

  test('nothing saved: loading, then the figures', () async {
    final repo = _Repo(null);
    final c = DashboardController(repo, year: 2026, month: 12);
    final loading = c.load();
    await Future<void>.delayed(Duration.zero);
    expect(c.value, isA<DashboardLoading>());
    repo.fresh.complete(current);
    await loading;
    expect(c.value, isA<DashboardLoaded>().having((s) => s.data, 'data', same(current)));
  });
}
