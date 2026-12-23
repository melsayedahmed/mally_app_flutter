import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/navigation.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/insights/insights_repository.dart';
import '../../ui/widgets/glass.dart';
import '../planning/common.dart';
import 'kit.dart';

/// «صافي السيولة»: the money in the wallets after everything owed now — every credit-card installment left (billed
/// or not) and the debts — plus whatever is ticked: loans owed to you, gold, silver, stocks, certificates, savings
/// clouds, and assets net of their installments left:
///
///   wallets (+ card credit) − (card debt + debts) (+ the ticked extras) = the result
///
/// The figures are «صافي الثروة»'s own (one server answer, each item counted once), so the pages never disagree:
/// nothing ticked is its «السيولة المتاحة», everything ticked is its net worth (the web's /reports/liquidity too).
class LiquidityScreen extends StatelessWidget {
  const LiquidityScreen({super.key});

  /// What is added (kept while the app is open; nothing by default).
  static final extras = ValueNotifier<Set<String>>(const {});

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('صافي السيولة'),
      body: ServerView<NetWorth>(
        load: repos.insights.netWorth,
        builder: (context, n, _) => ValueListenableBuilder<Set<String>>(valueListenable: extras, builder: (context, ticked, _) => _Body(n: n, ticked: ticked)),
      ),
    );
  }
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

/// The result of the page's formula (the same figures, the same order).
Money liquidityResult(NetWorth n, Set<String> extras) {
  var result = _part(n, 'wallets') + _part(n, 'cardCredit') - _part(n, 'cardDebt') - _part(n, 'debts');
  for (final e in liquidityExtras) {
    if (extras.contains(e)) result = result + liquidityExtraValue(n, e);
  }
  return result;
}

class _Body extends StatelessWidget {
  const _Body({required this.n, required this.ticked});

  final NetWorth n;
  final Set<String> ticked;

  void _toggle(String extra, bool on) {
    final next = {...ticked};
    on ? next.add(extra) : next.remove(extra);
    LiquidityScreen.extras.value = next;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = n.currency;
    final cardCredit = _part(n, 'cardCredit');
    final result = liquidityResult(n, ticked);
    final withAssets = ticked.contains('assets');
    final owed = _part(n, 'cardDebt') + _part(n, 'debts') + (withAssets ? _part(n, 'assetInstallments') : Money.zero);
    var have = _part(n, 'wallets') + cardCredit;
    for (final e in liquidityExtras) {
      if (ticked.contains(e)) have = have + _part(n, e);
    }
    final everything = liquidityExtras.every(ticked.contains);

    Widget line(String label, Money amount, {String? link, String? hint}) {
      final row = FigureRow(label: context.t(label), hint: hint == null ? null : context.t(hint), value: SignedMoney(amount, signed: true, currency: c));
      return link == null ? row : InkWell(onTap: () => openLink(context, link), child: row);
    }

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
            '${context.t('حتى {0}', [context.longDate(n.asOf)])}${everything ? ' · ${context.t('ده صافي ثروتك')}' : ''}',
            style: TextStyle(fontSize: 12, color: p.textFaint),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      FigureCard(title: context.t('الحسبة'), children: [
        line('رصيد المحافظ', _part(n, 'wallets'), link: '/wallets', hint: 'محافظك وحساباتك النشطة بعملة حسابك، من غير كروت الائتمان'),
        if (!cardCredit.isZero) line('رصيد دائن على البطاقات', cardCredit, link: '/credit-cards', hint: 'مبالغ زيادة دفعتها للكروت، البنك مديون لك بيها'),
        line('أقساط ومديونية الكريدت', -_part(n, 'cardDebt'), link: '/credit-cards', hint: 'كل اللي باقي على الكروت، حتى الأقساط اللي لسه ما نزلتش في الكشف'),
        line('الديون اللي عليك', -_part(n, 'debts'), link: '/debts'),
        for (final e in liquidityExtras)
          if (ticked.contains(e)) ...[
            line(_extra[e]!.label, _part(n, e), link: _extra[e]!.link),
            if (e == 'assets') line('أقساط الأصول المتبقية', -_part(n, 'assetInstallments'), link: '/assets'),
          ],
        FigureRow(label: context.t('الناتج'), strong: true, value: SignedMoney(result, signed: true, currency: c)),
      ]),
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
        StatTile(label: context.t('معاك'), hint: context.t(ticked.isEmpty ? 'رصيد المحافظ' : 'رصيد المحافظ واللي علّمت عليه'), child: SignedMoney(have, currency: c)),
        StatTile(label: context.t('عليك'), hint: context.t(withAssets ? 'الكريدت + الديون + أقساط الأصول' : 'الكريدت + الديون'), child: SignedMoney(owed, currency: c)),
      ]),
      const SizedBox(height: 12),
      Notice(text: context.t('الفلوس اللي إنت مستلفها من حد تتسجل «دين». «السلفة» في التطبيق هي فلوس إنت مسلّفها لحد، ولو اتسجلت غلط هتتحسب لك مش عليك.'), tone: Tone.warn, icon: LucideIcons.triangleAlert),
      FootNote(context.t('رصيد المحافظ − (أقساط الكريدت + الديون) + اللي علّمت عليه = الناتج. من غير أي إضافة ده «السيولة المتاحة»، ومع كل الإضافات ده «صافي الثروة».')),
    ]);
  }
}
