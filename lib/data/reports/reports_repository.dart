import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../planning/planning_repository.dart';
import '../wallets/wallets_repository.dart';

// ---------------------------------------------------------------- monthly report (engine/monthly-report.ts)

/// Built on the server from the dashboard overview: the report and the dashboard can never disagree.
class MonthlyReport {
  const MonthlyReport({
    required this.label,
    required this.start,
    required this.end,
    required this.income,
    required this.expenses,
    required this.net,
    required this.savingsRatePercent,
    required this.money,
    required this.budget,
    required this.overBudget,
    required this.loansOutstanding,
    required this.debtsOutstanding,
    required this.associationsRemaining,
    required this.topCategory,
    required this.averageDailySpending,
    required this.totalTransactions,
    required this.incomeTransactions,
    required this.expenseTransactions,
    required this.daysInMonth,
    required this.currency,
  });

  factory MonthlyReport.fromJson(Json j) {
    final s = j.obj('summary');
    final st = j.obj('statistics');
    final top = st['highestSpendingCategory'] as Json?;
    final money = j.obj('money');
    return MonthlyReport(
      label: j.str('label') ?? '',
      start: j.obj('range').day('start'),
      end: j.obj('range').day('end'),
      income: s.money('totalIncome'),
      expenses: s.money('totalExpenses'),
      net: s.money('net'),
      savingsRatePercent: s.str('savingsRatePercent'),
      money: {for (final e in money.entries) if (e.value is String) e.key: Money.parse(e.value as String)},
      budget: BudgetTotals.fromJson(j.obj('budget')),
      overBudget: [
        for (final c in j.obj('budget').list('overBudgetCategories')) (name: c['name'] as String, actual: c.money('actual'), budget: c.moneyOrNull('budget') ?? Money.zero, usagePercent: c.str('usagePercent')),
      ],
      loansOutstanding: j.obj('loans').money('outstanding'),
      debtsOutstanding: j.obj('debts').money('outstanding'),
      associationsRemaining: j.obj('associations').money('remaining'),
      topCategory: top == null ? null : (name: top['name'] as String, amount: top.money('amount'), sharePercent: top.str('sharePercent')),
      averageDailySpending: st.money('averageDailySpending'),
      totalTransactions: st['totalTransactions'] as int? ?? 0,
      incomeTransactions: st['incomeTransactions'] as int? ?? 0,
      expenseTransactions: st['expenseTransactions'] as int? ?? 0,
      daysInMonth: st['daysInMonth'] as int? ?? 30,
      currency: (j['view'] as Json?)?.str('currency') ?? 'EGP',
    );
  }

  final String label;
  final DateTime start;
  final DateTime end;
  final Money income;
  final Money expenses;
  final Money net;
  final String? savingsRatePercent;

  /// totalWalletBalance, creditCardDebt, creditCardCredit, availableLiquidity, investmentValue, goldValue,
  /// silverValue, certificatesValue, stocksValue, cloudsValue, assetsValue, totalAssets, assetInstallments,
  /// totalLiabilities, netFinancialPosition — today's values (no historical balances).
  final Map<String, Money> money;
  final BudgetTotals budget;
  final List<({String name, Money actual, Money budget, String? usagePercent})> overBudget;
  final Money loansOutstanding;
  final Money debtsOutstanding;
  final Money associationsRemaining;
  final ({String name, Money amount, String? sharePercent})? topCategory;
  final Money averageDailySpending;
  final int totalTransactions;
  final int incomeTransactions;
  final int expenseTransactions;
  final int daysInMonth;
  final String currency;

  Money m(String key) => money[key] ?? Money.zero;
}

// ---------------------------------------------------------------- annual report (engine/report.ts)

class CashflowRow {
  const CashflowRow({required this.month, required this.income, required this.expenses, required this.net, required this.savingsRatePercent});

  factory CashflowRow.fromJson(Json j) =>
      CashflowRow(month: j['month'] as int? ?? 0, income: j.money('totalIncome'), expenses: j.money('totalExpenses'), net: j.money('net'), savingsRatePercent: j.str('savingsRatePercent'));

  /// 1–12; 0 for the year's totals.
  final int month;
  final Money income;
  final Money expenses;
  final Money net;
  final String? savingsRatePercent;

  bool get quiet => income.isZero && expenses.isZero;
}

class AnnualReport {
  const AnnualReport({required this.year, required this.months, required this.totals, required this.activeMonths, required this.averageIncome, required this.averageExpenses, required this.currency});

  factory AnnualReport.fromJson(Json j) => AnnualReport(
        year: j['year'] as int,
        months: [for (final m in j.list('months')) CashflowRow.fromJson(m)],
        totals: CashflowRow.fromJson(j.obj('totals')),
        activeMonths: j['activeMonths'] as int? ?? 0,
        averageIncome: j.moneyOrNull('averageMonthlyIncome'),
        averageExpenses: j.moneyOrNull('averageMonthlyExpenses'),
        currency: (j['view'] as Json?)?.str('currency') ?? 'EGP',
      );

  final int year;
  final List<CashflowRow> months;
  final CashflowRow totals;
  final int activeMonths;
  final Money? averageIncome;
  final Money? averageExpenses;
  final String currency;
}

// ---------------------------------------------------------------- financial reports (financial-reports.ts)

const financialExpenseKindLabels = {
  'consumption': 'استهلاك',
  'installment_purchase': 'أصل مشتريات التقسيط',
  'installment_interest': 'فوائد التقسيط',
  'installment_fees': 'مصاريف التقسيط',
  'debt_cost': 'فوائد ورسوم الديون',
  'transfer_fee': 'رسوم التحويل',
  'expense_fee': 'رسوم أخرى على المصروفات',
  'association_contribution': 'أقساط الجمعيات',
  'unknown': 'غير مصنّف',
};
const cashFlowSectionLabels = {'operating': 'التشغيل', 'investing': 'الاستثمار', 'financing': 'التمويل', 'unclassified': 'غير مصنّف'};
const cashFlowLineLabels = {
  'income': 'الدخل',
  'consumption': 'مدفوعات الاستهلاك',
  'fees': 'رسوم مدفوعة',
  'gold_purchase': 'شراء ذهب وفضة',
  'gold_sale': 'بيع ذهب وفضة',
  'certificate_purchase': 'شراء شهادات',
  'certificate_redemption': 'استرداد شهادات',
  'investment_funding': 'تمويل محافظ الأسهم',
  'investment_return': 'سحب من محافظ الأسهم',
  'cloud_funding': 'تمويل السحابات',
  'cloud_return': 'سحب من السحابات',
  'asset_payment': 'أقساط الأصول والعقارات',
  'debt_received': 'ديون مستلمة',
  'debt_principal_repayment': 'سداد أصل الديون',
  'debt_costs': 'فوائد ورسوم الديون',
  'loan_given': 'سلف مقدّمة',
  'loan_repayment_received': 'سلف مستردة',
  'card_repayment': 'سداد البطاقات',
  'card_cash_advance': 'سحب نقدي من البطاقات',
  'association_contribution': 'أقساط الجمعيات',
  'association_payout': 'استلام الجمعيات',
  'unclassified_expense': 'مصروفات غير مصنّفة',
  'consolidation_adjustment': 'تسوية دمج حسابات',
};
const financingCostLabels = {
  'debt_interest': 'فوائد الديون',
  'debt_fees': 'رسوم الديون',
  'installment_interest': 'فوائد تقسيط البطاقات',
  'installment_fees': 'مصاريف تقسيط البطاقات',
  'transfer_fees': 'رسوم التحويل',
  'expense_fees': 'رسوم المحافظ على المصروفات',
  'gold_sale_fees': 'مصاريف بيع الذهب والفضة',
};

class FinancialHeadline {
  const FinancialHeadline({required this.income, required this.consumption, required this.obligations, required this.investingNet, required this.cashNet, required this.correctedSavingsPercent});

  factory FinancialHeadline.fromJson(Json j) => FinancialHeadline(
        income: j.money('income'),
        consumption: j.money('consumption'),
        obligations: j.money('obligations'),
        investingNet: j.money('investingNet'),
        cashNet: j.money('cashNet'),
        correctedSavingsPercent: j.str('correctedSavingsPercent'),
      );

  final Money income;
  final Money consumption;
  final Money obligations;
  final Money investingNet;
  final Money cashNet;
  final String? correctedSavingsPercent;

  Money of(String key) => switch (key) { 'income' => income, 'consumption' => consumption, 'obligations' => obligations, 'investingNet' => investingNet, _ => cashNet };
}

typedef KindAmount = ({String kind, Money amount, int count});

class FinancialReport {
  const FinancialReport({
    required this.start,
    required this.end,
    required this.headline,
    required this.previous,
    required this.consumption,
    required this.installmentPrincipal,
    required this.consumptionTotal,
    required this.byCategory,
    required this.excluded,
    required this.accrual,
    required this.accrualTotal,
    required this.unknown,
    required this.cashLines,
    required this.cashSections,
    required this.cashNet,
    required this.internalTransfers,
    required this.cardLedger,
    required this.externalCardPayments,
    required this.reconciliationDifference,
    required this.currentSavingsPercent,
    required this.correctedSavingsPercent,
    required this.savingsIncomplete,
    required this.financingCosts,
    required this.financingTotal,
    required this.currency,
  });

  factory FinancialReport.fromJson(Json j) {
    KindAmount ka(Json k, [String key = 'kind']) => (kind: k[key] as String, amount: k.money('amount'), count: k['count'] as int? ?? 0);
    final c = j.obj('consumption');
    final a = j.obj('accrual');
    final cf = j.obj('cashFlow');
    final s = j.obj('savingsRate');
    final fc = j.obj('financingCosts');
    (Money, int) ac(Json x) => (x.money('amount'), x['count'] as int? ?? 0);
    return FinancialReport(
      start: j.obj('range').day('start'),
      end: j.obj('range').day('end'),
      headline: FinancialHeadline.fromJson(j.obj('headline')),
      previous: j['previous'] == null ? null : FinancialHeadline.fromJson(j.obj('previous')),
      consumption: c.money('consumption'),
      installmentPrincipal: c.money('installmentPrincipal'),
      consumptionTotal: c.money('total'),
      byCategory: [for (final x in c.list('byCategory')) (name: x['name'] as String, consumption: x.money('consumption'), installmentPrincipal: x.money('installmentPrincipal'), total: x.money('total'))],
      excluded: [for (final x in c.list('excluded')) ka(x)],
      accrual: [for (final x in a.list('kinds')) ka(x)],
      accrualTotal: a.money('total'),
      unknown: ac(a.obj('unknown')),
      cashLines: [for (final l in cf.list('lines')) (line: l['line'] as String, section: l['section'] as String, inflow: l.money('inflow'), outflow: l.money('outflow'), count: l['count'] as int? ?? 0)],
      cashSections: [for (final x in cf.list('sections')) (section: x['section'] as String, inflow: x.money('inflow'), outflow: x.money('outflow'), net: x.money('net'))],
      cashNet: cf.money('net'),
      internalTransfers: ac(cf.obj('internalTransfers')),
      cardLedger: ac(cf.obj('cardLedger')),
      externalCardPayments: ac(cf.obj('externalCardPayments')),
      reconciliationDifference: cf.obj('reconciliation').money('difference'),
      currentSavingsPercent: s.str('currentPercent'),
      correctedSavingsPercent: s.str('correctedPercent'),
      savingsIncomplete: s['incomplete'] as bool? ?? false,
      financingCosts: [for (final x in fc.list('kinds')) ka(x)],
      financingTotal: fc.money('total'),
      currency: (j['view'] as Json?)?.str('currency') ?? 'EGP',
    );
  }

  final DateTime start;
  final DateTime end;
  final FinancialHeadline headline;
  final FinancialHeadline? previous;
  final Money consumption;
  final Money installmentPrincipal;
  final Money consumptionTotal;
  final List<({String name, Money consumption, Money installmentPrincipal, Money total})> byCategory;
  final List<KindAmount> excluded;
  final List<KindAmount> accrual;
  final Money accrualTotal;
  final (Money, int) unknown;
  final List<({String line, String section, Money inflow, Money outflow, int count})> cashLines;
  final List<({String section, Money inflow, Money outflow, Money net})> cashSections;
  final Money cashNet;
  final (Money, int) internalTransfers;
  final (Money, int) cardLedger;
  final (Money, int) externalCardPayments;

  /// Wallet movements' net − the report's net: must be zero.
  final Money reconciliationDifference;
  final String? currentSavingsPercent;
  final String? correctedSavingsPercent;
  final bool savingsIncomplete;
  final List<KindAmount> financingCosts;
  final Money financingTotal;
  final String currency;
}

// ---------------------------------------------------------------- export (import-export/api.ts)

const exportScopes = ['everything', 'transactions', 'income', 'expenses', 'transfers', 'investments', 'gold', 'certificates', 'liabilities', 'accounts', 'categories', 'assets'];
const exportScopeLabels = {
  'everything': 'كل البيانات',
  'transactions': 'المعاملات (دخل ومصروفات)',
  'income': 'الدخل',
  'expenses': 'المصروفات',
  'transfers': 'التحويلات',
  'investments': 'الاستثمارات (ذهب وشهادات)',
  'gold': 'الذهب',
  'certificates': 'الشهادات البنكية',
  'liabilities': 'السلف والديون',
  'accounts': 'المحافظ والحسابات',
  'categories': 'التصنيفات ومصادر الدخل',
  'assets': 'الأصول والممتلكات',
};
const exportRanges = ['all', 'this_month', 'last_month', 'this_year', 'last_year', 'custom'];
const exportRangeLabels = {'all': 'كل الفترات', 'this_month': 'هذا الشهر', 'last_month': 'الشهر الماضي', 'this_year': 'هذا العام', 'last_year': 'العام الماضي', 'custom': 'فترة مخصصة'};

// ---------------------------------------------------------------- repository

abstract interface class ReportsRepository {
  Future<MonthlyReport> monthly(int year, int month);

  Future<AnnualReport> annual(int year);

  /// [scope] month · year.
  Future<FinancialReport> financial(int year, int month, String scope);

  /// The monthly report as CSV (UTF-8 with BOM: Arabic intact in Excel).
  Future<DownloadedFile> monthlyCsv(int year, int month);

  /// format xlsx · csv · pdf; [range] a preset, or custom with [from]/[to].
  Future<DownloadedFile> export({required String format, required String scope, required String range, DateTime? from, DateTime? to});

  /// «I finished reviewing this month» (the monthly review challenge); the months already reviewed ("2026-12").
  Future<List<String>> reviewedMonths();

  Future<void> completeReview(int year, int month);
}

class ApiReportsRepository implements ReportsRepository {
  ApiReportsRepository(this._api);

  final ApiClient _api;

  @override
  Future<MonthlyReport> monthly(int year, int month) => guardWrite(() async => MonthlyReport.fromJson(await _api.get('/reports/monthly', query: {'year': year, 'month': month}) as Json));

  @override
  Future<AnnualReport> annual(int year) => guardWrite(() async => AnnualReport.fromJson(await _api.get('/reports/annual', query: {'year': year}) as Json));

  @override
  Future<FinancialReport> financial(int year, int month, String scope) =>
      guardWrite(() async => FinancialReport.fromJson(await _api.get('/reports/financial', query: {'year': year, 'month': month, 'scope': scope}) as Json));

  @override
  Future<DownloadedFile> monthlyCsv(int year, int month) => guardWrite(() => _api.download('/reports/monthly/export.csv', query: {'year': year, 'month': month}));

  @override
  Future<DownloadedFile> export({required String format, required String scope, required String range, DateTime? from, DateTime? to}) => guardWrite(
        () => _api.download('/exports', query: {'format': format, 'scope': scope, 'range': range, 'from': from == null ? null : isoDay(from), 'to': to == null ? null : isoDay(to)}),
      );

  @override
  Future<List<String>> reviewedMonths() => guardWrite(() async {
        final j = await _api.get('/gamification') as Json;
        return [for (final m in (j['reviewedMonths'] as List? ?? const [])) m as String];
      });

  @override
  Future<void> completeReview(int year, int month) => guardWrite(() => _api.post('/gamification/reviews/monthly', {'year': year, 'month': month}));
}

class UnavailableReportsRepository implements ReportsRepository {
  const UnavailableReportsRepository();

  @override
  Future<MonthlyReport> monthly(int year, int month) async => throw serverOnly;
  @override
  Future<AnnualReport> annual(int year) async => throw serverOnly;
  @override
  Future<FinancialReport> financial(int year, int month, String scope) async => throw serverOnly;
  @override
  Future<DownloadedFile> monthlyCsv(int year, int month) async => throw serverOnly;
  @override
  Future<DownloadedFile> export({required String format, required String scope, required String range, DateTime? from, DateTime? to}) async => throw serverOnly;
  @override
  Future<List<String>> reviewedMonths() async => throw serverOnly;
  @override
  Future<void> completeReview(int year, int month) async => throw serverOnly;
}
