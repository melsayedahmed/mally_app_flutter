import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/data/calendar/calendar_repository.dart';
import 'package:mally/data/insights/insights_repository.dart';
import 'package:mally/data/investments/investments_repository.dart';
import 'package:mally/data/wealth/wealth_repository.dart';
import 'package:mally/features/investments/investments_screens.dart' show qty;
import 'package:mally/features/wealth/kit.dart';
import 'package:mally/features/wealth/liquidity_screen.dart';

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

  test('net liquidity over a period: this month, two or three; only money still coming, each one can be left out', () {
    expect(liquidityPeriodRange(DateTime(2026, 12, 23), 1), (DateTime(2026, 12, 1), DateTime(2026, 12, 31)));
    expect(liquidityPeriodRange(DateTime(2026, 12, 23), 2), (DateTime(2026, 12, 1), DateTime(2027, 1, 31)));
    expect(liquidityPeriodRange(DateTime(2026, 12, 23), 3), (DateTime(2026, 12, 1), DateTime(2027, 2, 28)));
    CalendarEvent event(String key, DateTime date, String? amount, {String flow = 'income', String status = 'scheduled', String currency = 'EGP', String source = 'salary'}) => CalendarEvent.fromJson({
          'key': key, 'type': 'salary', 'source': source, 'flow': flow, 'date': '${date.year}-${'${date.month}'.padLeft(2, '0')}-${'${date.day}'.padLeft(2, '0')}',
          'name': '', 'number': null, 'count': null, 'amount': amount, 'total': null, 'currency': currency, 'walletName': 'البنك', 'status': status, 'url': '/payday',
        });
    final events = [
      event('salary:1:2026-12-25', DateTime(2026, 12, 25), '15000.00'),
      event('recurring_income:4:2026-12-10', DateTime(2026, 12, 10), '2000.00', status: 'overdue', source: 'recurring_income'),
      event('salary:1:2026-12-01', DateTime(2026, 12, 1), '15000.00', status: 'done'),
      event('recurring_income:5:2026-12-05', DateTime(2026, 12, 5), '500.00', status: 'skipped', source: 'recurring_income'),
      event('recurring_expense:6:2026-12-26', DateTime(2026, 12, 26), '900.00', flow: 'expense', source: 'recurring_expense'),
      event('freelance_payment:8:2026-12-30', DateTime(2026, 12, 30), null, source: 'freelance_payment'),
      event('association_collection:9:2027-01-05', DateTime(2027, 1, 5), '24000.00', source: 'association_collection'),
      event('recurring_income:10:2026-12-20', DateTime(2026, 12, 20), '300.00', currency: 'USD', source: 'recurring_income'),
    ];
    final month = liquidityPeriodRange(DateTime(2026, 12, 23), 1);
    final coming = expectedIncome(events, month, 'EGP');
    expect(coming.map((e) => e.key), ['recurring_income:4:2026-12-10', 'salary:1:2026-12-25']);
    expect(expectedIncomeElsewhere(events, month, 'EGP'), 1);
    expect(expectedIncome(events, liquidityPeriodRange(DateTime(2026, 12, 23), 2), 'EGP').last.key, 'association_collection:9:2027-01-05');
    expect(expectedIncomeTotal(coming, {}), Money.parse('17000.00'));
    expect(expectedIncomeTotal(coming, {'salary:1:2026-12-25'}), Money.parse('2000.00'));
    // The same figures as the web's liquidityOf: wallets − (card + debts) + the money coming.
    final json = Map<String, dynamic>.from(fx('net_worth'));
    json['breakdown'] = {...(json['breakdown'] as Map).cast<String, dynamic>(), 'wallets': '20000.00', 'cardCredit': '0.00', 'cardDebt': '12000.00', 'debts': '5000.00'};
    final mine = NetWorth.fromJson(json);
    expect(liquidityResult(mine, {}), Money.parse('3000.00'));
    expect(liquidityResult(mine, {}, expectedIncomeTotal(coming, {})), Money.parse('20000.00'));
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
