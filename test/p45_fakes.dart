import 'dart:convert';
import 'dart:io';

import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/json.dart';
import 'package:mally/data/insights/insights_repository.dart';
import 'package:mally/data/investments/investments_repository.dart';
import 'package:mally/data/wealth/wealth_repository.dart';

import 'p3_fakes.dart';

/// P4 / P5 answered from fixtures: responses of the real local API (captured
/// from the development account, test/fixtures/p45), so every shape is the
/// server's own. Writes are recorded (`script.calls`, `writes`), never sent.

dynamic fixture(String name) => jsonDecode(File('test/fixtures/p45/$name.json').readAsStringSync());
Json fx(String name) => fixture(name) as Json;

/// Two anomalies and one recurring pattern (the development account has none).
Json anomaliesJson() => {
      'anomalies': [
        {
          'key': 'unusual:901',
          'kind': 'unusual_expense',
          'severity': 'warning',
          'date': '2026-12-04',
          'amount': '2500.00',
          'categoryId': 1,
          'categoryName': 'أكل',
          'walletName': 'كاش',
          'transactionIds': [901],
          'reason': {'code': 'unusual_expense', 'typical': '302.50', 'times': '8.3', 'history': 6, 'threshold': '605.00'},
        },
        {
          'key': 'duplicate:902:903',
          'kind': 'possible_duplicate',
          'severity': 'warning',
          'date': '2026-12-05',
          'amount': '850.00',
          'categoryId': 1,
          'categoryName': 'أكل',
          'walletName': 'كاش',
          'transactionIds': [902, 903],
          'reason': {'code': 'possible_duplicate', 'days': 1, 'description': 'كارفور'},
        },
      ],
    };

Json recurringJson() => {
      'candidates': [
        {
          'key': 'recurring:expense:5:599:باقه النت # جيجا:450.00',
          'kind': 'expense',
          'name': 'باقة النت 140 جيجا',
          'categoryId': 5,
          'categoryName': 'إنترنت',
          'walletId': 599,
          'walletName': 'كاش',
          'frequency': 'monthly',
          'amount': '450.00',
          'amountVaries': false,
          'occurrences': 3,
          'firstDate': '2026-09-03',
          'lastDate': '2026-11-03',
          'nextDate': '2027-01-03',
          'confidence': 'high',
          'transactionIds': [1, 2, 3],
        },
      ],
    };

class FakeInsights implements InsightsRepository {
  FakeInsights(this.script);
  final Script script;
  final dismissed = <String>[];
  Json? savedSettings;

  @override
  Future<NetWorth> netWorth() => script.run('netWorth', () => NetWorth.fromJson(fx('net_worth')));
  @override
  Future<PeriodSummary> summary(String period) => script.run('summary:$period', () => PeriodSummary.fromJson(fx('summary_$period')));
  @override
  Future<SpendingAnalysis> spending(int year, int month) => script.run('spending:$year-$month', () => SpendingAnalysis.fromJson(fx('spending')));
  @override
  Future<CashFlowForecast> forecast() => script.run('forecast', () => CashFlowForecast.fromJson(fx('forecast')));
  @override
  Future<HealthScore> health() => script.run('health', () => HealthScore.fromJson(fx('health')));
  @override
  Future<List<Anomaly>> anomalies() => script.run('anomalies', () => [for (final a in anomaliesJson().list('anomalies')) if (!dismissed.contains(a['key'])) Anomaly.fromJson(a)]);
  @override
  Future<({List<Recommendation> list, HealthScore health})> recommendations() => script.run('recommendations', () {
        final j = fx('recommendations');
        return (list: [for (final r in j.list('recommendations')) Recommendation.fromJson(r)], health: HealthScore.fromJson(j.obj('health')));
      });
  @override
  Future<List<RecurringCandidate>> recurring() => script.run('recurring', () => [for (final c in recurringJson().list('candidates')) if (!dismissed.contains(c['key'])) RecurringCandidate.fromJson(c)]);
  @override
  Future<SmartAlerts> alerts() => script.run('alerts', () {
        final j = fx('alerts');
        return SmartAlerts.fromJson({...j, 'alerts': [for (final a in j.list('alerts')) if (!dismissed.contains(a['key'])) a]});
      });
  @override
  Future<AlertSettings> saveAlertSettings(Json changes) => script.run('saveAlertSettings', () {
        savedSettings = changes;
        return AlertSettings.fromJson({...fx('alerts').obj('settings'), ...changes});
      });
  @override
  Future<void> dismiss(String key) => script.run('dismiss', () => dismissed.add(key));
  @override
  Future<void> undismiss(String key) => script.run('undismiss', () => dismissed.remove(key));
}

class FakeInvestments implements InvestmentsRepository {
  FakeInvestments(this.script);
  final Script script;
  final writes = <(String, Object?)>[];

  @override
  Future<InvestmentsOverview> overview() => script.run('overview', () => InvestmentsOverview.fromJson(fx('investments')));
  @override
  Future<PortfolioDetail> portfolio(int id) => script.run('portfolio', () => PortfolioDetail.fromJson(fx('portfolio')));
  @override
  Future<int> createPortfolio(Json body) => script.run('createPortfolio', () {
        writes.add(('createPortfolio', body));
        return 99;
      });
  @override
  Future<void> updatePortfolio(int id, Json body) => script.run('updatePortfolio', () => writes.add(('updatePortfolio', body)));
  @override
  Future<void> setPortfolioStatus(int id, String status) => script.run('setPortfolioStatus', () => writes.add(('status', status)));
  @override
  Future<void> deletePortfolio(int id) => script.run('deletePortfolio', () => writes.add(('delete', id)));
  @override
  Future<int> addStock(int portfolioId, Json body) => script.run('addStock', () {
        writes.add(('addStock', body));
        return 500;
      });
  @override
  Future<void> deleteStock(int assetId) => script.run('deleteStock', () => writes.add(('deleteStock', assetId)));
  @override
  Future<void> record(int portfolioId, Json body) => script.run('record', () => writes.add(('record', body)));
  @override
  Future<void> reverse(int txId, String reason) => script.run('reverse', () => writes.add(('reverse', txId)));
  @override
  Future<void> setPrice(int assetId, {required String price, required DateTime date}) => script.run('setPrice', () => writes.add(('price', price)));
  @override
  Future<PriceHistory> priceHistory(int assetId) => script.run('priceHistory', () => PriceHistory.fromJson(fx('price_history')));
  @override
  Future<Dividends> dividends(int portfolioId) => script.run('dividends', () => Dividends.fromJson(fx('dividends')));
  @override
  Future<RealizedReport> realized() => script.run('realized', () => RealizedReport.fromJson(fx('realized')));
  @override
  Future<List<WatchRow>> watchlist() => script.run('watchlist', () => [for (final r in fx('watchlist').list('rows')) WatchRow.fromJson(r)]);
  @override
  Future<MarketToday> marketToday() => script.run('marketToday', () => MarketToday.fromJson(fx('market_today')));
  @override
  Future<List<SecurityHit>> searchSecurities(String q) => script.run('searchSecurities', () {
        writes.add(('search', q));
        return <SecurityHit>[if (q.isNotEmpty) (id: 7, symbol: 'ETEL', name: 'المصرية للاتصالات', industry: 'Major Telecommunications')];
      });
  @override
  Future<List<InvestmentGoal>> goals() => script.run('goals', () => [for (final g in (fixture('goals') as List).cast<Json>()) InvestmentGoal.fromJson(g)]);
  @override
  Future<void> saveGoal(int? id, Json body) => script.run('saveGoal', () => writes.add(('saveGoal', body)));
  @override
  Future<void> goalAction(int id, String action) => script.run('goalAction', () => writes.add(('goalAction', action)));
  @override
  Future<void> deleteGoal(int id) => script.run('deleteGoal', () => writes.add(('deleteGoal', id)));
}

class FakeWealth implements WealthRepository {
  FakeWealth(this.script);
  final Script script;
  final writes = <(String, Object?)>[];
  void _w(String what, Object? body) => writes.add((what, body));

  @override
  Future<AssetsOverview> assets() => script.run('assets', () => AssetsOverview.fromJson(fx('assets')));
  @override
  Future<AssetDetail> asset(int id) => script.run('asset', () => AssetDetail.fromJson(fx('asset')));
  @override
  Future<AssetPlanView> assetPlan(int id) => script.run('assetPlan', () => AssetPlanView.fromJson(fx('asset_plan')));
  @override
  Future<int> createAsset(Json body) => script.run('createAsset', () {
        _w('createAsset', body);
        return 1;
      });
  @override
  Future<void> updateAsset(int id, Json body) => script.run('updateAsset', () => _w('updateAsset', body));
  @override
  Future<void> revalueAsset(int id, {required String value, required DateTime on, String? note}) => script.run('revalue', () => _w('revalue', value));
  @override
  Future<void> sellAsset(int id, {required DateTime on, String? price}) => script.run('sell', () => _w('sell', price));
  @override
  Future<void> unsellAsset(int id) => script.run('unsell', () => _w('unsell', id));
  @override
  Future<void> setAssetStatus(int id, String status) => script.run('assetStatus', () => _w('assetStatus', status));
  @override
  Future<void> payAsset(int id, Json body) => script.run('payAsset', () => _w('payAsset', body));
  @override
  Future<void> reverseAssetPayment(int id, int paymentId, String reason) => script.run('reverseAssetPayment', () => _w('reverseAssetPayment', paymentId));
  @override
  Future<void> addAssetSeries(int id, Json body) => script.run('addAssetSeries', () => _w('addAssetSeries', body));
  @override
  Future<void> addAssetLine(int id, Json body) => script.run('addAssetLine', () => _w('addAssetLine', body));
  @override
  Future<CertificatesOverview> certificates() => script.run('certificates', () => CertificatesOverview.fromJson(fx('certificates')));
  @override
  Future<Certificate> certificate(int id) => script.run('certificate', () => Certificate.fromJson(fx('certificate')));
  @override
  Future<void> updateCertificate(int id, Json changes) => script.run('updateCertificate', () {
        _w('updateCertificate', {'id': id, ...changes});
      });

  @override
  Future<int> createCertificate(Json body) => script.run('createCertificate', () {
        _w('createCertificate', body);
        return 2;
      });
  @override
  Future<void> deleteCertificate(int id) => script.run('deleteCertificate', () => _w('deleteCertificate', id));
  @override
  Future<void> receiveReturn(int id, int returnId, Json body) => script.run('receiveReturn', () => _w('receiveReturn', body));
  @override
  Future<void> undoReturn(int id, int returnId) => script.run('undoReturn', () => _w('undoReturn', returnId));
  @override
  Future<void> redeem(int id, Json body) => script.run('redeem', () => _w('redeem', body));
  @override
  Future<void> undoRedeem(int id) => script.run('undoRedeem', () => _w('undoRedeem', id));
  @override
  Future<GoldOverview> gold(String metal) => script.run('gold:$metal', () => GoldOverview.fromJson(fx(metal)));
  @override
  Future<void> buyGold(Json body) => script.run('buyGold', () => _w('buyGold', body));
  @override
  Future<void> deleteGold(int id) => script.run('deleteGold', () => _w('deleteGold', id));
  @override
  Future<void> updateGold(int id, Json body) => script.run('updateGold', () => _w('updateGold', {'id': id, ...body}));
  @override
  Future<void> updateGoldSale(int id, Json body) => script.run('updateGoldSale', () => _w('updateGoldSale', {'id': id, ...body}));
  @override
  Future<void> sellGold(Json body) => script.run('sellGold', () => _w('sellGold', body));
  @override
  Future<void> deleteGoldSale(int id) => script.run('deleteGoldSale', () => _w('deleteGoldSale', id));
  @override
  @override
  Future<GoldCalculator> goldCalculator({int karat = 24}) => script.run('calculator', () => GoldCalculator.fromJson(karat == 24 ? fx('calculator') : {'karat': karat, 'prices': null, 'rows': <Object>[], 'rowCounts': {'24': 9}}));
  @override
  Future<void> addCalculatorRow(Json body) => script.run('addCalculatorRow', () => _w('addCalculatorRow', body));
  @override
  Future<void> updateCalculatorRow(int id, Json body) => script.run('updateCalculatorRow', () => _w('updateCalculatorRow', {'id': id, ...body}));
  @override
  Future<void> deleteCalculatorRow(int id) => script.run('deleteCalculatorRow', () => _w('deleteCalculatorRow', {'id': id}));
  @override
  Future<ZakatOverview> zakat() => script.run('zakat', () => ZakatOverview.fromJson(fx('zakat')));
  @override
  Future<ZakatPreview> zakatPreview(Map<String, bool> confirmations) => script.run('zakatPreview:${confirmations.entries.where((e) => e.value).map((e) => e.key).join(',')}', () => ZakatPreview.fromJson(fx('zakat_preview')));
  @override
  Future<void> saveZakat(Map<String, bool> confirmations, String? label) => script.run('saveZakat', () => _w('saveZakat', label));
  @override
  Future<void> deleteZakat(int id) => script.run('deleteZakat', () => _w('deleteZakat', id));
  @override
  Future<void> addZakatPayment(Json body) => script.run('addZakatPayment', () => _w('addZakatPayment', body));
  @override
  Future<void> deleteZakatPayment(int id) => script.run('deleteZakatPayment', () => _w('deleteZakatPayment', id));
  @override
  Future<void> updateZakatPayment(int id, Json body) => script.run('updateZakatPayment', () => _w('updateZakatPayment', {'id': id, ...body}));
  @override
  Future<void> setHawlStart(DateTime? date) => script.run('setHawlStart', () => _w('setHawlStart', date));
  @override
  Future<void> setZakatChoices(Json patch) => script.run('setZakatChoices', () => _w('setZakatChoices', patch));
}

/// The demo app with P3 faked as before and P4 / P5 answered by the fakes above.
class P45Repos {
  P45Repos() {
    final base = P3Repos();
    script = base.script;
    insights = FakeInsights(script);
    investments = FakeInvestments(script);
    wealth = FakeWealth(script);
    final r = base.repos;
    repos = AppRepositories(
      auth: r.auth,
      dashboard: r.dashboard,
      transactions: r.transactions,
      onboarding: r.onboarding,
      notifications: r.notifications,
      wallets: r.wallets,
      writes: r.writes,
      search: r.search,
      settlements: r.settlements,
      cards: r.cards,
      installments: r.installments,
      associations: r.associations,
      recurring: r.recurring,
      planning: r.planning,
      salary: r.salary,
      calendar: r.calendar,
      reports: r.reports,
      wealth: wealth,
      investments: investments,
      insights: insights,
    );
  }

  late final Script script;
  late final FakeInsights insights;
  late final FakeInvestments investments;
  late final FakeWealth wealth;
  late final AppRepositories repos;
}
