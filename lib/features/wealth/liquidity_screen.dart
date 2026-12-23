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
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/glass.dart';
import '../planning/common.dart';
import 'kit.dart';

/// «صافي السيولة»: the money in the wallets after everything owed now — every credit-card installment left (billed
/// or not) and the debts — plus the money still coming in the period (this month, two or three, from the financial
/// calendar: the salary, recurring income, an association's collection, certificate returns and freelance payments not
/// recorded yet, each with its own box), plus whatever is ticked: loans owed to you, gold, silver, stocks, certificates,
/// savings clouds, and assets net of their installments left:
///
///   wallets (+ card credit) + money coming − (card debt + debts) (+ the ticked extras) = the result
///
/// The figures are «صافي الثروة»'s own (one server answer, each item counted once), so the pages never disagree:
/// nothing ticked and nothing coming is its «السيولة المتاحة», every extra is its net worth (the web's
/// /reports/liquidity too).
class LiquidityScreen extends StatelessWidget {
  const LiquidityScreen({super.key});

  /// What is added, the period in months and the money coming left out (kept while the app is open).
  static final extras = ValueNotifier<Set<String>>(const {});
  static final months = ValueNotifier<int>(1);
  static final skipped = ValueNotifier<Set<String>>(const {});

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: months,
      builder: (context, m, _) {
        final range = liquidityPeriodRange(DateTime.now(), m);
        return PlanningScaffold(
          title: context.t('صافي السيولة'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(56),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Segmented<int>(
                options: [for (final (v, label) in liquidityPeriods) (v, context.t(label))],
                value: m,
                onChanged: (v) => months.value = v,
              ),
            ),
          ),
          body: ServerView<(NetWorth, CalendarRange?)>(
            reloadKey: m,
            load: () async {
              // The money coming is read beside the figures; without it the page still shows them (and says so).
              final calendar = repos.calendar.range(range.$1, range.$2).then<CalendarRange?>((v) => v, onError: (Object _) => null);
              final n = await repos.insights.netWorth();
              return (n, await calendar);
            },
            builder: (context, data, _) => ListenableBuilder(
              listenable: Listenable.merge([extras, skipped]),
              builder: (context, _) => _Body(n: data.$1, calendar: data.$2, range: range, ticked: extras.value, skipped: skipped.value),
            ),
          ),
        );
      },
    );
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

/// The total of the expected income events, without the unticked ones ([skipped]: their keys).
Money expectedIncomeTotal(List<CalendarEvent> events, Set<String> skipped) => events.fold(Money.zero, (s, e) => skipped.contains(e.key) ? s : s + (e.amount ?? Money.zero));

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

/// The result of the page's formula (the same figures, the same order); [expected]: the money coming that is ticked.
Money liquidityResult(NetWorth n, Set<String> extras, [Money? expected]) {
  var result = _part(n, 'wallets') + _part(n, 'cardCredit') - _part(n, 'cardDebt') - _part(n, 'debts') + (expected ?? Money.zero);
  for (final e in liquidityExtras) {
    if (extras.contains(e)) result = result + liquidityExtraValue(n, e);
  }
  return result;
}

class _Body extends StatelessWidget {
  const _Body({required this.n, required this.calendar, required this.range, required this.ticked, required this.skipped});

  final NetWorth n;

  /// The calendar of the period (null: it could not be loaded — the result leaves the money coming out).
  final CalendarRange? calendar;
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
    final cardCredit = _part(n, 'cardCredit');
    final result = liquidityResult(n, ticked, expected);
    final withAssets = ticked.contains('assets');
    final owed = _part(n, 'cardDebt') + _part(n, 'debts') + (withAssets ? _part(n, 'assetInstallments') : Money.zero);
    var have = _part(n, 'wallets') + cardCredit + expected;
    for (final e in liquidityExtras) {
      if (ticked.contains(e)) have = have + _part(n, e);
    }
    final everything = liquidityExtras.every(ticked.contains) && expected.isZero;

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
          Text(
            '${context.t('الأرصدة حتى {0}، والفلوس الجاية لحد {1}', [context.longDate(n.asOf), context.longDate(range.$2)])}${everything ? ' · ${context.t('ده صافي ثروتك')}' : ''}',
            style: TextStyle(fontSize: 12, color: p.textFaint),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      FigureCard(title: context.t('الحسبة'), children: [
        line('رصيد المحافظ', _part(n, 'wallets'), link: '/wallets', hint: context.t('محافظك وحساباتك النشطة بعملة حسابك، من غير كروت الائتمان')),
        if (!cardCredit.isZero) line('رصيد دائن على البطاقات', cardCredit, link: '/credit-cards', hint: context.t('مبالغ زيادة دفعتها للكروت، البنك مديون لك بيها')),
        if (coming.isNotEmpty) line('فلوس جاية لك', expected, link: '/calendar', hint: context.t('لحد {0}، من غير اللي شلت علامته', [context.longDate(range.$2)])),
        line('أقساط ومديونية الكريدت', -_part(n, 'cardDebt'), link: '/credit-cards', hint: context.t('كل اللي باقي على الكروت، حتى الأقساط اللي لسه ما نزلتش في الكشف')),
        line('الديون اللي عليك', -_part(n, 'debts'), link: '/debts'),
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
                final off = skipped.contains(e.key);
                return CheckboxListTile(
                  value: !off,
                  onChanged: (v) => _count(e.key, v ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: true,
                  title: Text(e.name.isEmpty ? source : e.name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.textStrong)),
                  subtitle: Text(
                    [if (e.name.isNotEmpty) source, context.longDate(e.date), if (e.status == 'overdue') context.t('متأخر — لسه ما اتسجلش')].join(' · '),
                    style: TextStyle(fontSize: 11.5, color: e.status == 'overdue' ? p.warning : p.textMuted),
                  ),
                  secondary: SignedMoney(
                    e.amount ?? Money.zero,
                    signed: true,
                    currency: c,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, decoration: off ? TextDecoration.lineThrough : null),
                  ),
                );
              }),
          if (elsewhere > 0) note(context.t('{0} بعملة تانية مش محسوبين هنا.', [elsewhere])),
        ],
      ),
      const SizedBox(height: 12),
      FigureCard(title: context.t('زوّد على الحسبة'), subtitle: context.t('علّم على اللي عايز تحسبه معاك. لو علّمت على كله الناتج بيبقى صافي ثروتك.'), children: [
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
        StatTile(label: context.t('عليك'), hint: context.t(withAssets ? 'الكريدت + الديون + أقساط الأصول' : 'الكريدت + الديون'), child: SignedMoney(owed, currency: c)),
      ]),
      const SizedBox(height: 12),
      Notice(text: context.t('الفلوس اللي إنت مستلفها من حد تتسجل «دين». «السلفة» في التطبيق هي فلوس إنت مسلّفها لحد، ولو اتسجلت غلط هتتحسب لك مش عليك.'), tone: Tone.warn, icon: LucideIcons.triangleAlert),
      FootNote(context.t('رصيد المحافظ + الفلوس الجاية في الفترة − (أقساط الكريدت + الديون) + اللي علّمت عليه = الناتج. الكريدت والديون بتتحسب كلها مهما كان ميعادها. من غير فلوس جاية ولا إضافات ده «السيولة المتاحة»، ومع كل الإضافات ده «صافي الثروة».')),
    ]);
  }
}
