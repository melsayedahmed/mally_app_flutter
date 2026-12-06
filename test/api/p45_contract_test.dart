@Tags(['api'])
library;

import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/cookie_store.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/data/auth/auth_repository.dart';
import 'package:mally/data/insights/insights_repository.dart';
import 'package:mally/data/wallets/wallets_repository.dart';

/// P4 and P5 against the real local API (development account, local database
/// only): every figure the app shows must add up the way the server defines
/// it, agree with the dashboard and the monthly report, and count each asset
/// and liability once. Writes are made on throw-away records and removed.
///   flutter test test/api
final apiBase = Uri.parse(Platform.environment['MALLY_TEST_API'] ?? 'http://127.0.0.1:4000');

Future<bool> apiReachable() async {
  try {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    final res = await (await client.getUrl(apiBase.replace(path: '/api/health'))).close();
    client.close(force: true);
    return res.statusCode == 200;
  } catch (_) {
    return false;
  }
}

Future<AppRepositories> signedIn() async {
  final repos = AppRepositories.api(baseUrl: apiBase, persistence: MemoryCookiePersistence());
  final result = await repos.auth.signIn(email: 'flutter.dev@mally.test', password: 'FlutterDev2026');
  expect(result, isA<SignedIn>());
  return repos;
}

Money sum(Iterable<Money> xs) => xs.fold(Money.zero, (a, b) => a + b);
Money times(String a, String b) => Money.parse((Decimal.parse(a) * Decimal.parse(b)).round(scale: 2).toString());

void main() {
  late bool up;
  setUpAll(() async => up = await apiReachable());
  final now = DateTime.now();

  test('net worth = the monthly report\'s position; parts add up to the totals; liquidity apart; one snapshot today', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final n = await repos.insights.netWorth();
    final r = await repos.reports.monthly(now.year, now.month);
    expect(n.netWorth, r.money['netFinancialPosition']);
    expect(n.totalAssets, r.money['totalAssets']);
    expect(n.totalLiabilities, r.money['totalLiabilities']);
    expect(n.liquidity, r.money['availableLiquidity']);
    expect(sum(netWorthAssetKeys.map((k) => n.breakdown[k]!)), n.totalAssets);
    expect(sum(netWorthLiabilityKeys.map((k) => n.breakdown[k]!)), n.totalLiabilities);
    expect(n.totalAssets - n.totalLiabilities, n.netWorth);
    // Each investment once: gold, silver, certificates and stocks are the report's own figures.
    expect(n.breakdown['gold'], r.money['goldValue']);
    expect(n.breakdown['stocks'], r.money['stocksValue']);
    expect(n.breakdown['assets'], r.money['assetsValue']);
    expect(n.history.last.netWorth, n.netWorth, reason: 'today\'s snapshot is today\'s value');
    expect(n.history.where((h) => h.day == n.asOf).length, 1);
  });

  test('portfolio: value = cash + holdings; cost = quantity × average cost; unrealized = market value − cost; realized = the sales report', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final o = await repos.investments.overview();
    expect(sum(o.portfolios.where((p) => p.status == 'active').map((p) => p.figures.value ?? Money.zero)), o.value);
    final realized = await repos.investments.realized();
    expect(sum(realized.rows.map((r) => r.realized)), realized.net);
    for (final s in o.portfolios) {
      final d = await repos.investments.portfolio(s.id);
      final f = d.figures;
      expect(f.cash + f.holdingsValue, f.value, reason: d.name);
      for (final h in d.holdings.where((h) => h.open)) {
        expect(times(h.quantity, h.averageCost!), h.costBasis, reason: '${h.name}: cost = quantity × average cost');
        if (h.marketValue != null) {
          expect(times(h.quantity, h.price!), h.marketValue);
          expect(h.marketValue! - h.costBasis, h.unrealized);
        }
      }
      expect(sum(d.holdings.map((h) => h.realized)), f.realized);
      expect(sum(d.holdings.where((h) => h.open && h.unrealized != null).map((h) => h.unrealized!)), f.unrealized);
    }
  });

  test('a buy, a price and a sale on a throw-away portfolio: average cost with fees, realized at the average, the portfolio removed', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final id = await repos.investments.createPortfolio({'name': 'اختبار ${now.millisecondsSinceEpoch % 100000}', 'initialCapital': '10000.00', 'initialDate': '2026-11-01'});
    try {
      final asset = await repos.investments.addStock(id, {'name': 'سهم اختبار', 'symbol': 'TEST'});
      await repos.investments.record(id, {'type': 'buy', 'tradeDate': '2026-11-02', 'assetId': asset, 'quantity': '10', 'unitPrice': '50.00', 'fees': '5.00'});
      await repos.investments.setPrice(asset, price: '60.00', date: DateTime(2026, 11, 20));
      var d = await repos.investments.portfolio(id);
      final h = d.holdings.single;
      expect(h.averageCost, '50.5000'); // (500 + 5) ÷ 10
      expect(h.costBasis, Money.parse('505.00'));
      expect(h.marketValue, Money.parse('600.00'));
      expect(h.unrealized, Money.parse('95.00'));
      expect(d.figures.cash, Money.parse('9495.00'));
      await repos.investments.record(id, {'type': 'sell', 'tradeDate': '2026-11-25', 'assetId': asset, 'quantity': '4', 'unitPrice': '70.00', 'fees': '2.00'});
      d = await repos.investments.portfolio(id);
      expect(d.figures.realized, Money.parse('76.00')); // 280 − 2 − 4 × 50.5
      expect(d.holdings.single.quantity, '6');
      expect(d.figures.cash, Money.parse('9773.00'));
      final sale = d.transactions.firstWhere((t) => t.type == 'sell');
      await repos.investments.reverse(sale.id, 'اختبار');
      d = await repos.investments.portfolio(id);
      expect(d.figures.realized, Money.zero, reason: 'a reversed sale leaves no result');
    } finally {
      await repos.investments.deletePortfolio(id);
    }
  });

  test('gold: value = priced pieces + unpriced at cost; cost = the pieces still held; certificates and assets add up', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    for (final metal in ['gold', 'silver']) {
      final g = await repos.wealth.gold(metal);
      expect(g.pricedValue + g.unpricedCost, g.estimatedValue, reason: metal);
      expect(sum(g.pieces.map((p) => p.remainingCost)), g.totalInvested, reason: metal);
      expect(sum(g.sales.where((s) => s.realizedProfit != null).map((s) => s.realizedProfit!)), g.realizedProfit);
    }
    final c = await repos.wealth.certificates();
    expect(sum(c.certificates.where((x) => x.redeemedDate == null).map((x) => x.principal)), c.heldPrincipal);
    for (final x in c.certificates) {
      final full = await repos.wealth.certificate(x.id);
      expect(full.returns.length, full.receivedCount + full.outstandingCount);
    }
    final a = await repos.wealth.assets();
    expect(sum(a.assets.where((x) => x.counts).map((x) => x.attributableValue)), a.attributableValue);
    expect(sum(a.assets.where((x) => x.counts && x.plan != null).map((x) => x.plan!.principalRemaining)), a.installmentsRemaining);
    final n = await repos.insights.netWorth();
    expect(n.breakdown['assetInstallments'], a.installmentsRemaining, reason: 'an asset\'s unpaid price is a liability, once');
  });

  test('zakat: the base is gold + certificates; the amount 2.5%; nothing saved by a preview', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final before = await repos.wealth.zakat();
    final z = await repos.wealth.zakatPreview({'nisabMaintained': true});
    expect((z.gold.included ? z.gold.base : Money.zero) + (z.certificates.included ? z.certificates.base : Money.zero), z.combinedBase);
    expect(z.calculatedAmount, Money.parse((z.combinedBase.value * Decimal.parse('0.025')).round(scale: 2).toString()));
    expect((await repos.wealth.zakat()).calculations.length, before.calculations.length);
  });

  test('insights: the month\'s summary = the dashboard; the forecast adds up; six health factors; alerts settings kept and restored', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final s = await repos.insights.summary('month');
    final dash = await repos.dashboard.fetchOverview(year: now.year, month: now.month);
    // Records dated after today belong to the month's dashboard but not to "so far".
    final txs = await repos.transactions.fetchLedger(year: now.year, month: now.month);
    final future = txs.where((t) => t.date.isAfter(DateTime(now.year, now.month, now.day))).isEmpty;
    if (future) {
      expect(s.income, dash.monthlyIncome);
      expect(s.expenses, dash.monthlyExpenses);
    }
    final f = await repos.insights.forecast();
    for (final h in f.horizons) {
      expect(f.startBalance + h.scheduledIn - h.scheduledOut - h.variableOut, h.balance, reason: '${h.days} days');
      expect(h.confidence, inInclusiveRange(0, 100));
    }
    expect(f.days.length, 91);
    final health = await repos.insights.health();
    expect(health.factors.map((x) => x.key), ['income_vs_expenses', 'savings_rate', 'obligations', 'liquidity', 'debts', 'stability']);
    if (health.score != null) expect(health.coveredWeight, greaterThanOrEqualTo(50));

    final original = (await repos.insights.alerts()).settings;
    try {
      final saved = await repos.insights.saveAlertSettings({'lowBalanceThreshold': '777.00', 'dueDays': 5});
      expect(saved.lowBalanceThreshold, Money.parse('777.00'));
      expect(saved.dueDays, 5);
      await expectLater(repos.insights.saveAlertSettings({'dueDays': 99}), throwsA(isA<WriteFailure>()));
    } finally {
      await repos.insights.saveAlertSettings({'lowBalanceThreshold': original.lowBalanceThreshold.toString(), 'dueDays': original.dueDays});
    }
  });

  test('dismissing an alert hides it until it is restored', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final a = (await repos.insights.alerts()).alerts.where((x) => x.dismissible).firstOrNull;
    if (a == null) return markTestSkipped('no dismissible alert on the development account');
    await repos.insights.dismiss(a.key);
    try {
      expect((await repos.insights.alerts()).alerts.map((x) => x.key), isNot(contains(a.key)));
    } finally {
      await repos.insights.undismiss(a.key);
    }
    expect((await repos.insights.alerts()).alerts.map((x) => x.key), contains(a.key));
  });

  test('spending analysis: categories add up to the month; recurring suggestions create nothing', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final a = await repos.insights.spending(now.year, now.month);
    expect(sum(a.categories.map((c) => c.current)), a.total);
    final report = await repos.reports.monthly(now.year, now.month);
    expect(a.total, report.expenses);
    final rules = await repos.recurring.list();
    await repos.insights.recurring();
    expect((await repos.recurring.list()).length, rules.length);
  });
}
