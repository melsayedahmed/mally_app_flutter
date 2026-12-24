import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/navigation.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/insights/insights_repository.dart';
import '../../data/wealth/wealth_repository.dart' show assetCategoryLabels;
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/surfaces.dart';
import '../parity/parity_kit.dart' show NavRow;
import '../planning/common.dart';
import 'kit.dart';
import 'liquidity_screen.dart';

/// «صافي الثروة»: today's net worth (the monthly report's own figures — each
/// asset and liability counted once), its parts, liquidity apart from the
/// assets, and its history from the daily snapshots.
class NetWorthScreen extends StatelessWidget {
  const NetWorthScreen({super.key});

  static const _links = {
    'wallets': '/wallets',
    'cardCredit': '/credit-cards',
    'loans': '/loans',
    'gold': '/gold',
    'silver': '/gold',
    'certificates': '/certificates',
    'stocks': '/investments',
    'clouds': '/investments',
    'assets': '/assets',
    'debts': '/debts',
    'cardDebt': '/credit-cards',
    'assetInstallments': '/assets',
  };

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('صافي الثروة'),
      body: ServerView<NetWorth>(load: repos.insights.netWorth, builder: (context, n, _) => _Body(n: n)),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.n});

  final NetWorth n;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = n.currency;
    final assets = [for (final k in netWorthAssetKeys) if (!(n.breakdown[k] ?? Money.zero).isZero) k];
    final liabilities = [for (final k in netWorthLiabilityKeys) if (!(n.breakdown[k] ?? Money.zero).isZero) k];
    Widget row(String key) => InkWell(
          onTap: () => openLink(context, NetWorthScreen._links[key]!),
          child: FigureRow(label: context.t(netWorthLabels[key]!), value: SignedMoney(n.breakdown[key]!, currency: c)),
        );
    final caveats = <String>[
      if ((n.caveats['unpricedHoldings'] ?? 0) > 0) context.t('أسهم بدون سعر محسوبة بتكلفتها: {0}', [n.caveats['unpricedHoldings']!]),
      if ((n.caveats['staleHoldings'] ?? 0) > 0) context.t('أسعار أسهم قديمة: {0}', [n.caveats['staleHoldings']!]),
      if ((n.caveats['unvaluedPortfolios'] ?? 0) > 0) context.t('محافظ بدون قيمة: {0}', [n.caveats['unvaluedPortfolios']!]),
      if ((n.caveats['unvaluedGoldPieces'] ?? 0) > 0) context.t('قطع ذهب أو فضة بدون سعر محسوبة بتكلفتها: {0}', [n.caveats['unvaluedGoldPieces']!]),
      if ((n.caveats['excludedAssets'] ?? 0) > 0) context.t('أصول مستبعدة من صافي الثروة: {0}', [n.caveats['excludedAssets']!]),
    ];
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      HeroSurface(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.t('صافي الثروة'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.textMuted)),
          const SizedBox(height: 6),
          FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: SignedMoney(n.netWorth, currency: c, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: p.textStrong))),
          const SizedBox(height: 4),
          Text(context.t('حتى {0}', [context.longDate(n.asOf)]), style: TextStyle(fontSize: 12, color: p.textFaint)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final ch in n.changes)
              if (ch.amount != null)
                DotBadge(
                  label: '${context.t(ch.days == 30 ? '30 يوماً' : ch.days == 90 ? '90 يوماً' : 'سنة')}: ${moneyLabel(context, ch.amount!, signed: true, currency: c)}${ch.percent == null ? '' : ' (${ch.percent}%)'}',
                  background: ch.amount!.isNegative ? p.expenseSoft : p.incomeSoft,
                  foreground: ch.amount!.isNegative ? p.expense : p.income,
                ),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      StatGrid(children: [
        StatTile(label: context.t('إجمالي الأصول'), child: MoneyBox(n.totalAssets, c)),
        StatTile(label: context.t('إجمالي الالتزامات'), child: MoneyBox(n.totalLiabilities, c)),
        StatTile(label: context.t('السيولة المتاحة'), hint: context.t('المحافظ − الديون − مديونية البطاقات'), child: MoneyBox(n.liquidity, c)),
        StatTile(label: context.t('الأصول والممتلكات'), hint: context.t('حصتك من القيمة التقديرية'), child: MoneyBox(n.breakdown['assets'] ?? Money.zero, c)),
      ]),
      const SizedBox(height: 12),
      GlassSurface(
        child: NavRow(
          icon: LucideIcons.calculator,
          label: context.t('صافي السيولة'),
          hint: context.t('فلوسك في الشهر ده أو شهرين أو 3 بعد اللي عليك فيهم.'),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LiquidityScreen())),
        ),
      ),
      PageHeading(context.t('تطور صافي الثروة')),
      GlassSurfaceBox(
        child: n.history.length < 2
            ? Text(
                context.t('يبدأ السجل من {0}: تُحفظ قيمة كل يوم من الآن، ولا تُنسب قيمة اليوم لأيام سابقة.', [n.since == null ? context.longDate(n.asOf) : context.longDate(n.since!)]),
                style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted),
              )
            : LineChart(
                points: [for (final h in n.history) (x: h.day, y: h.netWorth)],
                format: (v) => moneyLabel(context, v, currency: c),
                dateLabel: context.longDate,
                semanticsLabel: context.t('تطور صافي الثروة'),
              ),
      ),
      PageHeading(context.t('توزيع الأصول')),
      GlassSurfaceBox(
        child: Column(children: [
          for (final a in n.allocation)
            if (!a.value.isZero)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text(context.t(netWorthLabels[a.key]!), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.text))),
                    Text(percentText(a.percent), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.textStrong)),
                  ]),
                  const SizedBox(height: 5),
                  UsageBar(fraction: a.value.shareOf(n.totalAssets).clamp(0, 1), color: p.brandText, semanticLabel: '${context.t(netWorthLabels[a.key]!)} ${percentText(a.percent)}'),
                ]),
              ),
        ]),
      ),
      PageHeading(context.t('مكونات الثروة')),
      FigureCard(title: context.t('الأصول'), children: [for (final k in assets) row(k), FigureRow(label: context.t('إجمالي الأصول'), strong: true, value: SignedMoney(n.totalAssets, currency: c))]),
      const SizedBox(height: 12),
      FigureCard(title: context.t('الالتزامات'), children: [
        if (liabilities.isEmpty) FigureRow(label: context.t('لا توجد التزامات'), value: const SizedBox()),
        for (final k in liabilities) row(k),
        FigureRow(label: context.t('إجمالي الالتزامات'), strong: true, value: SignedMoney(n.totalLiabilities, currency: c)),
      ]),
      if (n.assetsByCategory.isNotEmpty) ...[
        PageHeading(context.t('الأصول والممتلكات حسب الفئة')),
        FigureCard(children: [
          for (final a in n.assetsByCategory) FigureRow(label: context.t(assetCategoryLabels[a.category] ?? a.category), hint: context.t('{0} أصل', [a.count]), value: SignedMoney(a.value, currency: c)),
        ]),
      ],
      if (caveats.isNotEmpty) ...[const SizedBox(height: 12), Notice(text: caveats.join('\n'), tone: Tone.warn, icon: LucideIcons.triangleAlert)],
      FootNote(context.t('صافي الثروة = إجمالي الأصول − إجمالي الالتزامات. الأصول: المحافظ والسلف والاستثمارات (ذهب وفضة وشهادات وأسهم وسحابات) والأصول؛ الالتزامات: الديون ومديونية البطاقات وأقساط الأصول المتبقية. كل بند يُحسب مرة واحدة، والسيولة تُعرض منفصلة عن الأصول.')),
    ]);
  }
}

/// A money figure inside a tile.
class MoneyBox extends StatelessWidget {
  const MoneyBox(this.amount, this.currency, {super.key});

  final Money amount;
  final String currency;

  @override
  Widget build(BuildContext context) => SignedMoney(amount, currency: currency);
}
