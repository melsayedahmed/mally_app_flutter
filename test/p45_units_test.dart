import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/data/calendar/calendar_repository.dart';
import 'package:mally/data/insights/insights_repository.dart';
import 'package:mally/data/investments/investments_repository.dart';
import 'package:mally/data/settlements/settlements_repository.dart';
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

  test('net liquidity over a period: only what falls due by its end, unpaid (late too); plain debts from the debts list, undated apart', () {
    final today = DateTime(2026, 12, 23);
    final month = liquidityPeriodRange(today, 1);
    CalendarEvent event(String key, DateTime date, String amount, {String source = 'card_payment', String flow = 'expense', String status = 'scheduled', String currency = 'EGP', String name = 'بطاقة البنك'}) => CalendarEvent.fromJson({
          'key': key, 'type': 'cards', 'source': source, 'flow': flow, 'date': '${date.year}-${'${date.month}'.padLeft(2, '0')}-${'${date.day}'.padLeft(2, '0')}',
          'name': name, 'number': null, 'count': null, 'amount': amount, 'total': null, 'currency': currency, 'walletName': 'البنك', 'status': status, 'url': '/credit-cards/2',
        });
    final events = [
      event('card_payment:2:2026-12-15', DateTime(2026, 12, 15), '4000.00', status: 'overdue'),
      event('card_payment:2:2026-12-28', DateTime(2026, 12, 28), '1500.00'),
      event('card_payment:2u:2027-01-15', DateTime(2027, 1, 15), '2500.00'),
      event('card_payment:2:2026-12-05', DateTime(2026, 12, 5), '800.00', status: 'done'),
      event('card_payment:3:2026-12-20', DateTime(2026, 12, 20), '100.00', currency: 'USD'),
      event('debt_installment:7:2026-12-10', DateTime(2026, 12, 10), '1200.00', source: 'debt_installment', name: 'قرض العربية'),
      event('debt_installment:8:2027-01-10', DateTime(2027, 1, 10), '1200.00', source: 'debt_installment', name: 'قرض العربية'),
      // A plain debt's own due date is read from the debt: its calendar event is not counted twice.
      event('debt_due:21:2026-12-27', DateTime(2026, 12, 27), '700.00', source: 'debt_due'),
      event('recurring_expense:6:2026-12-26', DateTime(2026, 12, 26), '900.00', source: 'recurring_expense'),
      // Late from last month (the calendar's overdueBefore).
      event('card_payment:2:2026-11-15', DateTime(2026, 11, 15), '300.00', status: 'overdue'),
    ];
    Settlement debt(int id, DateTime? due, String remaining, {String status = 'open', DebtType type = DebtType.simple}) => Settlement(
          kind: SettlementKind.debt, id: id, date: DateTime(2026, 10, 1), personName: 'دين $id', affectsWallet: true, walletId: 1, walletName: 'كاش', principal: Money.parse(remaining), dueDate: due,
          status: status, notes: null, settled: Money.zero, remaining: Money.parse(remaining), repaymentsCount: 0, settledPercent: '0', isOverdue: false, debtType: type,
        );
    final debts = [
      debt(21, DateTime(2026, 12, 27), '700.00'),
      debt(22, DateTime(2026, 6, 1), '2000.00'),
      debt(23, DateTime(2027, 3, 1), '9000.00'),
      debt(24, null, '3000.00'),
      debt(25, DateTime(2026, 12, 20), '0.00', status: 'settled'),
      debt(26, DateTime(2026, 12, 20), '50000.00', type: DebtType.installment),
    ];
    final r = liquidityDues(events, debts, month, 'EGP', today);
    expect(r.dues.map((d) => (d.key, d.kind, d.overdue)), [
      ('debt:22', 'debt', true),
      ('card_payment:2:2026-11-15', 'card', true),
      ('debt_installment:7:2026-12-10', 'installment', true),
      ('card_payment:2:2026-12-15', 'card', true),
      ('debt:21', 'debt', false),
      ('card_payment:2:2026-12-28', 'card', false),
    ]);
    expect(r.undated.map((d) => (d.key, d.amount)), [('debt:24', Money.parse('3000.00'))]);
    expect(r.elsewhere, 1);
    final two = liquidityDues(events, debts, liquidityPeriodRange(today, 2), 'EGP', today).dues.map((d) => d.key);
    expect(two, containsAll(['card_payment:2u:2027-01-15', 'debt_installment:8:2027-01-10']));
    // What isn't on a statement yet says so (its key's record ends with «u»).
    expect(liquidityDues(events, debts, liquidityPeriodRange(today, 2), 'EGP', today).dues.where((d) => d.unbilled).map((d) => d.key), ['card_payment:2u:2027-01-15']);
    expect(two, isNot(contains('debt:23')));
    // The same totals and result as the web's liquidityDuesTotals and liquidityOf.
    // An undated debt counts too until unticked.
    final none = liquidityDuesTotals(r.dues, r.undated, {});
    expect((none.cards, none.debts), (Money.parse('5800.00'), Money.parse('6900.00')));
    final some = liquidityDuesTotals(r.dues, r.undated, {'card_payment:2:2026-12-15', 'debt:22', 'debt:24'});
    expect((some.cards, some.debts), (Money.parse('1800.00'), Money.parse('1900.00')));
    final json = Map<String, dynamic>.from(fx('net_worth'));
    json['breakdown'] = {...(json['breakdown'] as Map).cast<String, dynamic>(), 'wallets': '20000.00', 'cardCredit': '0.00', 'cardDebt': '12000.00', 'debts': '5000.00'};
    final mine = NetWorth.fromJson(json);
    expect(liquidityResult(mine, {}, Money.zero, none), Money.parse('7300.00'));
  });

  test('net liquidity: money going out, the daily spending and the way day by day (the web\'s same figures)', () {
    final today = DateTime(2026, 12, 23);
    final month = liquidityPeriodRange(today, 1);
    CalendarEvent out(String key, DateTime date, String amount, {String source = 'recurring_expense', String flow = 'expense', String status = 'scheduled', String currency = 'EGP'}) => CalendarEvent.fromJson({
          'key': key, 'type': 'recurring', 'source': source, 'flow': flow, 'date': '${date.year}-${'${date.month}'.padLeft(2, '0')}-${'${date.day}'.padLeft(2, '0')}',
          'name': '', 'number': null, 'count': null, 'amount': amount, 'total': null, 'currency': currency, 'walletName': 'البنك', 'status': status, 'url': '/recurring-transactions',
        });
    final events = [
      out('recurring_expense:6:2026-12-26', DateTime(2026, 12, 26), '900.00'),
      out('recurring_expense:6:2026-12-05', DateTime(2026, 12, 5), '900.00', status: 'done'),
      out('recurring_expense:7:2026-12-15', DateTime(2026, 12, 15), '300.00', status: 'overdue'),
      out('recurring_expense:8:2026-12-28', DateTime(2026, 12, 28), '50.00', status: 'skipped'),
      out('recurring_expense:9:2026-12-29', DateTime(2026, 12, 29), '20.00', currency: 'USD'),
      out('association_payment:3:2026-12-30', DateTime(2026, 12, 30), '2000.00', source: 'association_payment'),
      out('association_payment:3:2027-01-30', DateTime(2027, 1, 30), '2000.00', source: 'association_payment'),
      out('card_payment:2:2026-12-28', DateTime(2026, 12, 28), '1500.00', source: 'card_payment'),
      out('recurring_transfer:4:2026-12-27', DateTime(2026, 12, 27), '1000.00', source: 'recurring_transfer', flow: 'neutral'),
    ];
    expect(expectedOutgoing(events, month, 'EGP').map((e) => e.key), ['recurring_expense:7:2026-12-15', 'recurring_expense:6:2026-12-26', 'association_payment:3:2026-12-30']);
    expect(expectedOutgoingElsewhere(events, month, 'EGP'), 1);
    final d = liquidityDailySpending(Money.parse('150.00'), today, month);
    expect((d.days, d.total), (8, Money.parse('1200.00')));
    expect(liquidityDailySpending(Money.parse('150.00'), DateTime(2026, 12, 31), month).days, 0);
    // The same way as the web's test: the lowest day is before the salary; the end is the result.
    final t = liquidityTimeline(
      Money.parse('2000.00'),
      [
        (date: DateTime(2026, 12, 15), amount: Money.parse('-300.00')),
        (date: null, amount: Money.parse('-500.00')),
        (date: DateTime(2026, 12, 25), amount: Money.parse('15000.00')),
        (date: DateTime(2026, 12, 26), amount: Money.parse('-900.00')),
        (date: DateTime(2026, 12, 28), amount: Money.parse('-1500.00')),
        (date: DateTime(2026, 12, 30), amount: Money.parse('-2000.00')),
        (date: DateTime(2027, 1, 5), amount: Money.parse('-99999.00')),
      ],
      Money.parse('150.00'),
      today,
      month,
    );
    expect((t.lowest.date, t.lowest.balance), (DateTime(2026, 12, 24), Money.parse('1050.00')));
    expect(t.belowZero, isNull);
    expect(t.end, Money.parse('10600.00'));
    expect(t.months.map((m) => (m.end, m.balance)), [(DateTime(2026, 12, 31), Money.parse('10600.00'))]);
    final json = Map<String, dynamic>.from(fx('net_worth'));
    json['breakdown'] = {...(json['breakdown'] as Map).cast<String, dynamic>(), 'wallets': '2000.00', 'cardCredit': '0.00'};
    expect(liquidityResult(NetWorth.fromJson(json), {}, Money.parse('15000.00'), (cards: Money.parse('1500.00'), debts: Money.parse('800.00')), Money.parse('4100.00')), t.end);
    // Below zero on the way, month by month over two months.
    final two = liquidityTimeline(Money.parse('500.00'), [(date: DateTime(2026, 12, 26), amount: Money.parse('-900.00')), (date: DateTime(2027, 1, 1), amount: Money.parse('15000.00'))], Money.parse('100.00'), today, liquidityPeriodRange(today, 2));
    expect(two.belowZero, DateTime(2026, 12, 26));
    expect((two.lowest.date, two.lowest.balance), (DateTime(2026, 12, 31), Money.parse('-1200.00')));
    expect(two.months.map((m) => (m.end, m.balance)), [(DateTime(2026, 12, 31), Money.parse('-1200.00')), (DateTime(2027, 1, 31), Money.parse('10700.00'))]);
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
