import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/data/insights/insights_repository.dart';
import 'package:mally/data/investments/investments_repository.dart';
import 'package:mally/data/wealth/wealth_repository.dart';
import 'package:mally/features/investments/investments_screens.dart' show qty;
import 'package:mally/features/wealth/kit.dart';
import 'package:mally/features/wealth/liquidity_screen.dart' show liquidityExtras, liquidityResult;

import 'p45_fakes.dart';

/// Every P4 / P5 answer of the real API (captured fixtures) is read exactly —
/// money stays decimal — and the figures the screens show add up.
void main() {
  Money sum(Iterable<Money> xs) => xs.fold(Money.zero, (a, b) => a + b);

  test('net worth: parts add up to the totals; assets − liabilities = net worth', () {
    final n = NetWorth.fromJson(fx('net_worth'));
    expect(sum(netWorthAssetKeys.map((k) => n.breakdown[k]!)), n.totalAssets);
    expect(sum(netWorthLiabilityKeys.map((k) => n.breakdown[k]!)), n.totalLiabilities);
    expect(n.totalAssets - n.totalLiabilities, n.netWorth);
    expect(n.changes.map((c) => c.days), [30, 90, 365]);
  });

  test('net liquidity: nothing ticked is the server\'s «السيولة المتاحة», everything its net worth; assets come with their installments', () {
    final n = NetWorth.fromJson(fx('net_worth'));
    expect(liquidityResult(n, {}), n.liquidity);
    expect(liquidityResult(n, liquidityExtras.toSet()), n.netWorth);
    expect(liquidityResult(n, {'loans'}), n.liquidity + n.breakdown['loans']!);
    expect(liquidityResult(n, {'assets'}), n.liquidity + n.breakdown['assets']! - n.breakdown['assetInstallments']!);
    // Cash 20,000, 45,000 left on the card (installments not billed yet included), 10,000 borrowed: 35,000 below zero.
    final json = Map<String, dynamic>.from(fx('net_worth'));
    json['breakdown'] = {...(json['breakdown'] as Map).cast<String, dynamic>(), 'wallets': '20000.00', 'cardCredit': '0.00', 'cardDebt': '45000.00', 'debts': '10000.00', 'loans': '5000.00', 'gold': '50000.00'};
    final mine = NetWorth.fromJson(json);
    expect(liquidityResult(mine, {}), Money.parse('-35000.00'));
    expect(liquidityResult(mine, {'loans'}), Money.parse('-30000.00'));
    expect(liquidityResult(mine, {'loans', 'gold'}), Money.parse('20000.00'));
  });

  test('forecast: every horizon = start + scheduled in − scheduled out − variable; a day per day', () {
    final f = CashFlowForecast.fromJson(fx('forecast'));
    for (final h in f.horizons) {
      expect(f.startBalance + h.scheduledIn - h.scheduledOut - h.variableOut, h.balance);
    }
    expect(f.days.length, 91);
    expect(f.assumptions.map((a) => a['code']), contains('variable_spending'));
  });

  test('investments, gold, certificates, assets, zakat and the rest read every figure', () {
    final o = InvestmentsOverview.fromJson(fx('investments'));
    final d = PortfolioDetail.fromJson(fx('portfolio'));
    expect(d.figures.cash + d.figures.holdingsValue, d.figures.value);
    expect(o.portfolios.single.figures.value, d.figures.value);
    expect(d.holdings.single.marketValue! - d.holdings.single.costBasis, d.holdings.single.unrealized);
    expect(PriceHistory.fromJson(fx('price_history')).points, isNotEmpty);
    expect(RealizedReport.fromJson(fx('realized')).net, sum(RealizedReport.fromJson(fx('realized')).rows.map((r) => r.realized)));
    expect(Dividends.fromJson(fx('dividends')).receivedNet, Money.parse('60.00'));
    final g = GoldOverview.fromJson(fx('gold'));
    expect(g.pricedValue + g.unpricedCost, g.estimatedValue);
    expect(GoldCalculator.fromJson(fx('calculator')).rows, isNotEmpty);
    final c = CertificatesOverview.fromJson(fx('certificates'));
    expect(c.certificates.single.payoutFrequency, 'monthly');
    expect(Certificate.fromJson(fx('certificate')).returns.length, 36);
    final a = AssetsOverview.fromJson(fx('assets'));
    expect(sum(a.assets.where((x) => x.counts).map((x) => x.attributableValue)), a.attributableValue);
    final plan = AssetPlanView.fromJson(fx('asset_plan'));
    expect(plan.paid + plan.remaining, plan.total);
    final z = ZakatPreview.fromJson(fx('zakat_preview'));
    expect(z.gold.base + z.certificates.base, z.combinedBase);
    expect(ZakatOverview.fromJson(fx('zakat')).payments, isNotEmpty);
    expect(HealthScore.fromJson(fx('health')).factors.length, 6);
    expect(SmartAlerts.fromJson(fx('alerts')).alerts, isNotEmpty);
    expect(PeriodSummary.fromJson(fx('summary_month')).period, 'month');
    expect(SpendingAnalysis.fromJson(fx('spending')).categories, isNotEmpty);
  });

  test('typed amounts and quantities are checked like the API: two decimals for money, four for shares, three for grams', () {
    expect(amountOk('1500.50'), isTrue);
    expect(amountOk('1500.505'), isFalse);
    expect(amountOk('0'), isFalse);
    expect(amountOk('0', allowZero: true), isTrue);
    expect(amountOk('-5'), isFalse);
    expect(decimalOk('10.1234'), isTrue);
    expect(decimalOk('10.12345'), isFalse);
    expect(decimalOk('2.555', decimals: 3), isTrue);
    expect(decimalOk('2.5555', decimals: 3), isFalse);
    expect(qty('60.0000'), '60');
    expect(qty('80.2000'), '80.2');
    expect(qty(null), '—');
  });
}
