import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../planning/planning_repository.dart' show serverOnly;
import '../wallets/wallets_repository.dart';

// P5 — financial intelligence. Every figure is computed on the server
// (packages/shared/src/insights) from the account's own records; the app
// only shows it. Named parameters ("params") are worded here in the app's language.

/// A record's named figures as the server sent them (amounts stay decimal strings).
typedef Params = Map<String, Object?>;

Money? _m(Object? v) {
  if (v is! String) return null;
  try {
    return Money.parse(v);
  } on FormatException {
    return null;
  }
}

/// A named figure of [p]: an amount (null when absent), a text, a whole number.
Money? paramMoney(Params p, String key) => _m(p[key]);
String paramText(Params p, String key) => p[key]?.toString() ?? '';
int? paramInt(Params p, String key) => p[key] is int ? p[key] as int : int.tryParse('${p[key] ?? ''}');

// ---------------------------------------------------------------- net worth

class NetWorthPoint {
  const NetWorthPoint({required this.day, required this.netWorth, required this.totalAssets, required this.totalLiabilities});
  factory NetWorthPoint.fromJson(Json j) => NetWorthPoint(day: j.day('day'), netWorth: j.money('netWorth'), totalAssets: j.money('totalAssets'), totalLiabilities: j.money('totalLiabilities'));
  final DateTime day;
  final Money netWorth;
  final Money totalAssets;
  final Money totalLiabilities;
}

class NetWorthChange {
  const NetWorthChange({required this.days, required this.from, required this.amount, required this.percent});
  factory NetWorthChange.fromJson(Json j) => NetWorthChange(days: j['days'] as int, from: j.dayOrNull('from'), amount: j.moneyOrNull('amount'), percent: j.str('percent'));
  final int days;
  final DateTime? from;
  final Money? amount;
  final String? percent;
}

/// Today's net worth (the monthly report's own figures), its parts and history.
class NetWorth {
  const NetWorth({
    required this.asOf,
    required this.currency,
    required this.totalAssets,
    required this.totalLiabilities,
    required this.netWorth,
    required this.liquidity,
    required this.breakdown,
    required this.allocation,
    required this.assetsByCategory,
    required this.caveats,
    required this.history,
    required this.since,
    required this.changes,
  });

  factory NetWorth.fromJson(Json j) => NetWorth(
        asOf: j.day('asOf'),
        currency: j.str('currency') ?? 'EGP',
        totalAssets: j.money('totalAssets'),
        totalLiabilities: j.money('totalLiabilities'),
        netWorth: j.money('netWorth'),
        liquidity: j.money('liquidity'),
        breakdown: {for (final e in j.obj('breakdown').entries) e.key: Money.parse(e.value as String)},
        allocation: [for (final a in j.list('allocation')) (key: a['key'] as String, value: a.money('value'), percent: a.str('percent'))],
        assetsByCategory: [for (final a in j.list('assetsByCategory')) (category: a['category'] as String, count: a['count'] as int, value: a.money('value'))],
        caveats: {for (final e in j.obj('caveats').entries) e.key: e.value as int},
        history: [for (final p in j.list('history')) NetWorthPoint.fromJson(p)],
        since: j.dayOrNull('since'),
        changes: [for (final c in j.list('changes')) NetWorthChange.fromJson(c)],
      );

  final DateTime asOf;
  final String currency;
  final Money totalAssets;
  final Money totalLiabilities;
  final Money netWorth;
  final Money liquidity;

  /// wallets, cardCredit, loans, gold, silver, certificates, stocks, clouds, assets | debts, cardDebt, assetInstallments.
  final Map<String, Money> breakdown;
  final List<({String key, Money value, String? percent})> allocation;
  final List<({String category, int count, Money value})> assetsByCategory;
  final Map<String, int> caveats;
  final List<NetWorthPoint> history;
  final DateTime? since;
  final List<NetWorthChange> changes;
}

const netWorthAssetKeys = ['wallets', 'cardCredit', 'loans', 'gold', 'silver', 'certificates', 'stocks', 'clouds', 'assets'];
const netWorthLiabilityKeys = ['debts', 'cardDebt', 'assetInstallments'];
const netWorthLabels = {
  'wallets': 'المحافظ',
  'cardCredit': 'رصيد دائن على البطاقات',
  'loans': 'سلف لك عند الآخرين',
  'gold': 'الذهب',
  'silver': 'الفضة',
  'certificates': 'الشهادات',
  'stocks': 'محافظ الأسهم',
  'clouds': 'السحابات',
  'assets': 'الأصول والممتلكات',
  'debts': 'الديون',
  'cardDebt': 'مديونية البطاقات',
  'assetInstallments': 'أقساط الأصول المتبقية',
};

// ---------------------------------------------------------------- summary

class SummaryCategory {
  const SummaryCategory({required this.name, required this.current, required this.previous, required this.change, required this.changePercent, required this.count, required this.previousCount, required this.countEffect, required this.sizeEffect});
  factory SummaryCategory.fromJson(Json j) => SummaryCategory(
        name: j.str('name') ?? '',
        current: j.money('current'),
        previous: j.money('previous'),
        change: j.money('change'),
        changePercent: j.str('changePercent'),
        count: j['count'] as int,
        previousCount: j['previousCount'] as int,
        countEffect: j.money('countEffect'),
        sizeEffect: j.money('sizeEffect'),
      );
  final String name;
  final Money current;
  final Money previous;
  final Money change;
  final String? changePercent;
  final int count;
  final int previousCount;
  final Money countEffect;
  final Money sizeEffect;
}

class Highlight {
  const Highlight({required this.code, required this.tone, required this.params});
  factory Highlight.fromJson(Json j) => Highlight(code: j['code'] as String, tone: j['tone'] as String, params: Map<String, Object?>.from(j['params'] as Map));
  final String code;
  final String tone;
  final Params params;
}

class PeriodSummary {
  const PeriodSummary({required this.period, required this.from, required this.to, required this.previousFrom, required this.previousTo, required this.income, required this.expenses, required this.net, required this.previousIncome, required this.previousExpenses, required this.incomeChangePercent, required this.expensesChangePercent, required this.categories, required this.drivers, required this.highlights});
  factory PeriodSummary.fromJson(Json j) => PeriodSummary(
        period: j['period'] as String,
        from: j.day('from'),
        to: j.day('to'),
        previousFrom: j.day('previousFrom'),
        previousTo: j.day('previousTo'),
        income: j.money('income'),
        expenses: j.money('expenses'),
        net: j.money('net'),
        previousIncome: j.obj('previous').money('income'),
        previousExpenses: j.obj('previous').money('expenses'),
        incomeChangePercent: j.str('incomeChangePercent'),
        expensesChangePercent: j.str('expensesChangePercent'),
        categories: [for (final c in j.list('categories')) SummaryCategory.fromJson(c)],
        drivers: [for (final c in j.list('drivers')) SummaryCategory.fromJson(c)],
        highlights: [for (final h in j.list('highlights')) Highlight.fromJson(h)],
      );
  final String period;
  final DateTime from;
  final DateTime to;
  final DateTime previousFrom;
  final DateTime previousTo;
  final Money income;
  final Money expenses;
  final Money net;
  final Money previousIncome;
  final Money previousExpenses;
  final String? incomeChangePercent;
  final String? expensesChangePercent;
  final List<SummaryCategory> categories;
  final List<SummaryCategory> drivers;
  final List<Highlight> highlights;
}

// ---------------------------------------------------------------- spending

class CategorySpending {
  const CategorySpending({required this.id, required this.name, required this.color, required this.current, required this.count, required this.previous, required this.average, required this.lastYear, required this.changeVsPrevious, required this.changeVsPreviousPercent, required this.changeVsAveragePercent, required this.sharePercent, required this.months, required this.trend, required this.drivers, this.subcategories = const []});
  factory CategorySpending.fromJson(Json j) => CategorySpending(
        subcategories: [for (final s in j.list('subcategories')) (name: s.str('name') ?? '', amount: s.money('amount'), sharePercent: s.str('sharePercent'))],
        id: j['id'] as int,
        name: j.str('name') ?? '',
        color: j.colorOrNull('color'),
        current: j.money('current'),
        count: j['count'] as int,
        previous: j.money('previous'),
        average: j.moneyOrNull('average'),
        lastYear: j.moneyOrNull('lastYear'),
        changeVsPrevious: j.money('changeVsPrevious'),
        changeVsPreviousPercent: j.str('changeVsPreviousPercent'),
        changeVsAveragePercent: j.str('changeVsAveragePercent'),
        sharePercent: j.str('sharePercent'),
        months: [for (final m in (j['months'] as List)) Money.parse(m as String)],
        trend: j.str('trend'),
        drivers: j['drivers'] == null ? null : (count: (j['drivers'] as Json).money('countEffect'), size: (j['drivers'] as Json).money('sizeEffect')),
      );
  /// This month's spending by subcategory (share of the category).
  final List<({String name, Money amount, String? sharePercent})> subcategories;
  final int id;
  final String name;
  final int? color;
  final Money current;
  final int count;
  final Money previous;
  final Money? average;
  final Money? lastYear;
  final Money changeVsPrevious;
  final String? changeVsPreviousPercent;
  final String? changeVsAveragePercent;
  final String? sharePercent;
  final List<Money> months;
  final String? trend;
  final ({Money count, Money size})? drivers;
}

class RecurringCandidate {
  const RecurringCandidate({required this.key, required this.kind, required this.name, required this.categoryId, required this.categoryName, required this.walletId, required this.walletName, required this.frequency, required this.amount, required this.amountVaries, required this.occurrences, required this.firstDate, required this.lastDate, required this.nextDate, required this.confidence});
  factory RecurringCandidate.fromJson(Json j) => RecurringCandidate(
        key: j['key'] as String,
        kind: j['kind'] as String,
        name: j.str('name') ?? '',
        categoryId: j['categoryId'] as int?,
        categoryName: j.str('categoryName'),
        walletId: j['walletId'] as int,
        walletName: j.str('walletName') ?? '',
        frequency: j['frequency'] as String,
        amount: j.money('amount'),
        amountVaries: j['amountVaries'] as bool,
        occurrences: j['occurrences'] as int,
        firstDate: j.day('firstDate'),
        lastDate: j.day('lastDate'),
        nextDate: j.day('nextDate'),
        confidence: j['confidence'] as String,
      );
  final String key;
  final String kind;
  final String name;
  final int? categoryId;
  final String? categoryName;
  final int walletId;
  final String walletName;
  final String frequency;
  final Money amount;
  final bool amountVaries;
  final int occurrences;
  final DateTime firstDate;
  final DateTime lastDate;
  final DateTime nextDate;
  final String confidence;
}

class SpendingAnalysis {
  const SpendingAnalysis({required this.year, required this.month, required this.label, required this.partial, required this.daysElapsed, required this.daysInMonth, required this.total, required this.count, required this.pace, required this.previousLabel, required this.previousTotal, required this.previousSameDays, required this.lastYearTotal, required this.averageTotal, required this.averageMonths, required this.changeVsPrevious, required this.changeVsPreviousPercent, required this.changeVsAveragePercent, required this.changeVsLastYearPercent, required this.categories, required this.increases, required this.decreases, required this.history, required this.trend, required this.weekdays, required this.busiestWeekday, required this.firstTenDaysPercent, required this.recurring});
  factory SpendingAnalysis.fromJson(Json j) {
    final pat = j.obj('patterns');
    return SpendingAnalysis(
      year: j.obj('period')['year'] as int,
      month: j.obj('period')['month'] as int,
      label: j.str('label') ?? '',
      partial: j['partial'] as bool,
      daysElapsed: j['daysElapsed'] as int,
      daysInMonth: j['daysInMonth'] as int,
      total: j.money('total'),
      count: j['count'] as int,
      pace: j.moneyOrNull('pace'),
      previousLabel: j.obj('previous').str('label') ?? '',
      previousTotal: j.obj('previous').money('total'),
      previousSameDays: j.obj('previous').money('sameDays'),
      lastYearTotal: (j['lastYear'] as Json?)?.moneyOrNull('total'),
      averageTotal: (j['average'] as Json?)?.moneyOrNull('total'),
      averageMonths: (j['average'] as Json?)?['months'] as int? ?? 0,
      changeVsPrevious: j.obj('changeVsPrevious').money('amount'),
      changeVsPreviousPercent: j.obj('changeVsPrevious').str('percent'),
      changeVsAveragePercent: (j['changeVsAverage'] as Json?)?.str('percent'),
      changeVsLastYearPercent: (j['changeVsLastYear'] as Json?)?.str('percent'),
      categories: [for (final c in j.list('categories')) CategorySpending.fromJson(c)],
      increases: [for (final c in j.list('increases')) c['id'] as int],
      decreases: [for (final c in j.list('decreases')) c['id'] as int],
      history: [for (final h in j.list('history')) (label: h.str('label') ?? '', total: h.money('total'))],
      trend: j.obj('trend').str('direction'),
      weekdays: [for (final w in pat.list('weekdays')) w.money('average')],
      busiestWeekday: pat['busiestWeekday'] as int?,
      firstTenDaysPercent: pat.str('firstTenDaysPercent'),
      recurring: [for (final r in j.list('recurring')) RecurringCandidate.fromJson(r)],
    );
  }
  final int year;
  final int month;
  final String label;
  final bool partial;
  final int daysElapsed;
  final int daysInMonth;
  final Money total;
  final int count;
  final Money? pace;
  final String previousLabel;
  final Money previousTotal;
  final Money previousSameDays;
  final Money? lastYearTotal;
  final Money? averageTotal;
  final int averageMonths;
  final Money changeVsPrevious;
  final String? changeVsPreviousPercent;
  final String? changeVsAveragePercent;
  final String? changeVsLastYearPercent;
  final List<CategorySpending> categories;
  final List<int> increases;
  final List<int> decreases;
  final List<({String label, Money total})> history;
  final String? trend;

  /// Average spending per weekday, 0 = Sunday … 6 = Saturday.
  final List<Money> weekdays;
  final int? busiestWeekday;
  final String? firstTenDaysPercent;
  final List<RecurringCandidate> recurring;
}

// ---------------------------------------------------------------- forecast

class ForecastHorizon {
  const ForecastHorizon({required this.days, required this.date, required this.balance, required this.scheduledIn, required this.scheduledOut, required this.variableOut, required this.lowestDate, required this.lowestBalance, required this.confidence, required this.level, required this.factors});
  factory ForecastHorizon.fromJson(Json j) => ForecastHorizon(
        days: j['days'] as int,
        date: j.day('date'),
        balance: j.money('balance'),
        scheduledIn: j.money('scheduledIn'),
        scheduledOut: j.money('scheduledOut'),
        variableOut: j.money('variableOut'),
        lowestDate: j.obj('lowest').day('date'),
        lowestBalance: j.obj('lowest').money('balance'),
        confidence: j.obj('confidence')['score'] as int,
        level: j.obj('confidence')['level'] as String,
        factors: [for (final f in j.obj('confidence').list('factors')) (key: f['key'] as String, value: f.str('value') ?? '', multiplier: f.str('multiplier') ?? '')],
      );
  final int days;
  final DateTime date;
  final Money balance;
  final Money scheduledIn;
  final Money scheduledOut;
  final Money variableOut;
  final DateTime lowestDate;
  final Money lowestBalance;
  final int confidence;
  final String level;
  final List<({String key, String value, String multiplier})> factors;
}

class ForecastItem {
  const ForecastItem({required this.date, required this.flow, required this.amount, required this.source, required this.name, required this.overdue});
  factory ForecastItem.fromJson(Json j) => ForecastItem(date: j.day('date'), flow: j['flow'] as String, amount: j.money('amount'), source: j['source'] as String, name: j.str('name') ?? '', overdue: j['overdue'] as bool);
  final DateTime date;
  final String flow;
  final Money amount;
  final String source;
  final String name;
  final bool overdue;
}

class CashFlowForecast {
  const CashFlowForecast({required this.currency, required this.startBalance, required this.dailyVariable, required this.horizons, required this.days, required this.wallets, required this.shortfall, required this.items, required this.assumptions});
  factory CashFlowForecast.fromJson(Json j) => CashFlowForecast(
        currency: j.str('currency') ?? 'EGP',
        startBalance: j.money('startBalance'),
        dailyVariable: j.money('dailyVariable'),
        horizons: [for (final h in j.list('horizons')) ForecastHorizon.fromJson(h)],
        days: [for (final d in j.list('days')) (date: d.day('date'), balance: d.money('balance'))],
        wallets: [
          for (final w in j.list('wallets')) (name: w.str('name') ?? '', balance: w.money('balance'), at: {for (final e in (w['at'] as Json).entries) int.parse(e.key): Money.parse(e.value as String)}),
        ],
        shortfall: j['shortfall'] == null ? null : (date: (j['shortfall'] as Json).day('date'), balance: (j['shortfall'] as Json).money('balance')),
        items: [for (final i in j.list('items')) ForecastItem.fromJson(i)],
        assumptions: [for (final a in j.list('assumptions')) Map<String, Object?>.from(a)],
      );
  final String currency;
  final Money startBalance;
  final Money dailyVariable;
  final List<ForecastHorizon> horizons;
  final List<({DateTime date, Money balance})> days;
  final List<({String name, Money balance, Map<int, Money> at})> wallets;
  final ({DateTime date, Money balance})? shortfall;
  final List<ForecastItem> items;

  /// Each with its "code" and figures.
  final List<Params> assumptions;
}

// ---------------------------------------------------------------- health

class HealthFactor {
  const HealthFactor({required this.key, required this.weight, required this.score, required this.value, required this.inputs, required this.missing});
  factory HealthFactor.fromJson(Json j) => HealthFactor(key: j['key'] as String, weight: j['weight'] as int, score: j['score'] as int?, value: j.str('value'), inputs: Map<String, Object?>.from(j['inputs'] as Map), missing: j.str('missing'));
  final String key;
  final int weight;
  final int? score;
  final String? value;
  final Params inputs;
  final String? missing;
}

class HealthScore {
  const HealthScore({required this.score, required this.grade, required this.coveredWeight, required this.factors, required this.months});
  factory HealthScore.fromJson(Json j) => HealthScore(score: j['score'] as int?, grade: j.str('grade'), coveredWeight: j['coveredWeight'] as int, factors: [for (final f in j.list('factors')) HealthFactor.fromJson(f)], months: j['months'] as int);
  final int? score;
  final String? grade;
  final int coveredWeight;
  final List<HealthFactor> factors;
  final int months;
}

// ---------------------------------------------------------------- anomalies, recommendations, alerts

class Anomaly {
  const Anomaly({required this.key, required this.kind, required this.severity, required this.date, required this.amount, required this.categoryName, required this.walletName, required this.transactionIds, required this.reason});
  factory Anomaly.fromJson(Json j) => Anomaly(
        key: j['key'] as String,
        kind: j['kind'] as String,
        severity: j['severity'] as String,
        date: j.day('date'),
        amount: j.money('amount'),
        categoryName: j.str('categoryName'),
        walletName: j.str('walletName'),
        transactionIds: [for (final t in (j['transactionIds'] as List)) t as int],
        reason: Map<String, Object?>.from(j['reason'] as Map),
      );
  final String key;
  final String kind;
  final String severity;
  final DateTime date;
  final Money amount;
  final String? categoryName;
  final String? walletName;
  final List<int> transactionIds;
  final Params reason;
}

class Recommendation {
  const Recommendation({required this.key, required this.kind, required this.priority, required this.params, required this.monthly, required this.yearly, required this.actionUrl});
  factory Recommendation.fromJson(Json j) {
    final impact = j['impact'] as Json?;
    return Recommendation(key: j['key'] as String, kind: j['kind'] as String, priority: j['priority'] as String, params: Map<String, Object?>.from(j['params'] as Map), monthly: impact?.moneyOrNull('monthly'), yearly: impact?.moneyOrNull('yearly'), actionUrl: j.str('actionUrl'));
  }
  final String key;
  final String kind;
  final String priority;
  final Params params;
  final Money? monthly;
  final Money? yearly;
  final String? actionUrl;
}

class SmartAlert {
  const SmartAlert({required this.key, required this.kind, required this.severity, required this.date, required this.params, required this.actionUrl, required this.dismissible});
  factory SmartAlert.fromJson(Json j) => SmartAlert(key: j['key'] as String, kind: j['kind'] as String, severity: j['severity'] as String, date: j.day('date'), params: Map<String, Object?>.from(j['params'] as Map), actionUrl: j.str('actionUrl'), dismissible: j['dismissible'] as bool);
  final String key;
  final String kind;
  final String severity;
  final DateTime date;
  final Params params;
  final String? actionUrl;
  final bool dismissible;
}

class AlertSettings {
  const AlertSettings({required this.lowBalanceEnabled, required this.lowBalanceThreshold, required this.spendingChangeEnabled, required this.spendingChangePercent, required this.anomaliesEnabled, required this.forecastEnabled, required this.budgetEnabled, required this.dueEnabled, required this.dueDays, required this.certificatesEnabled, required this.minAmount});
  factory AlertSettings.fromJson(Json j) => AlertSettings(
        lowBalanceEnabled: j['lowBalanceEnabled'] as bool,
        lowBalanceThreshold: j.money('lowBalanceThreshold'),
        spendingChangeEnabled: j['spendingChangeEnabled'] as bool,
        spendingChangePercent: j['spendingChangePercent'] as int,
        anomaliesEnabled: j['anomaliesEnabled'] as bool,
        forecastEnabled: j['forecastEnabled'] as bool,
        budgetEnabled: j['budgetEnabled'] as bool,
        dueEnabled: j['dueEnabled'] as bool,
        dueDays: j['dueDays'] as int,
        certificatesEnabled: j['certificatesEnabled'] as bool,
        minAmount: j.money('minAmount'),
      );
  final bool lowBalanceEnabled;
  final Money lowBalanceThreshold;
  final bool spendingChangeEnabled;
  final int spendingChangePercent;
  final bool anomaliesEnabled;
  final bool forecastEnabled;
  final bool budgetEnabled;
  final bool dueEnabled;
  final int dueDays;
  final bool certificatesEnabled;
  final Money minAmount;
}

class SmartAlerts {
  const SmartAlerts({required this.alerts, required this.dismissed, required this.settings});
  factory SmartAlerts.fromJson(Json j) => SmartAlerts(alerts: [for (final a in j.list('alerts')) SmartAlert.fromJson(a)], dismissed: j['dismissed'] as int, settings: AlertSettings.fromJson(j.obj('settings')));
  final List<SmartAlert> alerts;
  final int dismissed;
  final AlertSettings settings;
}

// ---------------------------------------------------------------- repository

abstract class InsightsRepository {
  Future<NetWorth> netWorth();
  Future<PeriodSummary> summary(String period);
  Future<SpendingAnalysis> spending(int year, int month);
  Future<CashFlowForecast> forecast();
  Future<HealthScore> health();
  Future<List<Anomaly>> anomalies();
  Future<({List<Recommendation> list, HealthScore health})> recommendations();
  Future<List<RecurringCandidate>> recurring();
  Future<SmartAlerts> alerts();
  Future<AlertSettings> saveAlertSettings(Json changes);
  Future<void> dismiss(String key);
  Future<void> undismiss(String key);
}

class ApiInsightsRepository implements InsightsRepository {
  ApiInsightsRepository(this._api);
  final ApiClient _api;

  Future<Json> _get(String path, [Map<String, Object?>? query]) async => await _api.get(path, query: query) as Json;

  @override
  Future<NetWorth> netWorth() => guardWrite(() async => NetWorth.fromJson(await _get('/insights/net-worth')));
  @override
  Future<PeriodSummary> summary(String period) => guardWrite(() async => PeriodSummary.fromJson(await _get('/insights/summary', {'period': period})));
  @override
  Future<SpendingAnalysis> spending(int year, int month) => guardWrite(() async => SpendingAnalysis.fromJson(await _get('/insights/spending', {'year': year, 'month': month})));
  @override
  Future<CashFlowForecast> forecast() => guardWrite(() async => CashFlowForecast.fromJson(await _get('/insights/forecast')));
  @override
  Future<HealthScore> health() => guardWrite(() async => HealthScore.fromJson(await _get('/insights/health')));
  @override
  Future<List<Anomaly>> anomalies() => guardWrite(() async => [for (final a in (await _get('/insights/anomalies')).list('anomalies')) Anomaly.fromJson(a)]);
  @override
  Future<({List<Recommendation> list, HealthScore health})> recommendations() => guardWrite(() async {
        final j = await _get('/insights/recommendations');
        return (list: [for (final r in j.list('recommendations')) Recommendation.fromJson(r)], health: HealthScore.fromJson(j.obj('health')));
      });
  @override
  Future<List<RecurringCandidate>> recurring() => guardWrite(() async => [for (final c in (await _get('/insights/recurring')).list('candidates')) RecurringCandidate.fromJson(c)]);
  @override
  Future<SmartAlerts> alerts() => guardWrite(() async => SmartAlerts.fromJson(await _get('/insights/alerts')));
  @override
  Future<AlertSettings> saveAlertSettings(Json changes) => guardWrite(() async => AlertSettings.fromJson(await _api.put('/insights/alert-settings', changes) as Json));
  @override
  Future<void> dismiss(String key) => guardWrite(() => _api.post('/insights/dismissals', {'key': key}));
  @override
  Future<void> undismiss(String key) => guardWrite(() => _api.send('DELETE', '/insights/dismissals', query: {'key': key}));
}

/// The demo build: no invented intelligence — the screens say they need the server.
class UnavailableInsightsRepository implements InsightsRepository {
  const UnavailableInsightsRepository();
  @override
  Future<NetWorth> netWorth() async => throw serverOnly;
  @override
  Future<PeriodSummary> summary(String period) async => throw serverOnly;
  @override
  Future<SpendingAnalysis> spending(int year, int month) async => throw serverOnly;
  @override
  Future<CashFlowForecast> forecast() async => throw serverOnly;
  @override
  Future<HealthScore> health() async => throw serverOnly;
  @override
  Future<List<Anomaly>> anomalies() async => throw serverOnly;
  @override
  Future<({List<Recommendation> list, HealthScore health})> recommendations() async => throw serverOnly;
  @override
  Future<List<RecurringCandidate>> recurring() async => throw serverOnly;
  @override
  Future<SmartAlerts> alerts() async => throw serverOnly;
  @override
  Future<AlertSettings> saveAlertSettings(Json changes) async => throw serverOnly;
  @override
  Future<void> dismiss(String key) async => throw serverOnly;
  @override
  Future<void> undismiss(String key) async => throw serverOnly;
}
