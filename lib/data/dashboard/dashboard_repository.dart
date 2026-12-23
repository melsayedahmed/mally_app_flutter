import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../transactions/transaction_json.dart';
import 'dashboard_models.dart';
import 'demo_dashboard.dart';

/// Where the dashboard's figures come from. The real implementation will call
/// `GET /api/dashboard/overview?year&month` (+ `/api/ledger`, `/api/payday`)
/// and map the JSON into [DashboardData]; the screen never knows which one it has.
abstract interface class DashboardRepository {
  /// Throws [DashboardLoadFailure] when the figures can't be loaded.
  Future<DashboardData> fetchOverview({required int year, required int month});

  /// The figures as last loaded on this phone (the encrypted offline copy), without the network; null when
  /// there are none. Shown at once on opening while [fetchOverview] brings the current ones.
  Future<DashboardData?> savedOverview({required int year, required int month});
}

class DashboardLoadFailure implements Exception {
  const DashboardLoadFailure(this.message);

  /// Arabic key for `context.t`.
  final String message;
}

/// Which state the demo shows: `--dart-define=MALLY_DEMO_STATE=empty|error`
/// (default: figures). Lets every state of the screen be reviewed on a phone.
enum DemoScenario {
  data,
  empty,
  error;

  static DemoScenario fromEnvironment() => switch (const String.fromEnvironment('MALLY_DEMO_STATE')) {
        'empty' => DemoScenario.empty,
        'error' => DemoScenario.error,
        _ => DemoScenario.data,
      };
}

/// DEMO: invented figures after a short, network-like delay. Never contacts the API.
class DemoDashboardRepository implements DashboardRepository {
  DemoDashboardRepository({this.scenario = DemoScenario.data, this.latency = const Duration(milliseconds: 650)});

  final DemoScenario scenario;
  final Duration latency;

  @override
  Future<DashboardData> fetchOverview({required int year, required int month}) async {
    await Future<void>.delayed(latency);
    return switch (scenario) {
      DemoScenario.data => demoDashboard(DateTime.now(), year: year, month: month),
      DemoScenario.empty => demoEmptyDashboard(DateTime.now(), year: year, month: month),
      DemoScenario.error => throw const DashboardLoadFailure('تعذر الاتصال بالخادم. حاول مرة أخرى بعد قليل.'),
    };
  }

  /// Demo figures are invented on every load: nothing is kept.
  @override
  Future<DashboardData?> savedOverview({required int year, required int month}) async => null;
}


/// The server: `GET /api/dashboard/overview` (the month's figures), with the
/// month's movements (`/api/ledger`), the next payday (`/api/payday`), the
/// month's association installments (`/api/associations/obligations`) and the
/// journey (`/api/gamification`) — the same sources as the web's phone dashboard.
/// Only the overview is essential; the side panels fall back to empty.
class ApiDashboardRepository implements DashboardRepository {
  ApiDashboardRepository(this._api);

  final ApiClient _api;

  Future<Object?> _optional(Future<dynamic> call) async {
    try {
      return await call;
    } on ApiException catch (e) {
      if (e.isUnauthorized) rethrow;
      return null;
    }
  }

  static Trend _trend(Json? c) => c == null
      ? const Trend(direction: TrendDirection.same)
      : Trend(
          direction: switch (c['direction']) {
            'up' => TrendDirection.up,
            'down' => TrendDirection.down,
            _ => TrendDirection.same,
          },
          changePercent: c.str('changePercent'),
          favorable: c['favorable'] as bool?,
        );

  static BudgetStatus _status(String? s) => switch (s) {
        'over_budget' => BudgetStatus.overBudget,
        'near_limit' => BudgetStatus.nearLimit,
        _ => BudgetStatus.normal,
      };

  @override
  Future<DashboardData> fetchOverview({required int year, required int month}) async {
    final period = {'year': year, 'month': month};
    final Json overview;
    final List<Object?> side;
    try {
      final results = await Future.wait<Object?>([
        _api.get('/dashboard/overview', query: period),
        _optional(_api.get('/ledger', query: period)),
        _optional(_api.get('/payday')),
        _optional(_api.get('/associations/obligations', query: period)),
        _optional(_api.get('/gamification')),
      ]);
      overview = results.first as Json;
      side = results.sublist(1);
    } on ApiException catch (e) {
      throw DashboardLoadFailure(e.message);
    }
    return _build(year, month, overview, side);
  }

  /// The same five reads as [fetchOverview], from the offline copy only (the overview is required).
  @override
  Future<DashboardData?> savedOverview({required int year, required int month}) async {
    final period = {'year': year, 'month': month};
    try {
      final saved = await Future.wait<Object?>([
        _api.savedCopy('/dashboard/overview', query: period),
        _api.savedCopy('/ledger', query: period),
        _api.savedCopy('/payday'),
        _api.savedCopy('/associations/obligations', query: period),
        _api.savedCopy('/gamification'),
      ]);
      final overview = saved.first;
      if (overview is! Json) return null;
      return _build(year, month, overview, saved.sublist(1));
    } catch (_) {
      // A copy in an older shape is simply not shown: the network answer follows.
      return null;
    }
  }

  DashboardData _build(int year, int month, Json overview, List<Object?> side) {
    final kpis = overview.obj('kpis');
    final savings = overview.obj('savings');
    final comparison = {for (final c in overview.list('comparison')) c['key']: c};
    final wallets = overview.list('wallets');
    final totals = overview.obj('budgetTotals');
    final alerts = overview.obj('budgetAlerts');
    final certificates = overview.obj('investments').obj('certificates');

    final upcoming = <UpcomingItem>[];
    final next = (side[1] as Json?)?['next'] as Json?;
    if (next != null) {
      final remaining = next.obj('totals').moneyOrNull('remainingPlanned');
      upcoming.add(UpcomingItem(kind: UpcomingKind.payday, title: '', date: next.day('expectedDate'), daysUntil: next['daysUntil'] as int? ?? 0, amount: remaining));
    }
    final today = DateTime.now();
    for (final o in (side[2] as Json?)?.list('items') ?? const <Json>[]) {
      final due = o.day('dueDate');
      upcoming.add(UpcomingItem(
        kind: UpcomingKind.association,
        title: o['name'] as String,
        date: due,
        daysUntil: DateTime.utc(due.year, due.month, due.day).difference(DateTime.utc(today.year, today.month, today.day)).inDays,
        amount: o.money('amount'),
        paid: o['paid'] as bool? ?? false,
        partial: o['status'] == 'partial',
        remaining: o.moneyOrNull('remainingAmount'),
        installmentNumber: o['installmentNumber'] as int?,
      ));
    }
    final nextReturn = certificates['nextReturn'] as Json?;
    if (nextReturn != null) {
      final due = nextReturn.day('dueDate');
      upcoming.add(UpcomingItem(
        kind: UpcomingKind.certificateReturn,
        title: nextReturn['certificateNumber'] as String,
        date: due,
        daysUntil: DateTime.utc(due.year, due.month, due.day).difference(DateTime.utc(today.year, today.month, today.day)).inDays,
        amount: nextReturn.money('expectedAmount'),
        overdue: certificates['overdueReturns'] as int? ?? 0,
      ));
    }

    final game = side[3] as Json?;
    final level = game?['level'] as Json?;
    final journey = level == null
        ? const JourneySummary(level: 1, title: 'مبتدئ', totalXp: 0, nextLevelXp: null, progress: 0, streakDays: 0)
        : JourneySummary(
            level: level['level'] as int,
            title: level['title'] as String,
            totalXp: level['totalXp'] as int,
            nextLevelXp: level['nextLevelXp'] as int?,
            progress: ((level['progressPercent'] as num?) ?? 0).clamp(0, 100) / 100,
            streakDays: (game!['streak'] as Json?)?['current'] as int? ?? 0,
          );

    BudgetAlert alert(Json l) => BudgetAlert(name: l['name'] as String, colorHex: l.colorOrNull('color') ?? 0xFF64748B, actual: l.money('actual'), budget: l.money('budget'), usagePercent: l.str('usagePercent') ?? '0', status: _status(l.str('status')));
    final top = overview['topWallet'] as Json?;
    final categories = overview.list('expensesByCategory');

    return DashboardData(
      isDemo: false,
      year: year,
      month: month,
      currency: (overview['view'] as Json?)?.str('currency') ?? 'EGP',
      totalWalletBalance: kpis.money('totalWalletBalance'),
      creditCardDebt: kpis.money('creditCardDebt'),
      monthlyIncome: kpis.money('monthlyIncome'),
      monthlyExpenses: kpis.money('monthlyExpenses'),
      net: kpis.money('net'),
      savingsState: switch (savings['state']) {
        'deficit' => SavingsState.deficit,
        'break_even' => SavingsState.breakEven,
        _ => SavingsState.saving,
      },
      savingsRatePercent: savings.str('ratePercent'),
      incomeTrend: _trend(comparison['income']),
      expensesTrend: _trend(comparison['expenses']),
      journey: journey,
      recent: [for (final r in (side[0] as List? ?? const []).take(8)) ledgerMovementFromJson(r as Json)],
      upcoming: upcoming,
      budget: BudgetSummary(
        totalActual: totals.money('totalActual'),
        totalBudget: totals.money('totalBudget'),
        usagePercent: totals.str('overallUsagePercent'),
        status: _status(totals.str('overallStatus')),
        budgetedCount: totals['budgetedCount'] as int? ?? 0,
      ),
      budgetAlerts: [for (final l in alerts.list('overBudget')) alert(l), for (final l in alerts.list('nearLimit')) alert(l)],
      topCategory: categories.isEmpty ? null : categories.first['name'] as String,
      topCategories: [
        for (final c in categories.take(3))
          if (c['id'] is int) (id: c['id'] as int, name: c['name'] as String),
      ],
      walletCount: wallets.where((w) => w['isCard'] != true).length,
      topWalletName: top?.str('name'),
      days: [
        for (final week in ((overview['calendar'] as Json?)?['weeks'] as List?) ?? const <Object?>[])
          for (final cell in (week as List?) ?? const <Object?>[])
            if (cell is Json) DaySpending(date: cell.day('date'), total: cell.money('total'), count: cell['count'] as int? ?? 0),
      ],
    );
  }
}
