import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../wallets/wallets_repository.dart';

/// The screens of P3 read the server only: in the demo build they say so
/// instead of inventing planning figures.
const serverOnly = WriteFailure(message: 'هذه الشاشة تحتاج الاتصال بالخادم', code: 'SERVER_ONLY');

// ---------------------------------------------------------------- budgets

/// normal · near_limit · over_budget · unbudgeted (engine/budget.ts BudgetStatus).
const budgetStatusLabels = {'normal': 'طبيعي', 'near_limit': 'قريب من الحد', 'over_budget': 'تجاوز الميزانية', 'unbudgeted': 'بدون ميزانية'};

/// One category's budget for the month (MonthlyBudgetLine): its budget (the
/// month's own or the category default), the month's actual spending, and
/// what the server computed from them — never recomputed here.
class BudgetLine {
  const BudgetLine({
    required this.categoryId,
    required this.name,
    required this.color,
    required this.categoryStatus,
    required this.budgetSource,
    required this.defaultBudget,
    required this.count,
    required this.budget,
    required this.actual,
    required this.remaining,
    required this.usagePercent,
    required this.status,
    this.subcategories = const [],
  });

  factory BudgetLine.fromJson(Json j) => BudgetLine(
        subcategories: [
          for (final s in j.list('subcategories'))
            (name: s['name'] as String, actual: s.money('actual'), budget: s.moneyOrNull('budget'), status: s.str('status') ?? 'unbudgeted'),
        ],
        categoryId: j['categoryId'] as int,
        name: j['name'] as String,
        color: j.colorOrNull('color'),
        categoryStatus: j.str('categoryStatus') ?? 'active',
        budgetSource: j.str('budgetSource'),
        defaultBudget: j.moneyOrNull('defaultBudget'),
        count: j['count'] as int? ?? 0,
        budget: j.moneyOrNull('budget'),
        actual: j.money('actual'),
        remaining: j.moneyOrNull('remaining'),
        usagePercent: j.str('usagePercent'),
        status: j.str('status') ?? 'unbudgeted',
      );

  final int categoryId;
  final String name;
  final int? color;

  /// Its subcategories with spending or their own budget (part of the category's figures, never added again).
  final List<({String name, Money actual, Money? budget, String status})> subcategories;

  /// active · inactive · archived
  final String categoryStatus;

  /// 'month' (this month only) · 'default' (every month) · null (no budget).
  final String? budgetSource;
  final Money? defaultBudget;
  final int count;
  final Money? budget;
  final Money actual;
  final Money? remaining;

  /// "87.50" (2 dp, as the server computed it); null without a budget or when it is 0.
  final String? usagePercent;
  final String status;

  bool get archived => categoryStatus == 'archived';
}

/// The month's totals over the budgeted categories (BudgetTotals).
class BudgetTotals {
  const BudgetTotals({
    required this.totalBudget,
    required this.totalActual,
    required this.totalRemaining,
    required this.overallUsagePercent,
    required this.overallStatus,
    required this.budgetedCount,
    required this.overBudgetCount,
    required this.nearLimitCount,
    required this.unbudgetedActual,
  });

  factory BudgetTotals.fromJson(Json j) => BudgetTotals(
        totalBudget: j.money('totalBudget'),
        totalActual: j.money('totalActual'),
        totalRemaining: j.money('totalRemaining'),
        overallUsagePercent: j.str('overallUsagePercent'),
        overallStatus: j.str('overallStatus') ?? 'unbudgeted',
        budgetedCount: j['budgetedCount'] as int? ?? 0,
        overBudgetCount: j['overBudgetCount'] as int? ?? 0,
        nearLimitCount: j['nearLimitCount'] as int? ?? 0,
        unbudgetedActual: j.money('unbudgetedActual'),
      );

  final Money totalBudget;
  final Money totalActual;
  final Money totalRemaining;
  final String? overallUsagePercent;
  final String overallStatus;
  final int budgetedCount;
  final int overBudgetCount;
  final int nearLimitCount;

  /// Spending in categories without a budget: shown apart, never in the totals.
  final Money unbudgetedActual;
}

/// Spending of the month in another currency: never added to the budgets.
class CurrencyAmount {
  const CurrencyAmount({required this.currency, required this.amount, this.count = 0});

  final String currency;
  final Money amount;
  final int count;
}

class MonthlyBudget {
  const MonthlyBudget({required this.year, required this.month, required this.label, required this.lines, required this.totals, required this.currency, required this.otherCurrencies});

  factory MonthlyBudget.fromJson(Json j) => MonthlyBudget(
        year: j.obj('period')['year'] as int,
        month: j.obj('period')['month'] as int,
        label: j.str('label') ?? '',
        lines: [for (final l in j.list('lines')) BudgetLine.fromJson(l)],
        totals: BudgetTotals.fromJson(j.obj('totals')),
        currency: j.str('currency') ?? 'EGP',
        otherCurrencies: [for (final c in j.list('otherCurrencies')) CurrencyAmount(currency: c['currency'] as String, amount: c.money('amount'), count: c['count'] as int? ?? 0)],
      );

  final int year;
  final int month;
  final String label;
  final List<BudgetLine> lines;
  final BudgetTotals totals;
  final String currency;
  final List<CurrencyAmount> otherCurrencies;
}

// ---------------------------------------------------------------- income planning

/// no_plan · matched · above · below (engine/income-plan.ts).
const incomePlanStatusLabels = {'no_plan': 'لا يوجد خطة', 'matched': 'مطابق', 'above': 'أعلى من المتوقع', 'below': 'أقل من المتوقع'};

/// One month: expected income (the plan) vs actual (the income recorded).
class IncomePlanMonth {
  const IncomePlanMonth({required this.month, required this.expected, required this.actual, required this.difference, required this.achievedPercent, required this.status});

  factory IncomePlanMonth.fromJson(Json j) => IncomePlanMonth(
        month: j['month'] as int,
        expected: j.moneyOrNull('expected'),
        actual: j.money('actual'),
        difference: j.moneyOrNull('difference'),
        achievedPercent: j.str('achievedPercent'),
        status: j.str('status') ?? 'no_plan',
      );

  final int month;
  final Money? expected;
  final Money actual;

  /// actual − expected; null without a plan.
  final Money? difference;
  final String? achievedPercent;
  final String status;
}

class IncomePlanTotals {
  const IncomePlanTotals({
    required this.expectedTotal,
    required this.actualTotal,
    required this.difference,
    required this.status,
    required this.plannedMonths,
    required this.actualInPlannedMonths,
    required this.differenceInPlannedMonths,
    required this.achievedPercent,
  });

  factory IncomePlanTotals.fromJson(Json j) => IncomePlanTotals(
        expectedTotal: j.money('expectedTotal'),
        actualTotal: j.money('actualTotal'),
        difference: j.money('difference'),
        status: j.str('status') ?? 'no_plan',
        plannedMonths: j['plannedMonths'] as int? ?? 0,
        actualInPlannedMonths: j.money('actualInPlannedMonths'),
        differenceInPlannedMonths: j.money('differenceInPlannedMonths'),
        achievedPercent: j.str('achievedPercent'),
      );

  final Money expectedTotal;
  final Money actualTotal;
  final Money difference;
  final String status;
  final int plannedMonths;
  final Money actualInPlannedMonths;
  final Money differenceInPlannedMonths;
  final String? achievedPercent;
}

class IncomePlanYear {
  const IncomePlanYear({required this.year, required this.months, required this.totals});

  factory IncomePlanYear.fromJson(Json j) => IncomePlanYear(
        year: j['year'] as int,
        months: [for (final m in j.list('months')) IncomePlanMonth.fromJson(m)],
        totals: IncomePlanTotals.fromJson(j.obj('totals')),
      );

  final int year;
  final List<IncomePlanMonth> months;
  final IncomePlanTotals totals;
}

// ---------------------------------------------------------------- repository

abstract interface class PlanningRepository {
  Future<MonthlyBudget> budget(int year, int month);

  /// scope 'default' (every month without its own) or 'month' (this month only); amount null removes it.
  Future<MonthlyBudget> setBudget(int categoryId, {required int year, required int month, required String scope, required String? amount});

  Future<IncomePlanYear> incomePlan(int year);

  /// One month's expected income; null removes the plan.
  Future<IncomePlanYear> setIncomePlan(int year, int month, String? expectedAmount);

  /// Several months at once (atomic on the server).
  Future<IncomePlanYear> setIncomePlans(int year, Map<int, String> amounts);
}

class ApiPlanningRepository implements PlanningRepository {
  ApiPlanningRepository(this._api);

  final ApiClient _api;

  @override
  Future<MonthlyBudget> budget(int year, int month) => guardWrite(() async => MonthlyBudget.fromJson(await _api.get('/budgets', query: {'year': year, 'month': month}) as Json));

  @override
  Future<MonthlyBudget> setBudget(int categoryId, {required int year, required int month, required String scope, required String? amount}) =>
      guardWrite(() async => MonthlyBudget.fromJson(await _api.put('/budgets/$categoryId', {'year': year, 'month': month, 'scope': scope, 'amount': amount}) as Json));

  @override
  Future<IncomePlanYear> incomePlan(int year) => guardWrite(() async => IncomePlanYear.fromJson(await _api.get('/income-plans', query: {'year': year}) as Json));

  @override
  Future<IncomePlanYear> setIncomePlan(int year, int month, String? expectedAmount) =>
      guardWrite(() async => IncomePlanYear.fromJson(await _api.put('/income-plans/$year/$month', {'expectedAmount': expectedAmount}) as Json));

  @override
  Future<IncomePlanYear> setIncomePlans(int year, Map<int, String> amounts) => guardWrite(
        () async => IncomePlanYear.fromJson(await _api.put('/income-plans/$year', {
          'months': [for (final e in amounts.entries) {'month': e.key, 'expectedAmount': e.value}],
        }) as Json),
      );
}

/// The demo build: no invented budgets or plans — the screens say they need the server.
class UnavailablePlanningRepository implements PlanningRepository {
  const UnavailablePlanningRepository();

  @override
  Future<MonthlyBudget> budget(int year, int month) async => throw serverOnly;

  @override
  Future<MonthlyBudget> setBudget(int categoryId, {required int year, required int month, required String scope, required String? amount}) async => throw serverOnly;

  @override
  Future<IncomePlanYear> incomePlan(int year) async => throw serverOnly;

  @override
  Future<IncomePlanYear> setIncomePlan(int year, int month, String? expectedAmount) async => throw serverOnly;

  @override
  Future<IncomePlanYear> setIncomePlans(int year, Map<int, String> amounts) async => throw serverOnly;
}
