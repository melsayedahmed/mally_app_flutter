import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/navigation.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/calendar/calendar_repository.dart';
import '../../data/insights/insights_repository.dart';
import '../../data/settlements/settlements_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/glass.dart';
import '../planning/common.dart';
import 'kit.dart';

/// «صافي السيولة» over a period (the current month, two or three, from the 1st of this month): the money in the
/// wallets, plus the money still coming in it from the financial calendar (the salary, recurring income, an
/// association's collection, certificate returns and freelance payments not recorded yet), minus only what falls due by
/// its end, unpaid — a late one too: the card payments (statements and the installments billed on them, and what isn't
/// billed yet), loan installments and plain debts; a debt with no due date counts only when ticked — each with its own
/// box, plus whatever is ticked: loans owed to you, gold, silver, stocks, certificates, savings clouds, and assets net of
/// their installments left:
///
///   wallets (+ card credit) + money coming − (card payments + debts and installments due in the period) (+ the ticked extras) = the result
///
/// The balances are «صافي الثروة»'s own (the web's /reports/liquidity too). A page of its own (from «صافي الثروة»);
/// [LiquidityView] is its body, also the fourth tab of «التقارير».
class LiquidityScreen extends StatelessWidget {
  const LiquidityScreen({super.key});

  /// What is added, the period in months, and what is unticked of the money coming, of what is owed and of what goes
  /// out (kept while the app is open).
  static final extras = ValueNotifier<Set<String>>(const {});
  static final months = ValueNotifier<int>(1);
  static final skipped = ValueNotifier<Set<String>>(const {});

  @override
  Widget build(BuildContext context) => PlanningScaffold(title: context.t('صافي السيولة'), body: const LiquidityView());
}

/// What the page reads: the net worth's parts, the period's calendar, the open plain debts and the cash-flow forecast
/// (its average day of spending) — null: it could not be loaded, the result leaves it out and says so.
typedef LiquidityData = ({NetWorth n, CalendarRange? calendar, List<Settlement>? debts, CashFlowForecast? forecast});

/// The page itself: the period's choice at its top, then the figures.
class LiquidityView extends StatelessWidget {
  const LiquidityView({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: LiquidityScreen.months,
      builder: (context, m, _) {
        final range = liquidityPeriodRange(DateTime.now(), m);
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Segmented<int>(
              options: [for (final (v, label) in liquidityPeriods) (v, context.t(label))],
              value: m,
              onChanged: (v) => LiquidityScreen.months.value = v,
            ),
          ),
          Expanded(
            child: ServerView<LiquidityData>(
              reloadKey: m,
              load: () async {
                // What is coming and what falls due are read beside the figures; without them the page still shows
                // the balances (and says so).
                final calendar = repos.calendar.range(range.$1, range.$2).then<CalendarRange?>((v) => v, onError: (Object _) => null);
                final debts = openPlainDebts(repos.settlements).then<List<Settlement>?>((v) => v, onError: (Object _) => null);
                final forecast = repos.insights.forecast().then<CashFlowForecast?>((v) => v, onError: (Object _) => null);
                final n = await repos.insights.netWorth();
                return (n: n, calendar: await calendar, debts: await debts, forecast: await forecast);
              },
              builder: (context, data, _) => ListenableBuilder(
                listenable: Listenable.merge([LiquidityScreen.extras, LiquidityScreen.skipped]),
                builder: (context, _) => _Body(
                  n: data.n,
                  calendar: data.calendar,
                  debts: data.debts,
                  forecast: data.forecast,
                  range: range,
                  ticked: LiquidityScreen.extras.value,
                  skipped: LiquidityScreen.skipped.value,
                ),
              ),
            ),
          ),
        ]);
      },
    );
  }
}

/// Every open plain debt (not an installment loan), all pages.
Future<List<Settlement>> openPlainDebts(SettlementsRepository r) async {
  final out = <Settlement>[];
  for (var page = 1;; page++) {
    final p = await r.list(SettlementKind.debt, status: 'open', page: page);
    out.addAll(p.items);
    if (out.length >= p.total || p.items.isEmpty) return [for (final d in out) if (d.debtType == DebtType.simple) d];
  }
}

/// The period's choices (the web's LIQUIDITY_PERIODS): this month, two months, three.
const liquidityPeriods = [(1, 'الشهر الحالي'), (2, 'شهرين'), (3, '3 شهور')];

/// The period's days: from the 1st of [today]'s month to the last day of its last month.
(DateTime, DateTime) liquidityPeriodRange(DateTime today, int months) => (DateTime(today.year, today.month, 1), DateTime(today.year, today.month + months, 0));

bool _stillExpected(CalendarEvent e, (DateTime, DateTime) range) {
  final day = isoDay(e.date);
  return e.flow == 'income' && e.status != 'done' && e.status != 'skipped' && (e.amount?.isPositive ?? false) && day.compareTo(isoDay(range.$1)) >= 0 && day.compareTo(isoDay(range.$2)) <= 0;
}

/// The money counted as coming in the period, which the wallets don't hold yet (the web's expectedIncome): the
/// calendar's income events dated in it — the salary on payday, recurring income, an association's collection,
/// certificate returns, freelance payments — not recorded or skipped yet (a late one too), in [currency]. Oldest first.
List<CalendarEvent> expectedIncome(List<CalendarEvent> events, (DateTime, DateTime) range, String currency) => [
      for (final e in events)
        if (_stillExpected(e, range) && e.currency == currency) e,
    ]..sort((a, b) {
        final byDay = a.date.compareTo(b.date);
        return byDay != 0 ? byDay : a.key.compareTo(b.key);
      });

/// How many still-expected income events of the period are in another currency (not counted: the page is in one).
int expectedIncomeElsewhere(List<CalendarEvent> events, (DateTime, DateTime) range, String currency) => events.where((e) => _stillExpected(e, range) && e.currency != currency).length;

bool _stillGoingOut(CalendarEvent e, (DateTime, DateTime) range) {
  final day = isoDay(e.date);
  return (e.source == 'recurring_expense' || e.source == 'association_payment') &&
      e.status != 'done' &&
      e.status != 'skipped' &&
      (e.amount?.isPositive ?? false) &&
      day.compareTo(isoDay(range.$1)) >= 0 &&
      day.compareTo(isoDay(range.$2)) <= 0;
}

/// The money counted as going out in the period besides what is owed (the web's expectedOutgoing): the calendar's
/// recurring expenses and association installments dated in it, not recorded or skipped yet (a late one too), in
/// [currency]. Oldest first. What a recurring rule creates is never in the daily spending: never twice.
List<CalendarEvent> expectedOutgoing(List<CalendarEvent> events, (DateTime, DateTime) range, String currency) => [
      for (final e in events)
        if (_stillGoingOut(e, range) && e.currency == currency) e,
    ]..sort((a, b) {
        final byDay = a.date.compareTo(b.date);
        return byDay != 0 ? byDay : a.key.compareTo(b.key);
      });

/// How many of the period's outgoing events are in another currency (not counted).
int expectedOutgoingElsewhere(List<CalendarEvent> events, (DateTime, DateTime) range, String currency) => events.where((e) => _stillGoingOut(e, range) && e.currency != currency).length;

int _daysBetween(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// The everyday spending expected in the rest of the period (the web's liquidityDailySpending): the forecast's average
/// day ([daily]) for each day after today up to the period's end.
({int days, Money total}) liquidityDailySpending(Money daily, DateTime today, (DateTime, DateTime) range) {
  final days = _daysBetween(today, range.$2) < 0 ? 0 : _daysBetween(today, range.$2);
  var total = Money.zero;
  for (var i = 0; i < days; i++) {
    total = total + daily;
  }
  return (days: days, total: total);
}

/// The key of the daily spending's own box (unticked: left out).
const liquidityDailyKey = 'daily-spending';

/// One dated movement of the period's way: + money coming, − money owed or going out; null or a past date: today.
typedef LiquidityMove = ({DateTime? date, Money amount});

typedef LiquidityLow = ({DateTime date, Money balance});

/// The page day by day (the web's liquidityTimeline): [end] the result, [lowest] the lowest end-of-day balance from
/// today, [belowZero] its first day below zero, [months] each month's last day and lowest day.
typedef LiquidityTimeline = ({Money end, LiquidityLow lowest, DateTime? belowZero, List<({DateTime end, Money balance, LiquidityLow lowest})> months});

/// From today to the period's end, the way the cash-flow forecast walks: [start] (the wallets, card credit and the
/// ticked extras), each ticked movement on its day (a late or undated one today), and [daily] every day after today.
LiquidityTimeline liquidityTimeline(Money start, List<LiquidityMove> moves, Money daily, DateTime today, (DateTime, DateTime) range) {
  final now = _day(today);
  final to = _day(range.$2);
  final byDay = <String, Money>{};
  for (final m in moves) {
    final day = m.date == null || _day(m.date!).isBefore(now) ? now : _day(m.date!);
    if (day.isAfter(to)) continue;
    byDay[isoDay(day)] = (byDay[isoDay(day)] ?? Money.zero) + m.amount;
  }
  var balance = start;
  LiquidityLow? lowest;
  LiquidityLow? month;
  DateTime? belowZero;
  final months = <({DateTime end, Money balance, LiquidityLow lowest})>[];
  final total = _daysBetween(now, to) < 0 ? 0 : _daysBetween(now, to);
  for (var n = 0; n <= total; n++) {
    final day = DateTime(now.year, now.month, now.day + n);
    balance = balance + (byDay[isoDay(day)] ?? Money.zero) - (n == 0 ? Money.zero : daily);
    if (lowest == null || balance < lowest.balance) lowest = (date: day, balance: balance);
    if (month == null || balance < month.balance) month = (date: day, balance: balance);
    if (belowZero == null && balance.isNegative) belowZero = day;
    if (DateTime(day.year, day.month + 1, 0).day == day.day || n == total) {
      months.add((end: day, balance: balance, lowest: month));
      month = null;
    }
  }
  return (end: balance, lowest: lowest!, belowZero: belowZero, months: months);
}

/// The total of the expected income events, without the unticked ones ([skipped]: their keys).
Money expectedIncomeTotal(List<CalendarEvent> events, Set<String> skipped) => events.fold(Money.zero, (s, e) => skipped.contains(e.key) ? s : s + (e.amount ?? Money.zero));

/// One payment taken off in the period (the web's LiquidityDue): [kind] card · installment · debt; [key] the
/// calendar's, or `debt:<id>` for a plain debt; [date] null for a debt with no due date; [unbilled] a card's charges
/// not on a statement yet.
typedef LiquidityDue = ({String key, String kind, String name, DateTime? date, Money amount, bool overdue, bool unbilled});

/// The calendar's payments taken from what is owed: a card's (its statement with the installments billed on it, and
/// what isn't billed yet) and an installment loan's. A plain debt's due date is read from the debt itself.
const _dueSources = {'card_payment': 'card', 'debt_installment': 'installment'};

/// Each kind's name when the record has none.
const liquidityDueLabels = {'card': 'سداد بطاقة', 'installment': 'قسط قرض', 'debt': 'دين'};

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

int _byDate(LiquidityDue a, LiquidityDue b) {
  final byDay = (a.date == null ? '' : isoDay(a.date!)).compareTo(b.date == null ? '' : isoDay(b.date!));
  return byDay != 0 ? byDay : a.key.compareTo(b.key);
}

/// What is taken off in the period (the web's liquidityDues): only what falls due by its end, unpaid — a late one
/// too. [dues]: each card payment and loan installment of the calendar ([events]: the period's and its overdueBefore)
/// in [currency], and each open plain debt due by then (from the debts list, so one late for long still counts);
/// oldest first; counted unless unticked. [undated]: the open plain debts with no due date, counted too (owed now)
/// unless unticked.
/// [elsewhere]: how many of the calendar's payments are in another currency (not counted).
({List<LiquidityDue> dues, List<LiquidityDue> undated, int elsewhere}) liquidityDues(List<CalendarEvent> events, List<Settlement> debts, (DateTime, DateTime) range, String currency, DateTime today) {
  final to = _day(range.$2);
  final now = _day(today);
  final seen = <String>{};
  final dues = <LiquidityDue>[];
  var elsewhere = 0;
  for (final e in events) {
    final kind = _dueSources[e.source];
    final amount = e.amount;
    if (kind == null || seen.contains(e.key) || e.status == 'done' || e.status == 'skipped' || amount == null || !amount.isPositive || _day(e.date).isAfter(to)) continue;
    seen.add(e.key);
    if (e.currency != currency) {
      elsewhere++;
    } else {
      dues.add((key: e.key, kind: kind, name: e.name, date: _day(e.date), amount: amount, overdue: _day(e.date).isBefore(now), unbilled: RegExp(r'^card_payment:\d+u:').hasMatch(e.key)));
    }
  }
  final undated = <LiquidityDue>[];
  for (final d in debts) {
    if (d.debtType == DebtType.installment || d.status != 'open' || !d.remaining.isPositive) continue;
    final due = d.dueDate == null ? null : _day(d.dueDate!);
    final item = (key: 'debt:${d.id}', kind: 'debt', name: d.personName, date: due, amount: d.remaining, overdue: due != null && due.isBefore(now), unbilled: false);
    if (due == null) {
      undated.add(item);
    } else if (!due.isAfter(to)) {
      dues.add(item);
    }
  }
  return (dues: dues..sort(_byDate), undated: undated..sort(_byDate), elsewhere: elsewhere);
}

/// What is taken off (the web's liquidityDuesTotals): the dues and the undated debts not unticked ([skipped]) — the
/// cards apart.
({Money cards, Money debts}) liquidityDuesTotals(List<LiquidityDue> dues, List<LiquidityDue> undated, Set<String> skipped) {
  var cards = Money.zero;
  var debts = Money.zero;
  for (final d in dues) {
    if (skipped.contains(d.key)) continue;
    if (d.kind == 'card') {
      cards = cards + d.amount;
    } else {
      debts = debts + d.amount;
    }
  }
  for (final d in undated) {
    if (!skipped.contains(d.key)) debts = debts + d.amount;
  }
  return (cards: cards, debts: debts);
}

/// What can be added, in the page's order (the web's LIQUIDITY_EXTRAS).
const liquidityExtras = ['loans', 'gold', 'silver', 'stocks', 'certificates', 'clouds', 'assets'];

/// Each extra: its name, how it is valued, the page its line opens.
const _extra = {
  'loans': (label: 'السلف اللي ليك عند الناس', hint: 'الباقي ليك عند الناس', link: '/loans'),
  'gold': (label: 'الدهب', hint: 'بسعر البيع النهارده، واللي ملوش سعر بتمن شرايته', link: '/gold'),
  'silver': (label: 'الفضة', hint: 'بسعر البيع لعيارها، واللي ملوش سعر بتمن شرايته', link: '/gold'),
  'stocks': (label: 'الأسهم (البورصة)', hint: 'بآخر سعر تلقائي (متأخر حوالي ربع ساعة)', link: '/investments'),
  'certificates': (label: 'الشهادات', hint: 'بالمبلغ الأصلي من غير العائد', link: '/certificates'),
  'clouds': (label: 'السحابات (الادخار)', hint: 'بقيمتها الحالية', link: '/investments'),
  'assets': (label: 'الأصول والممتلكات', hint: 'حصتك من القيمة التقديرية، والأقساط اللي باقية عليها بتتخصم معاها', link: '/assets'),
};

Money _part(NetWorth n, String key) => n.breakdown[key] ?? Money.zero;

/// What one extra adds: its value — the assets net of what is still owed on their price.
Money liquidityExtraValue(NetWorth n, String extra) => extra == 'assets' ? _part(n, 'assets') - _part(n, 'assetInstallments') : _part(n, extra);

/// The result of the page's formula (the same figures, the same order); [expected]: the money coming that is ticked;
/// [owed]: what falls due in the period (without it, every card installment and debt, as «السيولة المتاحة»);
/// [outgoing]: the money going out that is ticked, the daily spending with it.
Money liquidityResult(NetWorth n, Set<String> extras, [Money? expected, ({Money cards, Money debts})? owed, Money? outgoing]) {
  var result = _part(n, 'wallets') + _part(n, 'cardCredit') - (owed?.cards ?? _part(n, 'cardDebt')) - (owed?.debts ?? _part(n, 'debts')) + (expected ?? Money.zero) - (outgoing ?? Money.zero);
  for (final e in liquidityExtras) {
    if (extras.contains(e)) result = result + liquidityExtraValue(n, e);
  }
  return result;
}

class _Body extends StatelessWidget {
  const _Body({required this.n, required this.calendar, required this.debts, required this.forecast, required this.range, required this.ticked, required this.skipped});

  final NetWorth n;

  /// The calendar of the period (null: it could not be loaded — the result leaves the money coming and the payments out).
  final CalendarRange? calendar;

  /// The open plain debts (null: they could not be loaded — the result leaves what is owed out).
  final List<Settlement>? debts;

  /// The cash-flow forecast (null: it could not be loaded — the result leaves the daily spending out).
  final CashFlowForecast? forecast;
  final (DateTime, DateTime) range;
  final Set<String> ticked;
  final Set<String> skipped;

  void _toggle(String extra, bool on) {
    final next = {...ticked};
    on ? next.add(extra) : next.remove(extra);
    LiquidityScreen.extras.value = next;
  }

  void _count(String key, bool on) {
    final next = {...skipped};
    on ? next.remove(key) : next.add(key);
    LiquidityScreen.skipped.value = next;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = n.currency;
    final events = calendar?.events ?? const <CalendarEvent>[];
    final coming = expectedIncome(events, range, c);
    final elsewhere = expectedIncomeElsewhere(events, range, c);
    final expected = expectedIncomeTotal(coming, skipped);
    final failed = calendar == null || debts == null;
    final owing = liquidityDues([...events, ...?calendar?.overdueBefore], debts ?? const [], range, c, DateTime.now());
    final owedParts = liquidityDuesTotals(owing.dues, owing.undated, skipped);
    final cardCredit = _part(n, 'cardCredit');
    // What goes out besides: the recurring expenses and association installments, and the everyday spending.
    final leaving = expectedOutgoing(events, range, c);
    final leavingElsewhere = expectedOutgoingElsewhere(events, range, c);
    final leavingTotal = expectedIncomeTotal(leaving, skipped);
    final perDay = forecast?.dailyVariable ?? Money.zero;
    final daily = liquidityDailySpending(perDay, DateTime.now(), range);
    final hasDaily = forecast != null && daily.total.isPositive;
    final dailyOn = hasDaily && !skipped.contains(liquidityDailyKey);
    final outgoing = leavingTotal + (dailyOn ? daily.total : Money.zero);
    final result = liquidityResult(n, ticked, expected, owedParts, outgoing);
    final withAssets = ticked.contains('assets');
    final owed = owedParts.cards + owedParts.debts + outgoing + (withAssets ? _part(n, 'assetInstallments') : Money.zero);
    // The same figures day by day: the lowest day on the way and each month's end (its end is the result).
    var start = _part(n, 'wallets') + cardCredit;
    for (final e in liquidityExtras) {
      if (ticked.contains(e)) start = start + liquidityExtraValue(n, e);
    }
    final way = liquidityTimeline(
      start,
      [
        for (final e in coming)
          if (!skipped.contains(e.key)) (date: e.date, amount: e.amount ?? Money.zero),
        for (final d in owing.dues)
          if (!skipped.contains(d.key)) (date: d.date, amount: -d.amount),
        for (final d in owing.undated)
          if (!skipped.contains(d.key)) (date: null, amount: -d.amount),
        for (final e in leaving)
          if (!skipped.contains(e.key)) (date: e.date, amount: -(e.amount ?? Money.zero)),
      ],
      dailyOn ? perDay : Money.zero,
      DateTime.now(),
      range,
    );
    var have = _part(n, 'wallets') + cardCredit + expected;
    for (final e in liquidityExtras) {
      if (ticked.contains(e)) have = have + _part(n, e);
    }
    final until = context.t('اللي ميعاد سداده لحد {0}، والمتأخر', [context.longDate(range.$2)]);

    Widget item({required String key, required String title, required String subtitle, required Money amount, required bool on, required ValueChanged<bool> onChanged, bool late = false}) => CheckboxListTile(
          key: ValueKey('liquidity:$key'),
          value: on,
          onChanged: (v) => onChanged(v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          dense: true,
          title: Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.textStrong)),
          subtitle: Text(subtitle, style: TextStyle(fontSize: 11.5, color: late ? p.warning : p.textMuted)),
          secondary: SignedMoney(amount, signed: true, currency: c, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, decoration: on ? null : TextDecoration.lineThrough)),
        );

    Widget line(String label, Money amount, {String? link, String? hint}) {
      final row = FigureRow(label: context.t(label), hint: hint, value: SignedMoney(amount, signed: true, currency: c));
      return link == null ? row : InkWell(onTap: () => openLink(context, link), child: row);
    }

    Widget note(String text, {Color? color}) => Padding(padding: const EdgeInsets.fromLTRB(14, 4, 14, 12), child: Text(text, style: TextStyle(fontSize: 12.5, height: 1.5, color: color ?? p.textMuted)));

    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      HeroSurface(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.t('الناتج'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.textMuted)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: SignedMoney(result, currency: c, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: result.isNegative ? p.expense : p.textStrong)),
          ),
          const SizedBox(height: 4),
          Text(
            result.isNegative
                ? context.t('عليك أكتر من اللي معاك بـ {0}', [moneyLabel(context, result.abs(), currency: c)])
                : context.t('معاك {0} بعد ما تسدد كل اللي عليك', [moneyLabel(context, result, currency: c)]),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: result.isNegative ? p.expense : p.income),
          ),
          const SizedBox(height: 4),
          Text(context.t('الأرصدة حتى {0}، واللي جاي لك واللي عليك لحد {1}', [context.longDate(n.asOf), context.longDate(range.$2)]), style: TextStyle(fontSize: 12, color: p.textFaint)),
          const SizedBox(height: 10),
          Text(
            context.t('أوطى رصيد في الفترة: {0} يوم {1}', [moneyLabel(context, way.lowest.balance, currency: c), context.longDate(way.lowest.date)]),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: way.lowest.balance.isNegative ? p.expense : p.textMuted),
          ),
          if (way.belowZero != null) Text(context.t('هتبقى تحت الصفر من يوم {0}', [context.longDate(way.belowZero!)]), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.expense)),
          if (forecast == null) ...[
            const SizedBox(height: 6),
            Text(context.t('تعذر تحميل مصروفك اليومي المتوقع — الناتج من غيره.'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.expense)),
          ],
          if (failed) ...[
            const SizedBox(height: 6),
            Text(context.t('تعذر تحميل اللي جاي لك واللي عليك في الفترة — الناتج من غيرهم.'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.expense)),
          ],
        ]),
      ),
      if (way.months.length > 1) ...[
        const SizedBox(height: 12),
        FigureCard(title: context.t('شهر بشهر'), subtitle: context.t('رصيدك المتوقع آخر كل شهر، وأوطى رصيد فيه.'), children: [
          for (final m in way.months)
            FigureRow(
              label: context.t('آخر {0}', [context.monthLabel(m.end.year, m.end.month)]),
              hint: context.t('أوطى رصيد: {0} يوم {1}', [moneyLabel(context, m.lowest.balance, currency: c), context.longDate(m.lowest.date)]),
              value: SignedMoney(m.balance, signed: true, currency: c),
            ),
        ]),
      ],
      const SizedBox(height: 12),
      FigureCard(title: context.t('الحسبة'), children: [
        line('رصيد المحافظ', _part(n, 'wallets'), link: '/wallets', hint: context.t('محافظك وحساباتك النشطة بعملة حسابك، من غير كروت الائتمان')),
        if (!cardCredit.isZero) line('رصيد دائن على البطاقات', cardCredit, link: '/credit-cards', hint: context.t('مبالغ زيادة دفعتها للكروت، البنك مديون لك بيها')),
        if (coming.isNotEmpty) line('فلوس جاية لك', expected, link: '/calendar', hint: context.t('لحد {0}، من غير اللي شلت علامته', [context.longDate(range.$2)])),
        line('سداد الكروت في الفترة', -owedParts.cards, link: '/credit-cards', hint: until),
        line('الديون والأقساط في الفترة', -owedParts.debts, link: '/debts', hint: until),
        if (leaving.isNotEmpty) line('فلوس خارجة', -leavingTotal, link: '/recurring-transactions', hint: context.t('المصاريف المتكررة وأقساط الجمعيات لحد {0}، من غير اللي شلت علامته', [context.longDate(range.$2)])),
        if (dailyOn) line('مصروفك اليومي المتوقع', -daily.total, hint: context.t('{0} يوم × {1}', [daily.days, moneyLabel(context, perDay, currency: c)])),
        for (final e in liquidityExtras)
          if (ticked.contains(e)) ...[
            line(_extra[e]!.label, _part(n, e), link: _extra[e]!.link),
            if (e == 'assets') line('أقساط الأصول المتبقية', -_part(n, 'assetInstallments'), link: '/assets'),
          ],
        FigureRow(label: context.t('الناتج'), strong: true, value: SignedMoney(result, signed: true, currency: c)),
      ]),
      const SizedBox(height: 12),
      FigureCard(
        title: context.t('فلوس جاية لك'),
        subtitle: context.t('من {0} لحد {1}: المرتب والدخل المتكرر وقبض الجمعيات وعوائد الشهادات والفريلانس اللي لسه ما اتسجلتش. شيل العلامة من اللي مش عايز تحسبه.', [context.longDate(range.$1), context.longDate(range.$2)]),
        children: [
          if (calendar == null)
            note(context.t('تعذر تحميل الفلوس الجاية — الناتج من غيرها.'), color: p.expense)
          else if (coming.isEmpty)
            note(context.t('مفيش فلوس جاية متسجلة في الفترة دي.'))
          else
            for (final e in coming)
              Builder(builder: (context) {
                final source = context.t(calendarSourceLabels[e.source] ?? e.source);
                return item(
                  key: e.key,
                  title: e.name.isEmpty ? source : e.name,
                  subtitle: [if (e.name.isNotEmpty) source, context.longDate(e.date), if (e.status == 'overdue') context.t('متأخر — لسه ما اتسجلش')].join(' · '),
                  late: e.status == 'overdue',
                  amount: e.amount ?? Money.zero,
                  on: !skipped.contains(e.key),
                  onChanged: (on) => _count(e.key, on),
                );
              }),
          if (elsewhere > 0) note(context.t('{0} بعملة تانية مش محسوبين هنا.', [elsewhere])),
        ],
      ),
      const SizedBox(height: 12),
      FigureCard(
        title: context.t('فلوس عليك في الفترة'),
        subtitle: context.t('لحد {0}: سداد الكروت وأقساط القروض والديون اللي ميعادها جوه الفترة، والمتأخر منها. اللي ميعاده بعد كده مش محسوب. شيل العلامة من اللي مش عايز تحسبه.', [context.longDate(range.$2)]),
        children: [
          if (failed)
            note(context.t('تعذر تحميل اللي عليك في الفترة — الناتج من غيره.'), color: p.expense)
          else if (owing.dues.isEmpty && owing.undated.isEmpty)
            note(context.t('مفيش حاجة عليك ميعادها في الفترة دي.'))
          else ...[
            for (final d in owing.dues)
              Builder(builder: (context) {
                final kind = context.t(liquidityDueLabels[d.kind]!);
                return item(
                  key: d.key,
                  title: d.name.isEmpty ? kind : d.name,
                  subtitle: [if (d.name.isNotEmpty) kind, if (d.date != null) context.longDate(d.date!), if (d.overdue) context.t('متأخر — لسه ما اتدفعش') else if (d.unbilled) context.t('لسه ما نزلش في كشف')].join(' · '),
                  late: d.overdue,
                  amount: -d.amount,
                  on: !skipped.contains(d.key),
                  onChanged: (on) => _count(d.key, on),
                );
              }),
            for (final d in owing.undated)
              Builder(builder: (context) {
                final kind = context.t(liquidityDueLabels[d.kind]!);
                return item(
                  key: d.key,
                  title: d.name.isEmpty ? kind : d.name,
                  subtitle: '$kind · ${context.t('من غير ميعاد سداد')}',
                  amount: -d.amount,
                  on: !skipped.contains(d.key),
                  onChanged: (on) => _count(d.key, on),
                );
              }),
          ],
          if (owing.elsewhere > 0) note(context.t('{0} بعملة تانية مش محسوبين هنا.', [owing.elsewhere])),
        ],
      ),
      const SizedBox(height: 12),
      FigureCard(
        title: context.t('فلوس خارجة'),
        subtitle: context.t('من {0} لحد {1}: المصاريف المتكررة (فواتير واشتراكات) وأقساط الجمعيات اللي لسه ما اتسجلتش، ومصروفك اليومي المتوقع. شيل العلامة من اللي مش عايز تحسبه.', [context.longDate(range.$1), context.longDate(range.$2)]),
        children: [
          if (calendar == null)
            note(context.t('تعذر تحميل الفلوس الخارجة — الناتج من غيرها.'), color: p.expense)
          else if (leaving.isEmpty && !hasDaily)
            note(context.t('مفيش فلوس خارجة متسجلة في الفترة دي.'))
          else ...[
            for (final e in leaving)
              Builder(builder: (context) {
                final source = context.t(calendarSourceLabels[e.source] ?? e.source);
                return item(
                  key: e.key,
                  title: e.name.isEmpty ? source : e.name,
                  subtitle: [if (e.name.isNotEmpty) source, context.longDate(e.date), if (e.status == 'overdue') context.t('متأخر — لسه ما اتسجلش')].join(' · '),
                  late: e.status == 'overdue',
                  amount: -(e.amount ?? Money.zero),
                  on: !skipped.contains(e.key),
                  onChanged: (on) => _count(e.key, on),
                );
              }),
            if (hasDaily)
              item(
                key: liquidityDailyKey,
                title: context.t('مصروفك اليومي المتوقع'),
                subtitle: context.t('{0} يوم × {1} — متوسط صرفك في اليوم، من غير المصاريف المتكررة', [daily.days, moneyLabel(context, perDay, currency: c)]),
                amount: -daily.total,
                on: dailyOn,
                onChanged: (on) => _count(liquidityDailyKey, on),
              ),
          ],
          if (leavingElsewhere > 0) note(context.t('{0} بعملة تانية مش محسوبين هنا.', [leavingElsewhere])),
        ],
      ),
      const SizedBox(height: 12),
      FigureCard(title: context.t('زوّد على الحسبة'), subtitle: context.t('علّم على اللي عايز تحسبه معاك.'), children: [
        for (final e in liquidityExtras)
          Builder(builder: (context) {
            final value = liquidityExtraValue(n, e);
            final none = e == 'assets' ? _part(n, 'assets').isZero : value.isZero;
            final on = ticked.contains(e);
            return CheckboxListTile(
              value: on,
              onChanged: none && !on ? null : (v) => _toggle(e, v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              dense: true,
              title: Text(context.t(_extra[e]!.label), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: none ? p.textFaint : p.textStrong)),
              subtitle: Text(context.t(none ? 'مفيش حاجة مسجلة' : _extra[e]!.hint), style: TextStyle(fontSize: 11.5, color: p.textMuted)),
              secondary: none ? null : SignedMoney(value, signed: true, currency: c, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            );
          }),
      ]),
      const SizedBox(height: 12),
      StatGrid(children: [
        StatTile(
          label: context.t('معاك'),
          hint: context.t(!expected.isZero ? 'رصيد المحافظ والفلوس الجاية واللي علّمت عليه' : (ticked.isEmpty ? 'رصيد المحافظ' : 'رصيد المحافظ واللي علّمت عليه')),
          child: SignedMoney(have, currency: c),
        ),
        StatTile(label: context.t('عليك'), hint: context.t(withAssets ? 'اللي عليك والخارج في الفترة + أقساط الأصول' : 'اللي عليك والخارج في الفترة'), child: SignedMoney(owed, currency: c)),
      ]),
      const SizedBox(height: 12),
      Notice(text: context.t('الفلوس اللي إنت مستلفها من حد تتسجل «دين». «السلفة» في التطبيق هي فلوس إنت مسلّفها لحد، ولو اتسجلت غلط هتتحسب لك مش عليك.'), tone: Tone.warn, icon: LucideIcons.triangleAlert),
      FootNote(context.t('رصيد المحافظ + الفلوس الجاية − (سداد الكروت + الديون والأقساط + الفلوس الخارجة + مصروفك اليومي المتوقع) في الفترة + اللي علّمت عليه = الناتج. المتأخر بيتحسب، والدين اللي من غير ميعاد سداد بيتحسب كمان، واللي ميعاده بعد الفترة مش محسوب. أوطى رصيد محسوب يوم بيوم زي «توقع التدفق النقدي».')),
    ]);
  }
}
