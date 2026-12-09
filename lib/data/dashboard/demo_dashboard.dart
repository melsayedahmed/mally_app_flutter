import '../../core/money/money.dart';
import '../transactions/transaction_models.dart';
import 'dashboard_models.dart';

/// DEMO DATA for the visual review of the dashboard. Every figure here is
/// invented and is shown with a "demo data" notice; nothing comes from, or
/// goes to, the Mally API. Amounts are exact decimal strings, like the API's.
DashboardData demoDashboard(DateTime now, {int? year, int? month}) {
  final today = DateTime(now.year, now.month, now.day);
  final y = year ?? now.year;
  final m = month ?? now.month;
  final current = y == now.year && m == now.month;
  // An earlier month: its movements sit at that month's end, with a second (still consistent) set of figures.
  final anchor = current ? today : DateTime(y, m + 1, 0);
  // Calendar arithmetic (not Durations), so a daylight-saving change can't move an entry to another day.
  DateTime ago(int days) => DateTime(anchor.year, anchor.month, anchor.day - days);
  DateTime ahead(int days) => DateTime(today.year, today.month, today.day + days);
  return DashboardData(
    isDemo: true,
    year: y,
    month: m,
    currency: 'EGP',
    totalWalletBalance: Money.parse('48250.75'),
    creditCardDebt: Money.parse('3400.00'),
    monthlyIncome: Money.parse(current ? '22500.00' : '21380.00'),
    monthlyExpenses: Money.parse(current ? '14830.40' : '16945.50'),
    net: Money.parse(current ? '7669.60' : '4434.50'),
    savingsState: SavingsState.saving,
    savingsRatePercent: current ? '34.09' : '20.74',
    incomeTrend: current ? const Trend(direction: TrendDirection.up, changePercent: '5.2', favorable: true) : const Trend(direction: TrendDirection.down, changePercent: '1.8', favorable: false),
    expensesTrend: current ? const Trend(direction: TrendDirection.down, changePercent: '8.1', favorable: true) : const Trend(direction: TrendDirection.up, changePercent: '6.4', favorable: false),
    journey: const JourneySummary(level: 7, title: 'المنظّم المالي', totalXp: 1520, nextLevelXp: 1750, progress: 0.425, streakDays: 6),
    recent: [
      LedgerMovement(kind: MovementKind.expense, sourceId: 1, walletId: 0, walletName: 'كاش', currency: 'EGP', date: anchor, amount: Money.parse('1250.00'), description: 'سوبر ماركت', createdAt: anchor),
      LedgerMovement(kind: MovementKind.expense, sourceId: 2, walletId: 0, walletName: 'إنستاباي', currency: 'EGP', date: ago(1), amount: Money.parse('640.25'), description: 'فاتورة كهرباء', createdAt: ago(1)),
      LedgerMovement(kind: MovementKind.transferIn, sourceId: 3, walletId: 0, walletName: 'كاش', currency: 'EGP', date: ago(2), amount: Money.parse('3000.00'), description: null, createdAt: ago(2)),
      LedgerMovement(kind: MovementKind.transferOut, sourceId: 4, walletId: 0, walletName: 'البنك', currency: 'EGP', date: ago(2), amount: Money.parse('3000.00'), description: null, createdAt: ago(2)),
      LedgerMovement(kind: MovementKind.income, sourceId: 5, walletId: 0, walletName: 'البنك', currency: 'EGP', date: ago(4), amount: Money.parse('20000.00'), description: 'مرتب', createdAt: ago(4)),
    ],
    // Same order as the web: the next payday, the month's association installments, the next certificate return.
    upcoming: [
      UpcomingItem(kind: UpcomingKind.payday, title: '', date: ahead(23), daysUntil: 23, amount: Money.parse('17350.00')),
      UpcomingItem(kind: UpcomingKind.association, title: 'جمعية العيلة', date: ahead(5), daysUntil: 5, amount: Money.parse('2000.00'), paid: false, installmentNumber: 4),
      UpcomingItem(kind: UpcomingKind.certificateReturn, title: '7781', date: ahead(10), daysUntil: 10, amount: Money.parse('1625.00')),
    ],
    budget: current
        ? BudgetSummary(totalActual: Money.parse('9420.00'), totalBudget: Money.parse('12000.00'), usagePercent: '78.5', status: BudgetStatus.normal)
        : BudgetSummary(totalActual: Money.parse('12480.00'), totalBudget: Money.parse('12000.00'), usagePercent: '104', status: BudgetStatus.overBudget),
    budgetAlerts: [
      BudgetAlert(name: 'مطاعم', colorHex: 0xFFF97316, actual: Money.parse('2150.00'), budget: Money.parse('2000.00'), usagePercent: '107.5', status: BudgetStatus.overBudget),
      BudgetAlert(name: 'مواصلات', colorHex: 0xFF0EA5E9, actual: Money.parse('1360.00'), budget: Money.parse('1600.00'), usagePercent: '85', status: BudgetStatus.nearLimit),
    ],
    topCategory: 'بقالة',
    walletCount: 4,
    topWalletName: 'البنك',
    // An invented pattern: a few expenses most days up to today (or the month's end), none after.
    days: [
      for (var d = 1; d <= DateTime(y, m + 1, 0).day; d++)
        () {
          final spent = d <= anchor.day && d % 6 != 0;
          final amount = spent ? (120 + (d * 37) % 480 + (d % 7 == 4 ? 900 : 0)) : 0;
          return DaySpending(date: DateTime(y, m, d), total: Money.parse('$amount.00'), count: spent ? 1 + d % 3 : 0);
        }(),
    ],
  );
}

/// DEMO: a brand-new account with no wallet yet (the web's «مرحباً بك في مالي» state).
DashboardData demoEmptyDashboard(DateTime now, {int? year, int? month}) => DashboardData(
      isDemo: true,
      year: year ?? now.year,
      month: month ?? now.month,
      currency: 'EGP',
      totalWalletBalance: Money.zero,
      creditCardDebt: Money.zero,
      monthlyIncome: Money.zero,
      monthlyExpenses: Money.zero,
      net: Money.zero,
      savingsState: SavingsState.breakEven,
      savingsRatePercent: null,
      incomeTrend: const Trend(direction: TrendDirection.same),
      expensesTrend: const Trend(direction: TrendDirection.same),
      journey: const JourneySummary(level: 1, title: 'مبتدئ', totalXp: 0, nextLevelXp: 100, progress: 0, streakDays: 0),
      recent: const [],
      upcoming: const [],
      budget: BudgetSummary(totalActual: Money.zero, totalBudget: Money.zero, usagePercent: null, status: BudgetStatus.normal, budgetedCount: 0),
      budgetAlerts: const [],
      topCategory: null,
      walletCount: 0,
      topWalletName: null,
    );
