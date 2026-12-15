import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/core/widgets/home_widgets.dart';
import 'package:mally/data/dashboard/dashboard_models.dart';


/// «فاضل كام» on the home-screen widget: what's left of the month's income ÷ the days until payday (or the month's
/// end), today included. Illustrative numbers.
void main() {
  DashboardData month({required String income, required String expenses, List<UpcomingItem> upcoming = const []}) => DashboardData(
        isDemo: false,
        year: 2026,
        month: 12,
        currency: 'EGP',
        totalWalletBalance: Money.zero,
        creditCardDebt: Money.zero,
        monthlyIncome: Money.parse(income),
        monthlyExpenses: Money.parse(expenses),
        net: Money.zero,
        savingsState: SavingsState.breakEven,
        savingsRatePercent: null,
        incomeTrend: const Trend(direction: TrendDirection.same),
        expensesTrend: const Trend(direction: TrendDirection.same),
        journey: const JourneySummary(level: 1, title: 'مبتدئ', totalXp: 0, nextLevelXp: 100, progress: 0, streakDays: 0),
        recent: const [],
        upcoming: upcoming,
        budget: BudgetSummary(totalActual: Money.zero, totalBudget: Money.zero, usagePercent: null, status: BudgetStatus.normal, budgetedCount: 0),
        budgetAlerts: const [],
        topCategory: null,
        walletCount: 0,
        topWalletName: null,
      );

  test('until the month ends when no payday is known, today included', () {
    final s = spendToday(month(income: '20000', expenses: '12500'), DateTime(2026, 12, 15));
    expect(s.hasIncome, isTrue);
    expect(s.untilPayday, isFalse);
    expect(s.daysLeft, 17); // 15 → 31
    expect(s.left, Money.parse('7500'));
    expect(s.perDay, Money.parse('441.17'));
    expect(s.spentPercent, 62);
  });

  test('until the payday when there is one; spent everything → nothing left, 100%', () {
    final payday = UpcomingItem(kind: UpcomingKind.payday, title: '', date: DateTime(2026, 12, 25), daysUntil: 10, amount: null);
    final s = spendToday(month(income: '20000', expenses: '12500', upcoming: [payday]), DateTime(2026, 12, 15));
    expect([s.untilPayday, s.daysLeft], [true, 10]);
    expect(s.perDay, Money.parse('750'));
    final over = spendToday(month(income: '5000', expenses: '6000', upcoming: [payday]), DateTime(2026, 12, 15));
    expect([over.left.isZero, over.perDay.isZero, over.spentPercent], [true, true, 100]);
  });

  test('no income recorded: nothing to divide', () {
    final s = spendToday(month(income: '0', expenses: '300'), DateTime(2026, 12, 15));
    expect([s.hasIncome, s.spentPercent], [false, 0]);
  });
}
