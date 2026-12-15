import '../../core/money/money.dart';
import '../transactions/transaction_models.dart';

/// The parts of `GET /api/dashboard/overview` (DashboardOverview in
/// packages/shared) that the phone dashboard shows, with money kept exact.
/// Field names follow the API so the real mapping is a straight `fromJson` later.
class DashboardData {
  const DashboardData({
    required this.isDemo,
    required this.year,
    required this.month,
    required this.currency,
    required this.totalWalletBalance,
    required this.creditCardDebt,
    required this.monthlyIncome,
    required this.monthlyExpenses,
    required this.net,
    required this.savingsState,
    required this.savingsRatePercent,
    required this.incomeTrend,
    required this.expensesTrend,
    required this.journey,
    required this.recent,
    required this.upcoming,
    required this.budget,
    required this.budgetAlerts,
    required this.topCategory,
    required this.walletCount,
    required this.topWalletName,
    this.days = const [],
    this.topCategories = const [],
  });

  /// Demo figures for design review — never shown without the demo notice.
  final bool isDemo;
  final int year;
  final int month;
  final String currency;
  final Money totalWalletBalance;
  final Money creditCardDebt;
  final Money monthlyIncome;
  final Money monthlyExpenses;
  final Money net;
  final SavingsState savingsState;

  /// As the API sends it ("23.5"), or null when there is no income.
  final String? savingsRatePercent;
  final Trend incomeTrend;
  final Trend expensesTrend;
  final JourneySummary journey;
  /// The month's latest wallet movements (`GET /api/ledger`), newest first.
  final List<LedgerMovement> recent;
  final List<UpcomingItem> upcoming;
  final BudgetSummary budget;
  final List<BudgetAlert> budgetAlerts;
  final String? topCategory;
  final int walletCount;
  final String? topWalletName;

  /// The month's expenses day by day (the overview's `calendar`, the web's «المصروف اليومي»); every day of the
  /// month, zero included. Empty when not sent.
  final List<DaySpending> days;

  /// The month's expense categories by amount, largest first (at most 3; the home-screen widget's buttons).
  final List<({int id, String name})> topCategories;
}

enum SavingsState { saving, deficit, breakEven }

enum TrendDirection { up, down, same }

/// One comparison with the previous month (ComparisonItem).
class Trend {
  const Trend({required this.direction, this.changePercent, this.favorable});

  final TrendDirection direction;
  final String? changePercent;
  final bool? favorable;
}

class JourneySummary {
  const JourneySummary({required this.level, required this.title, required this.totalXp, required this.nextLevelXp, required this.progress, required this.streakDays});

  final int level;

  /// The level's stage title (JOURNEY_STAGES), an Arabic key.
  final String title;
  final int totalXp;
  final int? nextLevelXp;

  /// 0–1, from the API's progressPercent.
  final double progress;
  final int streakDays;
}

enum UpcomingKind { payday, association, certificateReturn }

class UpcomingItem {
  const UpcomingItem({required this.kind, required this.title, required this.date, required this.daysUntil, required this.amount, this.paid, this.partial = false, this.remaining, this.installmentNumber, this.overdue = 0});

  final UpcomingKind kind;

  /// A name the user entered (association, certificate number) — never translated.
  final String title;
  final DateTime date;
  final int daysUntil;
  /// Null: the payday has no expected amount yet («لا يوجد مبلغ متوقع»).
  final Money? amount;
  final bool? paid;

  /// An association installment paid in part; [remaining] is what is left.
  final bool partial;
  final Money? remaining;
  final int? installmentNumber;

  /// Certificate returns past due (shown on the next return).
  final int overdue;
}

enum BudgetStatus { normal, nearLimit, overBudget }

class BudgetSummary {
  const BudgetSummary({required this.totalActual, required this.totalBudget, required this.usagePercent, required this.status, this.budgetedCount = 1});

  final Money totalActual;
  final Money totalBudget;

  /// Null when no budget is set.
  final String? usagePercent;
  final BudgetStatus status;

  /// Categories with a budget (0: nothing to compare against).
  final int budgetedCount;
}

class BudgetAlert {
  const BudgetAlert({required this.name, required this.colorHex, required this.actual, required this.budget, required this.usagePercent, required this.status});

  final String name;
  final int colorHex;
  final Money actual;
  final Money budget;
  final String usagePercent;
  final BudgetStatus status;
}

/// One day's expenses (the overview's calendar cell).
class DaySpending {
  const DaySpending({required this.date, required this.total, required this.count});

  final DateTime date;
  final Money total;
  final int count;
}
