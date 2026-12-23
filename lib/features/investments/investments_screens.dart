import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/investments/investments_repository.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/surfaces.dart';
import '../extras/corporate_actions_screens.dart' show CorporateActionsScreen;
import '../invest_pro/intel_screens.dart' show IntelligenceHubScreen;
import '../planning/common.dart';
import '../wealth/kit.dart';
import 'goals_screen.dart';
import 'investment_forms.dart';
import 'market_today_screen.dart';

/// Shares and prices as the server wrote them, without trailing zeros («60.0000» → «60»).
String qty(String? v) {
  if (v == null) return '—';
  if (!v.contains('.')) return v;
  final t = v.replaceFirst(RegExp(r'0+$'), '');
  return t.endsWith('.') ? t.substring(0, t.length - 1) : t;
}

/// «الاستثمارات» (web InvestmentsPage): every portfolio's value (stocks at
/// their latest recorded price + its cash), what was put in, realized and
/// unrealized results and dividends — each counted once — and the way to the
/// watchlist, the realized report and investment goals.
class InvestmentsScreen extends StatelessWidget {
  const InvestmentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('الاستثمارات'),
      actions: [IconButton(tooltip: context.t('محفظة جديدة'), icon: const Icon(LucideIcons.plus), onPressed: () => openForm(context, const PortfolioFormScreen()))],
      body: ServerView<InvestmentsOverview>(load: repos.investments.overview, builder: (context, o, _) => _Hub(o: o)),
    );
  }
}

class _Hub extends StatelessWidget {
  const _Hub({required this.o});

  final InvestmentsOverview o;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget entry(IconData icon, String label, String hint, Widget page) => GlassSurface(
          child: ListTile(
            leading: IconTile(icon: icon, background: p.brandSoft, foreground: p.brandText, size: 36, iconSize: 17),
            title: Text(context.t(label), style: TextStyle(fontWeight: FontWeight.w700, color: p.textStrong)),
            subtitle: Text(context.t(hint), style: TextStyle(fontSize: 12, color: p.textMuted)),
            trailing: DirectionalIcon(LucideIcons.chevronRight, color: p.textFaint),
            onTap: () => pushPage(context, page),
          ),
        );
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      if (o.portfolios.isEmpty)
        EmptyCard(
          icon: LucideIcons.chartCandlestick,
          title: context.t('لا توجد محافظ استثمار بعد'),
          text: context.t('أنشئ محفظة (مثلاً حسابك لدى شركة السمسرة) وسجّل عمليات الشراء والبيع والتوزيعات؛ يُحسب متوسط التكلفة والأرباح المحققة وغير المحققة تلقائياً.'),
          action: PrimaryButton(label: context.t('محفظة جديدة'), icon: LucideIcons.plus, onPressed: () => openForm(context, const PortfolioFormScreen())),
        )
      else ...[
        HeroSurface(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.t('القيمة الحالية'), style: TextStyle(fontSize: 13, color: p.textMuted)),
            SignedMoney(o.value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: p.textStrong)),
            const SizedBox(height: 6),
            Row(children: [
              Text(context.t('إجمالي العائد'), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
              const SizedBox(width: 6),
              SignedMoney(o.totalReturn, signed: true, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
              const SizedBox(width: 6),
              PercentText(o.returnPercent, style: const TextStyle(fontSize: 12.5)),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        StatGrid(children: [
          StatTile(label: context.t('صافي المستثمر'), child: SignedMoney(o.netInvested)),
          StatTile(label: context.t('تكلفة الأسهم المحتفظ بها'), child: SignedMoney(o.costBasis)),
          StatTile(label: context.t('قيمة الأسهم'), child: SignedMoney(o.holdingsValue)),
          StatTile(label: context.t('النقدية في المحافظ'), child: SignedMoney(o.cash)),
          StatTile(label: context.t('أرباح/خسائر غير محققة'), child: SignedMoney(o.unrealized, signed: true)),
          StatTile(label: context.t('أرباح/خسائر محققة'), child: SignedMoney(o.realized, signed: true)),
          StatTile(label: context.t('التوزيعات المستلمة'), child: SignedMoney(o.dividends)),
        ]),
        if (o.marketState != 'active') ...[
          const SizedBox(height: 10),
          Notice(text: context.t('الأسعار هنا هي التي تسجلها بنفسك؛ لا يوجد مصدر أسعار آلي مفعّل على الخادم. السهم بدون سعر يُحسب بتكلفته.'), icon: LucideIcons.info),
        ],
        PageHeading(context.t('المحافظ')),
        for (final pf in o.portfolios) ...[
          GlassSurface(
            child: InkWell(
              onTap: () => pushPage(context, PortfolioScreen(id: pf.id)),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text(pf.name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong))),
                    if (pf.status == 'archived') ToneBadge(label: context.t('مؤرشفة'), tone: Tone.neutral),
                    const SizedBox(width: 6),
                    pf.figures.value == null ? Text(context.t('بدون قيمة')) : SignedMoney(pf.figures.value!, style: const TextStyle(fontWeight: FontWeight.w800)),
                  ]),
                  const SizedBox(height: 6),
                  Wrap(spacing: 10, runSpacing: 4, children: [
                    Text(context.t('{0} سهم مفتوح', [pf.openHoldings]), style: TextStyle(fontSize: 12, color: p.textMuted)),
                    Row(mainAxisSize: MainAxisSize.min, children: [Text('${context.t('العائد')} ', style: TextStyle(fontSize: 12, color: p.textMuted)), PercentText(pf.figures.returnPercent, style: const TextStyle(fontSize: 12))]),
                    if (pf.figures.unpricedHoldings > 0) ToneBadge(label: context.t('بدون سعر: {0}', [pf.figures.unpricedHoldings]), tone: Tone.warn),
                    if (pf.figures.staleHoldings > 0) ToneBadge(label: context.t('سعر قديم: {0}', [pf.figures.staleHoldings]), tone: Tone.warn),
                  ]),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
      PageHeading(context.t('أدوات')),
      entry(LucideIcons.activity, 'السوق اليوم', 'كل أسهم البورصة: كان بكام وبقى بكام', const MarketTodayScreen()),
      const SizedBox(height: 8),
      entry(LucideIcons.brainCircuit, 'ذكاء الاستثمار', 'الماسح والمخاطر والأخبار والتقارير والاكتتابات', const IntelligenceHubScreen()),
      const SizedBox(height: 8),
      entry(LucideIcons.eye, 'قائمة المتابعة', 'أسهم تتابعها ومراكز أغلقتها', const WatchlistScreen()),
      const SizedBox(height: 8),
      entry(LucideIcons.receipt, 'الأرباح والخسائر المحققة', 'كل بيع: التكلفة والمتحصل والنتيجة', const RealizedScreen()),
      const SizedBox(height: 8),
      entry(LucideIcons.target, 'الأهداف الاستثمارية', 'المستهدف والتقدم والمتبقي', const GoalsScreen()),
      const SizedBox(height: 8),
      entry(LucideIcons.split, 'الإجراءات المؤسسية', 'أسهم مجانية وتجزئة وحقوق اكتتاب وانقسامات', const CorporateActionsScreen()),
      FootNote(context.t('شراء الأسهم ليس مصروفاً: المال ينتقل من النقدية إلى الأسهم. الربح غير المحقق = القيمة بآخر سعر − التكلفة، والمحقق = صافي البيع − تكلفة الأسهم المباعة بمتوسط السعر. التوزيعات تُحسب مرة واحدة.')),
    ]);
  }
}

/// One portfolio (web InvestmentDetailPage): its figures, holdings at the average cost, allocation, dividends and the log.
class PortfolioScreen extends StatefulWidget {
  const PortfolioScreen({super.key, required this.id});

  final int id;

  @override
  State<PortfolioScreen> createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends State<PortfolioScreen> {
  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('المحفظة'),
      body: ServerView<(PortfolioDetail, Dividends)>(
        load: () async => (await repos.investments.portfolio(widget.id), await repos.investments.dividends(widget.id)),
        builder: (context, d, _) => _PortfolioBody(d: d.$1, dividends: d.$2),
      ),
    );
  }
}

class _PortfolioBody extends StatelessWidget {
  const _PortfolioBody({required this.d, required this.dividends});

  final PortfolioDetail d;
  final Dividends dividends;

  Future<void> _menu(BuildContext context, String v) async {
    final repos = Repos.of(context);
    switch (v) {
      case 'rename':
        await openForm(context, PortfolioFormScreen(portfolio: d));
      case 'archive':
        await runAction(context, () => repos.investments.setPortfolioStatus(d.id, d.status == 'archived' ? 'active' : 'archived'), d.status == 'archived' ? 'تمت الاستعادة' : 'تمت الأرشفة');
      case 'delete':
        if (await confirmAction(context, title: context.t('حذف المحفظة'), message: context.t('تُحذف المحفظة بكل عملياتها. لا يمكن التراجع.'), confirmLabel: context.t('حذف')) && context.mounted) {
          if (await runAction(context, () => repos.investments.deletePortfolio(d.id), 'تم حذف المحفظة') && context.mounted) Navigator.of(context).pop();
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final f = d.figures;
    final open = [for (final h in d.holdings) if (h.open) h];
    final heldIds = {for (final h in open) h.assetId};
    final watched = [for (final a in d.assets) if (!heldIds.contains(a.id)) a];
    final actions = <(IconData, String, Widget)>[
      (LucideIcons.shoppingCart, 'شراء', TradeFormScreen(portfolio: d, type: 'buy')),
      (LucideIcons.handCoins, 'بيع', TradeFormScreen(portfolio: d, type: 'sell')),
      (LucideIcons.gift, 'توزيعات', DividendFormScreen(portfolio: d)),
      (LucideIcons.arrowDownToLine, 'إيداع', CashFormScreen(portfolio: d, type: 'deposit')),
      (LucideIcons.arrowUpFromLine, 'سحب', CashFormScreen(portfolio: d, type: 'withdrawal')),
      // Listed stocks are priced automatically: the form is for the others (funds, unlisted stocks).
      if (d.assets.any((a) => !a.auto)) (LucideIcons.tag, 'سعر', PriceFormScreen(portfolio: d)),
      (LucideIcons.plus, 'سهم', AddStockFormScreen(portfolioId: d.id)),
    ];
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      HeroSurface(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(d.name, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: p.textStrong))),
            PopupMenuButton<String>(
              tooltip: context.t('إجراءات'),
              onSelected: (v) => _menu(context, v),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'rename', child: Text(context.t('تعديل'))),
                PopupMenuItem(value: 'archive', child: Text(context.t(d.status == 'archived' ? 'استعادة' : 'أرشفة'))),
                PopupMenuItem(value: 'delete', child: Text(context.t('حذف'))),
              ],
            ),
          ]),
          const SizedBox(height: 8),
          f.value == null ? Text(context.t('بدون قيمة')) : SignedMoney(f.value!, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: p.textStrong)),
          Row(children: [
            if (f.totalReturn != null) SignedMoney(f.totalReturn!, signed: true, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
            const SizedBox(width: 6),
            PercentText(f.returnPercent, style: const TextStyle(fontSize: 12.5)),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 74,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: actions.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final (icon, label, form) = actions[i];
            return SizedBox(
              width: 74,
              child: GlassSurface(
                child: InkWell(
                  onTap: () => openForm(context, form),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(icon, size: 20, color: p.brandText),
                    const SizedBox(height: 4),
                    Text(context.t(label), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.text)),
                  ]),
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 12),
      StatGrid(children: [
        StatTile(label: context.t('النقدية'), hint: d.pending != null && d.pending!.isPositive ? context.t('قيد التسوية {0}', [moneyLabel(context, d.pending!)]) : null, child: SignedMoney(f.cash)),
        StatTile(label: context.t('قيمة الأسهم'), child: SignedMoney(f.holdingsValue)),
        StatTile(label: context.t('تكلفة الأسهم'), child: SignedMoney(f.costBasis)),
        StatTile(label: context.t('غير محققة'), child: SignedMoney(f.unrealized, signed: true)),
        StatTile(label: context.t('محققة'), child: SignedMoney(f.realized, signed: true)),
        StatTile(label: context.t('توزيعات'), child: SignedMoney(f.dividends)),
        StatTile(label: context.t('صافي المستثمر'), hint: context.t('إيداعات {0} − سحوبات {1}', [moneyLabel(context, f.contributions), moneyLabel(context, f.withdrawals)]), child: SignedMoney(f.netInvested)),
        StatTile(label: context.t('رسوم وضرائب'), child: SignedMoney(f.feesPaid + f.taxesPaid)),
      ]),
      if (f.unpricedHoldings > 0 || f.staleHoldings > 0) ...[
        const SizedBox(height: 10),
        Notice(text: context.t('أسهم بدون سعر محسوبة بتكلفتها: {0} · أسعار قديمة: {1}', [f.unpricedHoldings, f.staleHoldings]), tone: Tone.warn, icon: LucideIcons.triangleAlert),
      ],
      PageHeading(context.t('الأسهم المحتفظ بها')),
      if (open.isEmpty) Text(context.t('لا توجد أسهم محتفظ بها'), style: TextStyle(color: p.textMuted)),
      for (final h in open) ...[
        GlassSurface(
          child: InkWell(
            onTap: () => pushPage(context, StockScreen(portfolio: d, holding: h)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${h.symbol == null ? '' : '${h.symbol} · '}${h.name}', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong)),
                      Text(context.t('{0} سهم · متوسط {1}', [qty(h.quantity), qty(h.averageCost)]), style: TextStyle(fontSize: 12, color: p.textMuted)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    h.marketValue == null ? Text(context.t('بدون سعر')) : SignedMoney(h.marketValue!, style: const TextStyle(fontWeight: FontWeight.w800)),
                    if (h.unrealized != null) Row(mainAxisSize: MainAxisSize.min, children: [SignedMoney(h.unrealized!, signed: true, style: const TextStyle(fontSize: 12)), const SizedBox(width: 4), PercentText(h.unrealizedPercent, style: const TextStyle(fontSize: 11.5))]),
                  ]),
                ]),
                if (h.price != null) ...[
                  const SizedBox(height: 4),
                  Text(context.t('آخر سعر {0} في {1}{2}', [qty(h.price), context.shortDate(h.priceDate!), h.stale ? ' · ${context.t('قديم')}' : '']), style: TextStyle(fontSize: 11.5, color: h.stale ? p.warning : p.textFaint)),
                ],
              ]),
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
      if (d.allocation.isNotEmpty) ...[
        PageHeading(context.t('توزيع المحفظة')),
        GlassSurfaceBox(
          child: Column(children: [
            for (final a in d.allocation)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [Expanded(child: Text(a.name, style: TextStyle(fontSize: 12.5, color: p.text))), Text('${a.weight}%', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.textStrong))]),
                  const SizedBox(height: 4),
                  UsageBar(fraction: (double.tryParse(a.weight) ?? 0) / 100, color: p.brandText, semanticLabel: '${a.name} ${a.weight}%'),
                ]),
              ),
            if (d.cashWeight != null)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Row(children: [Expanded(child: Text(context.t('النقدية'), style: TextStyle(fontSize: 12.5, color: p.text))), Text('${d.cashWeight}%', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.textStrong))]),
              ),
          ]),
        ),
      ],
      if (watched.isNotEmpty) ...[
        PageHeading(context.t('أسهم تتابعها في هذه المحفظة')),
        FigureCard(children: [
          for (final a in watched)
            FigureRow(
              label: '${a.symbol == null ? '' : '${a.symbol} · '}${a.name}',
              value: TextButton(onPressed: () => openForm(context, TradeFormScreen(portfolio: d, type: 'buy', assetId: a.id)), child: Text(context.t('شراء'))),
            ),
        ]),
      ],
      PageHeading(context.t('التوزيعات')),
      FigureCard(children: [
        FigureRow(label: context.t('المستلم'), hint: context.t('{0} توزيع', [dividends.receivedCount]), value: SignedMoney(dividends.receivedNet)),
        if (dividends.pendingNet.isPositive) FigureRow(label: context.t('متوقع ولم يُستلم'), value: SignedMoney(dividends.pendingNet)),
        for (final e in dividends.entries.take(8)) FigureRow(label: e.symbol ?? e.assetName ?? context.t('غير محدد'), hint: e.paymentDate == null ? null : context.longDate(e.paymentDate!), value: SignedMoney(e.net)),
      ]),
      PageHeading(context.t('سجل العمليات')),
      FigureCard(children: [
        if (d.transactions.isEmpty) FigureRow(label: context.t('لا توجد عمليات'), value: const SizedBox()),
        for (final t in d.transactions) _TxRow(t: t),
      ]),
    ]);
  }
}

class _TxRow extends StatelessWidget {
  const _TxRow({required this.t});

  final InvestmentTx t;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final trade = t.type == 'buy' || t.type == 'sell';
    final hint = [
      context.longDate(t.date),
      if (trade) context.t('{0} × {1}', [qty(t.quantity), qty(t.unitPrice)]),
      if (!t.fees.isZero) context.t('رسوم {0}', [moneyLabel(context, t.fees)]),
      if (t.walletName != null) t.walletName!,
      if (t.reversed) context.t('ملغاة: {0}', [t.reversalReason ?? '']),
    ].join(' · ');
    return FigureRow(
      label: '${context.t(txTypeLabels[t.type] ?? t.type)}${t.assetName == null ? '' : ' · ${t.assetName}'}',
      hint: hint,
      value: Row(mainAxisSize: MainAxisSize.min, children: [
        SignedMoney(t.net, style: TextStyle(decoration: t.reversed ? TextDecoration.lineThrough : null, color: t.reversed ? p.textFaint : null)),
        if (!t.reversed)
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: context.t('إلغاء العملية'),
            icon: Icon(LucideIcons.undo2, size: 16, color: p.textMuted),
            onPressed: () async {
              final reason = await askReason(context, title: context.t('إلغاء العملية'), message: context.t('تبقى العملية في السجل ملغاة، ويُعاد حساب المحفظة كأنها لم تحدث.'), confirmLabel: context.t('إلغاء العملية'));
              if (reason == null || !context.mounted) return;
              await runAction(context, () => Repos.of(context).investments.reverse(t.id, reason), 'تم إلغاء العملية');
            },
          ),
      ]),
    );
  }
}

/// One stock in a portfolio: the holding, its price history with the trades marked, and its log.
class StockScreen extends StatelessWidget {
  const StockScreen({super.key, required this.portfolio, required this.holding});

  final PortfolioDetail portfolio;
  final Holding holding;

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    final h = holding;
    final p = context.palette;
    return PlanningScaffold(
      title: h.symbol ?? h.name,
      body: ServerView<PriceHistory>(
        load: () => repos.investments.priceHistory(h.assetId),
        builder: (context, ph, _) {
          final points = [for (final x in ph.points) (x: x.date, y: x.price)];
          final marks = <int>{};
          for (final t in ph.trades) {
            final i = ph.points.indexWhere((x) => !x.date.isBefore(t.date));
            if (i >= 0) marks.add(i);
          }
          final log = [for (final t in portfolio.transactions) if (t.assetId == h.assetId) t];
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            Text(h.name, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: p.textStrong)),
            if (h.sector != null) Text(h.sector!, style: TextStyle(fontSize: 12.5, color: p.textMuted)),
            const SizedBox(height: 12),
            StatGrid(children: [
              StatTile(label: context.t('الكمية'), child: Text(qty(h.quantity))),
              StatTile(label: context.t('متوسط سعر الشراء'), child: Text(qty(h.averageCost))),
              StatTile(label: context.t('التكلفة'), child: SignedMoney(h.costBasis)),
              StatTile(
                label: context.t('القيمة السوقية'),
                hint: h.price == null ? null : [context.t('آخر سعر {0}', [qty(h.price)]), if (h.autoSource != null) context.t('تلقائي')].join(' · '),
                child: h.marketValue == null ? Text(context.t('بدون سعر')) : SignedMoney(h.marketValue!),
              ),
              StatTile(label: context.t('غير محققة'), hint: h.unrealizedPercent == null ? null : '${h.unrealizedPercent}%', child: h.unrealized == null ? const Text('—') : SignedMoney(h.unrealized!, signed: true)),
              StatTile(label: context.t('محققة'), child: SignedMoney(h.realized, signed: true)),
              StatTile(label: context.t('توزيعات'), child: SignedMoney(h.dividends)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => openForm(context, TradeFormScreen(portfolio: portfolio, type: 'buy', assetId: h.assetId)), child: Text(context.t('شراء')))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton(onPressed: () => openForm(context, TradeFormScreen(portfolio: portfolio, type: 'sell', assetId: h.assetId)), child: Text(context.t('بيع')))),
              if (h.autoSource == null) ...[
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton(onPressed: () => openForm(context, PriceFormScreen(portfolio: portfolio, assetId: h.assetId)), child: Text(context.t('سعر')))),
              ],
            ]),
            if (h.autoSource != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(context.t('سعر السهم ده بيتحدث تلقائياً كل 15 دقيقة أثناء الجلسة، وسعر الإغلاق بعدها — مش محتاج تكتبه.'), style: TextStyle(fontSize: 12, color: p.textMuted)),
              ),
            PageHeading(context.t('السعر عبر الزمن')),
            GlassSurfaceBox(
              child: points.length < 2
                  ? Text(context.t('سجّل سعرين على الأقل ليظهر الرسم.'), style: TextStyle(color: p.textMuted))
                  : LineChart(points: points, markers: marks, format: (v) => qty(v.value.toString()), dateLabel: context.longDate, semanticsLabel: context.t('السعر عبر الزمن')),
            ),
            if (marks.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('النقاط الملونة: أيام الشراء والبيع'), style: TextStyle(fontSize: 11.5, color: p.textFaint))),
            PageHeading(context.t('سجل التداول')),
            FigureCard(children: [for (final t in log) _TxRow(t: t)]),
          ]);
        },
      ),
    );
  }
}

/// «قائمة المتابعة» (web WatchlistPage): stocks you watch or sold, their latest recorded price and moves.
class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('قائمة المتابعة'),
      body: ServerView<List<WatchRow>>(
        load: repos.investments.watchlist,
        builder: (context, rows, _) {
          final p = context.palette;
          if (rows.isEmpty) {
            return ListView(padding: const EdgeInsets.all(16), children: [
              EmptyCard(icon: LucideIcons.eye, title: context.t('قائمة المتابعة فارغة'), text: context.t('أضف سهماً إلى محفظة دون شرائه («سهم» في صفحة المحفظة) ليظهر هنا مع سعره وتغيره.')),
            ]);
          }
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            FigureCard(children: [
              for (final r in rows)
                FigureRow(
                  label: '${r.symbol == null ? '' : '${r.symbol} · '}${r.name}',
                  hint: [r.portfolioName, context.t(r.kind == 'closed' ? 'مركز مغلق' : 'متابعة'), if (r.lastSalePrice != null) context.t('آخر بيع {0}', [qty(r.lastSalePrice)])].join(' · '),
                  value: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(r.price == null ? context.t('بدون سعر') : qty(r.price), style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong)),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('${context.t('يوم')} ', style: TextStyle(fontSize: 11, color: p.textFaint)),
                      PercentText(r.dayChange, style: const TextStyle(fontSize: 11.5)),
                      Text('  ${context.t('شهر')} ', style: TextStyle(fontSize: 11, color: p.textFaint)),
                      PercentText(r.monthChange, style: const TextStyle(fontSize: 11.5)),
                    ]),
                    if (r.sinceSale != null) Row(mainAxisSize: MainAxisSize.min, children: [Text('${context.t('منذ البيع')} ', style: TextStyle(fontSize: 11, color: p.textFaint)), PercentText(r.sinceSale, style: const TextStyle(fontSize: 11.5))]),
                  ]),
                ),
            ]),
            FootNote(context.t('التغير من الأسعار المسجلة فقط (اليوم: عن آخر سعر سابق؛ الشهر: عن سعر قبل 30 يوماً أو أكثر). لا يُقدَّر أي سعر.')),
          ]);
        },
      ),
    );
  }
}

/// «الأرباح والخسائر المحققة» (web RealizedReportPage): each sale at the average cost.
class RealizedScreen extends StatelessWidget {
  const RealizedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('الأرباح والخسائر المحققة'),
      body: ServerView<RealizedReport>(
        load: repos.investments.realized,
        builder: (context, r, _) {
          if (r.rows.isEmpty) {
            return ListView(padding: const EdgeInsets.all(16), children: [EmptyCard(icon: LucideIcons.receipt, title: context.t('لا توجد مبيعات بعد'), text: context.t('يظهر هنا كل بيع بتكلفته ومتحصله وربحه أو خسارته.'))]);
          }
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            StatGrid(children: [
              StatTile(label: context.t('صافي المحقق'), hint: r.returnPercent == null ? null : '${r.returnPercent}%', child: SignedMoney(r.net, signed: true)),
              StatTile(label: context.t('الأرباح'), child: SignedMoney(r.profit)),
              StatTile(label: context.t('الخسائر'), child: SignedMoney(-r.loss)),
              StatTile(label: context.t('صافي المتحصل'), child: SignedMoney(r.proceeds)),
            ]),
            PageHeading(context.t('المبيعات')),
            FigureCard(children: [
              for (final s in r.rows)
                FigureRow(
                  label: '${s.symbol ?? s.assetName} · ${context.longDate(s.date)}',
                  hint: context.t('{0} × {1} · متوسط التكلفة {2} · {3}', [qty(s.quantity), qty(s.unitPrice), qty(s.averageCost), s.portfolioName]),
                  value: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [SignedMoney(s.realized, signed: true), PercentText(s.returnPercent, style: const TextStyle(fontSize: 11.5))]),
                ),
            ]),
            FootNote(context.t('المحقق = صافي البيع (بعد الرسوم والضرائب) − تكلفة الأسهم المباعة بمتوسط سعر الشراء.')),
          ]);
        },
      ),
    );
  }
}

/// Holds the [Money] type in this library's public surface (used by the forms).
typedef MoneyAmount = Money;
