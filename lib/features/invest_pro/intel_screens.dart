import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../extras/clouds_screens.dart';
import '../extras/corporate_actions_screens.dart';
import '../extras/intelligence_settings_screen.dart';
import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/investments/advanced_investments_repository.dart';
import '../../data/server_repo.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../parity/parity_kit.dart';
import '../payday/payday_forms.dart' show PickDate;
import '../planning/common.dart';
import '../wealth/kit.dart';
import 'invest_more_screens.dart';

Money _m(Json j, String k) => Money.parse(j.text(k, '0'));
String _l(BuildContext c, String table, String? key) => c.t(InvestLabels.of(table, key));
String _pct(Object? v) => v == null ? '—' : '$v%';

/// Loads the label tables before the screen's data.
Future<T> _withLabels<T>(Future<T> Function() load) async {
  await InvestLabels.load();
  return load();
}

/// «ذكاء الاستثمار» (web InvestmentIntelligencePage): your portfolios'
/// value, cash, results and findings; the market data status; and every
/// advanced tool — scanner, signals, risk, decisions, news, market data and
/// calendar, reports, rewards, IPOs, rights, the Strategy Lab, Thndr import.
class IntelligenceHubScreen extends StatelessWidget {
  const IntelligenceHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('ذكاء الاستثمار'),
      body: ServerView<Json>(
        load: () => _withLabels(repo.intelligence),
        builder: (context, d, _) {
          final p = context.palette;
          final t = d.objOr('totals');
          final market = d.objOr('market');
          final portfolios = d.list('portfolios');
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            StatGrid(children: [
              StatTile(label: context.t('قيمة المحافظ'), hint: context.t('{0} محفظة', [t.intOr('portfolios')]), child: SignedMoney(_m(t, 'value'))),
              StatTile(label: context.t('النقدية'), child: SignedMoney(_m(t, 'cash'))),
              StatTile(label: context.t('ربح محقق'), child: SignedMoney(_m(t, 'realized'), signed: true)),
              StatTile(label: context.t('ربح غير محقق'), child: SignedMoney(_m(t, 'unrealized'), signed: true)),
              StatTile(label: context.t('التوزيعات'), child: SignedMoney(_m(t, 'dividends'))),
              StatTile(label: context.t('أسهم مفتوحة'), child: Text(context.count(t.intOr('openHoldings')))),
            ]),
            const SizedBox(height: 10),
            _MarketStatus(market: market),
            PageHeading(context.t('المحافظ')),
            for (final pf in portfolios) ...[
              GlassSurface(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(pf.text('name'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
                  Text(context.t('القيمة {0} · النقدية {1} · {2} سهم', [moneyLabel(context, _m(pf, 'value')), moneyLabel(context, _m(pf, 'cash')), pf.intOr('openHoldings')]), style: TextStyle(fontSize: 12, color: p.textMuted)),
                  // The server's sentence (`text`, already in the account's language; shared intelligence.ts), never the bare code.
                  for (final f in pf.list('findings')) Text('• ${context.t(f.text('text', f.text('message', f.text('code'))))}', style: TextStyle(fontSize: 12, color: p.warning)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    OutlinedButton.icon(onPressed: () => pushPage(context, RiskScreen(portfolioId: pf.intOr('portfolioId'), name: pf.text('name'))), icon: const Icon(LucideIcons.shieldAlert, size: 16), label: Text(context.t('المخاطر'))),
                    OutlinedButton.icon(onPressed: () => pushPage(context, DecisionsScreen(portfolioId: pf.intOr('portfolioId'), name: pf.text('name'))), icon: const Icon(LucideIcons.listChecks, size: 16), label: Text(context.t('القرارات'))),
                    OutlinedButton.icon(onPressed: () => pushPage(context, PerformanceScreen(portfolioId: pf.intOr('portfolioId'), name: pf.text('name'))), icon: const Icon(LucideIcons.chartLine, size: 16), label: Text(context.t('الأداء'))),
                    OutlinedButton.icon(onPressed: () => pushPage(context, ThndrImportScreen(portfolioId: pf.intOr('portfolioId'), name: pf.text('name'))), icon: const Icon(LucideIcons.fileInput, size: 16), label: Text(context.t('استيراد ثاندر'))),
                  ]),
                ]),
              ),
              const SizedBox(height: 10),
            ],
            if (portfolios.isEmpty) EmptyCard(icon: LucideIcons.chartCandlestick, title: context.t('لا توجد محافظ بعد'), text: context.t('أنشئ محفظة من «الاستثمارات» أولاً.')),
            MenuSection(title: context.t('أدوات التحليل'), rows: [
              NavRow(icon: LucideIcons.radar, label: context.t('ماسح الأسهم'), hint: context.t('الإشارات الفنية لكل سهم ولماذا'), onTap: () => pushPage(context, const ScannerScreen())),
              NavRow(icon: LucideIcons.newspaper, label: context.t('أخبار الاستثمار'), hint: context.t('أخبار الشركات وأثرها المحتمل على أسهمك'), onTap: () => pushPage(context, const InvestNewsScreen())),
              NavRow(icon: LucideIcons.chartBar, label: context.t('بيانات السوق'), hint: context.t('المؤشرات وحالة الأسعار'), onTap: () => pushPage(context, const MarketDataScreen())),
              NavRow(icon: LucideIcons.calendarDays, label: context.t('تقويم السوق'), hint: context.t('الجمعيات العمومية والتوزيعات والإفصاحات'), onTap: () => pushPage(context, const MarketCalendarScreen())),
              NavRow(icon: LucideIcons.flaskConical, label: context.t('معمل الاستراتيجيات'), hint: context.t('اختبار استراتيجية على أسعار سابقة'), onTap: () => pushPage(context, const StrategyLabScreen())),
              NavRow(icon: LucideIcons.slidersHorizontal, label: context.t('إعدادات الذكاء'), hint: context.t('مصدر الأسعار والمؤشرات وحدود التركّز'), onTap: () => pushPage(context, const IntelligenceSettingsScreen())),
            ]),
            MenuSection(title: context.t('التقارير والاكتتابات'), rows: [
              NavRow(icon: LucideIcons.fileChartColumn, label: context.t('تقارير الاستثمار'), hint: context.t('التقرير السنوي والضرائب والتكاليف'), onTap: () => pushPage(context, const AnnualReportScreen())),
              NavRow(icon: LucideIcons.badgePercent, label: context.t('الاكتتابات'), hint: context.t('الطروحات وطلباتك والتخصيص'), onTap: () => pushPage(context, const OfferingsScreen())),
              NavRow(icon: LucideIcons.ticket, label: context.t('حقوق الاكتتاب'), hint: context.t('الحقوق المستحقة والمباعة والمتبقية'), onTap: () => pushPage(context, const RightsScreen())),
              NavRow(icon: LucideIcons.award, label: context.t('مكافآت الاستثمار'), hint: context.t('المهام والتحديات والإنجازات'), onTap: () => pushPage(context, const InvestRewardsScreen())),
              NavRow(icon: LucideIcons.split, label: context.t('الإجراءات المؤسسية'), hint: context.t('أسهم مجانية وتجزئة وحقوق اكتتاب وانقسامات'), onTap: () => pushPage(context, const CorporateActionsScreen())),
              NavRow(icon: LucideIcons.cloud, label: context.t('سحابات الادخار'), hint: context.t('أرصدة باسم تنمو بعائد سنوي تحدده'), onTap: () => pushPage(context, const CloudsScreen())),
            ]),
            FootNote(context.t('التحليلات مبنية على بياناتك والأسعار المسجلة فقط — ليست توصية بالشراء أو البيع ولا وعداً بعائد.')),
          ]);
        },
      ),
    );
  }
}

class _MarketStatus extends StatelessWidget {
  const _MarketStatus({required this.market});

  final Json market;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final configured = market.text('state') != 'not_configured';
    return InfoCard(
      icon: configured ? LucideIcons.wifi : LucideIcons.wifiOff,
      tone: configured ? p.income : p.warning,
      text: configured
          ? context.t('مزود الأسعار: {0} · {1} ورقة مالية', [market.text('providerName', '—'), market.intOr('securities')])
          : context.t('لا يوجد مزود أسعار مفعّل: التحليلات تعتمد على الأسعار التي تسجلها بنفسك.'),
    );
  }
}

// ---------------------------------------------------------------- scanner & signals

class ScannerScreen extends StatelessWidget {
  const ScannerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('ماسح الأسهم'),
      body: ServerView<Json>(
        load: () => _withLabels(repo.scanner),
        builder: (context, d, _) {
          final t = d.objOr('totals');
          final stocks = d.list('stocks');
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            StatGrid(children: [
              StatTile(label: context.t('الأسهم'), child: Text(context.count(t.intOr('stocks')))),
              StatTile(label: context.t('بإشارات'), child: Text(context.count(t.intOr('withSignals')))),
              StatTile(label: context.t('الإشارات'), child: Text(context.count(t.intOr('signals')))),
              StatTile(label: context.t('بدون أسعار'), child: Text(context.count(t.intOr('withoutPrices')))),
            ]),
            const SizedBox(height: 8),
            _MarketStatus(market: d.objOr('market')),
            const SizedBox(height: 8),
            if (stocks.isEmpty) EmptyCard(icon: LucideIcons.radar, title: context.t('لا توجد أسهم للفحص')),
            for (final s in stocks) ...[_StockSignals(s: s, onOpen: () => pushPage(context, SignalsScreen(assetId: s.intOr('assetId'), name: s.text('name')))), const SizedBox(height: 8)],
          ]);
        },
      ),
    );
  }
}

class _StockSignals extends StatelessWidget {
  const _StockSignals({required this.s, this.onOpen});

  final Json s;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final signals = s.list('signals');
    final prov = s.objOr('provenance');
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(18),
      child: GlassSurface(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('${s.text('name')} · ${s.text('symbol')}', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong))),
            if (s.flag('held')) ToneBadge(label: context.t('مملوك'), tone: Tone.brand),
          ]),
          Text(
            [if (s['lastClose'] != null) context.t('آخر إغلاق {0}', [s.text('lastClose')]), if (s['lastDate'] != null) context.longDate(parseDay(s.text('lastDate'))), _l(context, 'PRICE_FRESHNESS_LABELS', prov.str('freshness')), _l(context, 'PRICE_CONFIDENCE_LABELS', prov.str('confidence'))].join(' · '),
            style: TextStyle(fontSize: 12, color: p.textMuted),
          ),
          const SizedBox(height: 6),
          if (signals.isEmpty)
            Text(context.t('لا توجد إشارات حالياً'), style: TextStyle(fontSize: 12.5, color: p.textFaint))
          else
            for (final sg in signals)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(sg.text('direction') == 'bullish' ? LucideIcons.trendingUp : sg.text('direction') == 'bearish' ? LucideIcons.trendingDown : LucideIcons.minus, size: 16, color: sg.text('direction') == 'bullish' ? p.income : sg.text('direction') == 'bearish' ? p.expense : p.textMuted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${_l(context, 'SIGNAL_LABELS', sg.text('code'))} · ${_l(context, 'SIGNAL_QUALITY_LABELS', sg.str('quality'))}\n${context.t(sg.text('reason'))}',
                      style: TextStyle(fontSize: 12.5, height: 1.5, color: p.text),
                    ),
                  ),
                ]),
              ),
          if (s.list('unavailable').isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              context.t('غير متاح: {0}', [s.list('unavailable').map((u) => '${_l(context, 'SCAN_CHECK_LABELS', u.text('check'))} (${context.t(InvestLabels.of('', u.text('reason')))}${u['needed'] != null ? ' ${u.intOr('have')}/${u.intOr('needed')}' : ''})').join('، ')]),
              style: TextStyle(fontSize: 11.5, height: 1.5, color: p.textFaint),
            ),
          ],
        ]),
      ),
    );
  }
}

class SignalsScreen extends StatelessWidget {
  const SignalsScreen({super.key, required this.assetId, required this.name});

  final int assetId;
  final String name;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: name,
      body: ServerView<(Json, Json)>(
        load: () => _withLabels(() async => (await repo.signals(assetId), await repo.assetIntelligence(assetId))),
        builder: (context, d, _) {
          final p = context.palette;
          final (sig, intel) = d;
          final ind = intel.objOr('indicators');
          final holding = intel['holding'] as Json?;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            _StockSignals(s: sig.objOr('stock')),
            if (holding != null) ...[
              PageHeading(context.t('مركزك')),
              FigureCard(children: [
                for (final k in ['quantity', 'averageCost', 'costBasis', 'marketValue', 'unrealized', 'unrealizedPercent', 'weight'])
                  if (holding[k] != null) FigureRow(label: context.t(const {'quantity': 'الكمية', 'averageCost': 'متوسط التكلفة', 'costBasis': 'التكلفة', 'marketValue': 'القيمة السوقية', 'unrealized': 'ربح غير محقق', 'unrealizedPercent': 'نسبة الربح', 'weight': 'الوزن في المحفظة'}[k]!), value: Text(k.endsWith('Percent') || k == 'weight' ? _pct(holding[k]) : '${holding[k]}', textDirection: TextDirection.ltr)),
              ]),
            ],
            PageHeading(context.t('المؤشرات')),
            FigureCard(children: [
              for (final e in ind.entries)
                FigureRow(
                  label: e.key.toUpperCase(),
                  value: Text(
                    e.value is Map ? ((e.value as Map)['available'] == false ? context.t(InvestLabels.of('', '${(e.value as Map)['reason']}')) : ((e.value as Map)['value'] ?? (e.value as Map)['latest'] ?? '—').toString()) : '${e.value ?? '—'}',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontSize: 12.5, color: p.text),
                  ),
                ),
            ]),
            PageHeading(context.t('سجل الإشارات')),
            if (sig.list('history').isEmpty)
              Text(context.t('لا توجد إشارات سابقة'), style: TextStyle(color: p.textMuted))
            else
              FigureCard(children: [for (final h in sig.list('history')) FigureRow(label: _l(context, 'SIGNAL_LABELS', h.text('code')), hint: h['asOf'] == null ? null : context.longDate(parseDay(h.text('asOf'))), value: Text(_l(context, 'SIGNAL_DIRECTION_LABELS', h.str('direction'))))]),
            FootNote(context.t('الإشارة وصف لما حدث في الأسعار المسجلة — ليست توصية.')),
          ]);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- news

class InvestNewsScreen extends StatefulWidget {
  const InvestNewsScreen({super.key});

  @override
  State<InvestNewsScreen> createState() => _InvestNewsScreenState();
}

class _InvestNewsScreenState extends State<InvestNewsScreen> {
  bool _mine = false;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('أخبار الاستثمار'),
      body: ServerView<Json>(
        load: () => _withLabels(repo.news),
        builder: (context, d, _) {
          final p = context.palette;
          final all = d.list('items');
          final items = (_mine ? all.where((i) => i.list('stocks').isNotEmpty).toList() : all).take(150).toList();
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            Wrap(spacing: 6, children: [
              ChoicePill(label: context.t('كل الأخبار'), selected: !_mine, onTap: () => setState(() => _mine = false)),
              ChoicePill(label: context.t('أسهمي فقط'), selected: _mine, onTap: () => setState(() => _mine = true)),
            ]),
            const SizedBox(height: 8),
            if (items.isEmpty) EmptyCard(icon: LucideIcons.newspaper, title: context.t('لا توجد أخبار')),
            for (final i in items) ...[
              InkWell(
                onTap: i['url'] == null ? null : () => openExternal(context, i.text('url')),
                borderRadius: BorderRadius.circular(18),
                child: GlassSurface(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(i.text('headline'), style: TextStyle(fontSize: 13.5, height: 1.5, fontWeight: FontWeight.w700, color: p.textStrong)),
                    const SizedBox(height: 4),
                    Text([i.text('publisher'), if (i['publishedAt'] != null) sinceLabel(context, i.time('publishedAt'))].join(' · '), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
                    if (i.list('stocks').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Wrap(spacing: 4, children: [for (final s in i.list('stocks')) ToneBadge(label: s.text('symbol', s.text('name')), tone: Tone.brand)])),
                  ]),
                ),
              ),
              const SizedBox(height: 8),
            ],
            FootNote(context.t('الأخبار من مصادرها كما نُشرت؛ ربطها بأسهمك آلي وقد يخطئ — راجع المصدر قبل أي قرار.')),
          ]);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- risk & decisions

class RiskScreen extends StatelessWidget {
  const RiskScreen({super.key, required this.portfolioId, required this.name});

  final int portfolioId;
  final String name;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('مخاطر {0}', [name]),
      body: ServerView<Json>(
        load: () => _withLabels(() => repo.risk(portfolioId)),
        builder: (context, d, _) {
          final p = context.palette;
          final score = d.objOr('score');
          final conc = d.objOr('concentration');
          final dd = d.objOr('drawdown');
          final level = score.text('level');
          final tone = switch (level) { 'low' => p.income, 'moderate' => p.warning, 'high' || 'critical' => p.expense, _ => p.textMuted };
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            HeroSurface(
              child: Row(children: [
                Text(score['score'] == null ? '—' : '${score['score']}', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: tone)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(context.t('مؤشر المخاطر: {0}', [context.t(InvestLabels.of('', level))]), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
                    Text(context.t('تغطية البيانات {0}%', [score.intOr('coverage')]), style: TextStyle(fontSize: 12, color: p.textMuted)),
                  ]),
                ),
              ]),
            ),
            PageHeading(context.t('العوامل')),
            FigureCard(children: [
              for (final f in score.list('factors'))
                FigureRow(
                  label: context.t(InvestLabels.of('', f.text('key'))),
                  hint: [context.t('الوزن {0}', [f.intOr('weight')]), for (final i in f.list('inputs')) '${context.t(InvestLabels.of('', i.text('key')))}: ${i.text('value')}', if (f['missing'] != null) context.t(InvestLabels.of('', f.text('missing')))].join(' · '),
                  value: Text(f.flag('available') ? '${f['score']}' : context.t('غير متاح'), style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong)),
                ),
            ]),
            PageHeading(context.t('التركّز')),
            FigureCard(children: [
              if (conc['largest'] != null) FigureRow(label: context.t('أكبر سهم'), hint: (conc['largest'] as Json).text('name'), value: Text(_pct((conc['largest'] as Json)['weight']))),
              FigureRow(label: context.t('أكبر 5 أسهم'), value: Text(_pct(conc['top5Weight']))),
              if (conc['largestSector'] != null) FigureRow(label: context.t('أكبر قطاع'), hint: (conc['largestSector'] as Json).text('label'), value: Text(_pct((conc['largestSector'] as Json)['weight']))),
            ]),
            PageHeading(context.t('التراجع من القمة')),
            FigureCard(children: [
              FigureRow(label: context.t('أقصى تراجع'), value: Text(_pct(dd.objOr('maxDrawdown')['percent']))),
              FigureRow(label: context.t('التراجع الحالي'), value: Text(_pct(dd['current']))),
              FigureRow(label: context.t('المطلوب للتعافي'), value: Text(_pct(dd['recoveryNeeded']))),
            ]),
            PageHeading(context.t('الأسهم')),
            FigureCard(children: [
              for (final h in d.list('holdings'))
                FigureRow(
                  label: '${h.text('name')} · ${h.text('symbol')}',
                  hint: [context.t('الوزن {0}', [_pct(h['weight'])]), if (h['sector'] != null) h.text('sector'), _l(context, 'PRICE_FRESHNESS_LABELS', h.objOr('provenance').str('freshness'))].join(' · '),
                  value: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    if (h['marketValue'] != null) SignedMoney(_m(h, 'marketValue')),
                    if (h['unrealized'] != null) Text(_pct(h['unrealizedPercent']), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 11.5, color: _m(h, 'unrealized').isNegative ? p.expense : p.income)),
                  ]),
                ),
            ]),
            FootNote(context.t('مؤشر وصفي من بياناتك المسجلة (0 أقل مخاطرة) — ليس تقييماً استثمارياً ولا توصية.')),
          ]);
        },
      ),
    );
  }
}

class DecisionsScreen extends StatelessWidget {
  const DecisionsScreen({super.key, required this.portfolioId, required this.name});

  final int portfolioId;
  final String name;

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('قرارات {0}', [name]),
      body: ServerView<Json>(
        load: () => _withLabels(() => repo.decisions(portfolioId)),
        builder: (context, d, _) {
          final p = context.palette;
          final rules = d.objOr('rules');
          final counts = d.objOr('summary').objOr('counts');
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            Wrap(spacing: 6, runSpacing: 6, children: [for (final c in counts.entries) if ((c.value as num) > 0) ToneBadge(label: '${_l(context, 'DECISION_LABELS', c.key)}: ${c.value}', tone: Tone.neutral)]),
            PageHeading(context.t('قواعدك')),
            FigureCard(children: [
              FigureRow(label: context.t('وقف الخسارة'), value: Text(_pct(rules['stopLossPercent']))),
              FigureRow(label: context.t('الوقف المتحرك'), hint: context.t('يبدأ بعد ربح {0}', [_pct(rules['trailingActivationPercent'])]), value: Text(_pct(rules['trailingStopPercent']))),
              FigureRow(label: context.t('البيع عند الأهداف'), value: Text('${rules['target1Exit']}% · ${rules['target2Exit']}% · ${rules['target3Exit']}%', textDirection: TextDirection.ltr)),
            ]),
            PageHeading(context.t('الأسهم')),
            for (final h in d.list('holdings')) ...[
              GlassSurface(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text('${h.text('name')} · ${h.text('symbol')}', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong))),
                    ToneBadge(label: _l(context, 'DECISION_LABELS', h.text('decision')), tone: switch (h.text('decision')) { 'stop_loss' || 'sell' => Tone.bad, 'partial_take_profit' => Tone.brand, 'hold_with_caution' => Tone.warn, 'hold' => Tone.good, _ => Tone.neutral }),
                  ]),
                  Text(context.t('السعر {0} · متوسط التكلفة {1} · {2}', [h.text('price', '—'), h.text('averageCost', '—'), _pct(h['unrealizedPercent'])]), style: TextStyle(fontSize: 12, color: p.textMuted)),
                  for (final r in h.strings('reasons')) Text('• ${context.t(InvestLabels.of('', r))}', style: TextStyle(fontSize: 12, color: p.text)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 4, runSpacing: 4, children: [
                    for (final e in h.list('evidence'))
                      ToneBadge(label: '${context.t(InvestLabels.of('', e.text('key')))}: ${context.t(InvestLabels.of('', e.text('stance')))}', tone: switch (e.text('stance')) { 'bullish' => Tone.good, 'bearish' => Tone.bad, 'unavailable' => Tone.neutral, _ => Tone.brand }),
                  ]),
                ]),
              ),
              const SizedBox(height: 8),
            ],
            FootNote(context.t('القرار تطبيق لقواعدك على بياناتك المسجلة — ليس توصية ولا يضمن نتيجة.')),
          ]);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- market data & calendar

class MarketDataScreen extends StatelessWidget {
  const MarketDataScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('بيانات السوق'),
      body: ServerView<(List<Json>, Json)>(
        load: () => _withLabels(() async => (await repo.benchmarks(), await repo.intelligence())),
        builder: (context, d, _) {
          final p = context.palette;
          final (bench, intel) = d;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            _MarketStatus(market: intel.objOr('market')),
            PageHeading(context.t('المؤشرات')),
            FigureCard(children: [
              for (final b in bench)
                FigureRow(
                  label: b.text('name'),
                  hint: b['retrievedAt'] != null ? sinceLabel(context, b.time('retrievedAt')) : context.t(InvestLabels.of('', b.text('state'))),
                  value: b['last'] == null
                      ? Text('—', style: TextStyle(color: p.textFaint))
                      : Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(b.text('last'), textDirection: TextDirection.ltr, style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong)),
                          if (b['changePercent'] != null) PercentText(b.text('changePercent'), style: const TextStyle(fontSize: 11.5)),
                        ]),
                ),
            ]),
            FootNote(context.t('بدون مزود أسعار مفعّل لا تظهر قيم المؤشرات؛ لم نخترع أي سعر.')),
          ]);
        },
      ),
    );
  }
}

class MarketCalendarScreen extends StatelessWidget {
  const MarketCalendarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = Repos.of(context).parity.invest;
    return PlanningScaffold(
      title: context.t('تقويم السوق'),
      actions: [IconButton(tooltip: context.t('حدث جديد'), icon: const Icon(LucideIcons.plus), onPressed: () => openForm(context, const CalendarEventFormScreen()))],
      body: ServerView<List<Json>>(
        load: () => _withLabels(repo.calendar),
        builder: (context, list, _) {
          final p = context.palette;
          if (list.isEmpty) {
            return ListView(padding: const EdgeInsets.all(16), children: [
              EmptyCard(icon: LucideIcons.calendarDays, title: context.t('لا توجد أحداث'), text: context.t('أضف مواعيد الجمعيات العمومية ونتائج الأعمال؛ وتظهر هنا تلقائياً مواعيد التوزيعات والإجراءات المسجلة.'), action: PrimaryButton(label: context.t('حدث جديد'), icon: LucideIcons.plus, onPressed: () => openForm(context, const CalendarEventFormScreen()))),
            ]);
          }
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
            FigureCard(children: [
              for (final e in list)
                InkWell(
                  onTap: e.text('source') == 'event' ? () => openForm(context, CalendarEventFormScreen(event: e)) : null,
                  child: FigureRow(
                    label: e.text('title'),
                    hint: [context.longDate(parseDay(e.text('date'))), _l(context, 'CALENDAR_KIND_LABELS', e.text('kind')), if (e['symbol'] != null) e.text('symbol'), if (e.flag('held')) context.t('مملوك')].join(' · '),
                    value: e.text('source') == 'event'
                        ? IconButton(
                            tooltip: context.t('حذف'),
                            icon: Icon(LucideIcons.trash2, size: 16, color: p.textMuted),
                            onPressed: () async {
                              if (!await confirmAction(context, title: context.t('حذف الحدث'), message: e.text('title'), confirmLabel: context.t('حذف'))) return;
                              if (context.mounted) await runAction(context, () => repo.deleteCalendarEvent(e.intOr('id')), 'تم الحذف');
                            },
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
            ]),
          ]);
        },
      ),
    );
  }
}

class CalendarEventFormScreen extends StatefulWidget {
  const CalendarEventFormScreen({super.key, this.event});

  final Json? event;

  @override
  State<CalendarEventFormScreen> createState() => _CalendarEventFormScreenState();
}

class _CalendarEventFormScreenState extends State<CalendarEventFormScreen> with FormStateKit {
  late final Json? _e = widget.event;
  late final _title = TextEditingController(text: _e?.text('title') ?? '');
  late final _symbol = TextEditingController(text: _e?.str('symbol') ?? '');
  late final _notes = TextEditingController(text: _e?.str('notes') ?? '');
  late final _url = TextEditingController(text: _e?.str('url') ?? '');
  late String _kind = _e?.text('kind') ?? 'agm';
  late DateTime _date = _e == null ? today() : parseDay(_e.text('date'));

  @override
  void dispose() {
    for (final c in [_title, _symbol, _notes, _url]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t(_e == null ? 'حدث جديد' : 'تعديل الحدث'),
        saveLabel: context.t(_e == null ? 'إضافة' : 'حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (_title.text.trim().isEmpty) 'title': 'هذا الحقل مطلوب'})) return;
          submit(
            () => Repos.of(context).parity.invest.saveCalendarEvent(_e?.intOr('id'), {
              'symbol': _symbol.text.trim().isEmpty ? null : _symbol.text.trim().toUpperCase(),
              'kind': _kind,
              'eventDate': isoDay(_date),
              'title': _title.text.trim(),
              'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
              'url': _url.text.trim().isEmpty ? null : _url.text.trim(),
            }),
            'تم الحفظ',
          );
        },
        children: [
          ChoiceGroup(label: context.t('النوع'), children: [
            for (final k in ['agm', 'egm', 'earnings', 'dividend', 'disclosure', 'other']) ChoicePill(label: _l(context, 'CALENDAR_KIND_LABELS', k), selected: _kind == k, onTap: () => setState(() => (_kind = k, dirty = true))),
          ]),
          FormSection(child: MallyTextField(label: context.t('العنوان'), controller: _title, maxLength: 120, error: err('title'), onChanged: (_) => touch())),
          FormSection(child: PickDate(label: context.t('التاريخ'), value: _date, onChanged: (d) => setState(() => (_date = d, dirty = true)))),
          FormSection(child: MallyTextField(label: context.t('رمز السهم (اختياري)'), controller: _symbol, ltr: true, error: err('symbol'), onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('رابط (اختياري)'), controller: _url, ltr: true, hint: 'https://', error: err('url'), onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLines: 3, maxLength: 1000, onChanged: (_) => touch())),
        ],
      );
}
