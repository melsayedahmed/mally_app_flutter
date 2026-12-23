import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/navigation.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/insights/insights_repository.dart';
import '../../data/recurring/recurring_repository.dart';
import '../../data/transactions/transaction_models.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../../ui/widgets/surfaces.dart';
import '../planning/budget_screen.dart' show plainAmount;
import '../planning/common.dart';
import '../recurring/recurring_screens.dart';
import '../transactions/widgets/details_sheet.dart';
import '../wealth/kit.dart';
import '../wealth/net_worth_screen.dart';
import 'insight_texts.dart';

/// Opens what an alert or a recommendation points at: the expense itself, or the page that owns it.
Future<void> openInsightLink(BuildContext context, String? url) async {
  if (url == null) return;
  final uri = Uri.parse(url);
  final id = int.tryParse(uri.queryParameters['id'] ?? '');
  if (uri.path == '/expenses' && id != null) return showTxDetails(context, Repos.of(context).transactions.fetchRecord(TxKind.expense, id));
  if (uri.path == '/insights/forecast') return pushPage(context, const ForecastScreen());
  if (uri.path == '/wallets' || uri.path == '/expenses') Navigator.of(context).popUntil((r) => r.isFirst);
  if (context.mounted) await openLink(context, uri.path == '/wallets' ? '/wallets' : url);
}

Color _toneColor(MallyPalette p, String tone) => switch (tone) { 'good' => p.income, 'warning' || 'critical' => p.expense, _ => p.brandText };

/// «التحليل» (from «المزيد»): the week or month at a glance, the cash-flow forecast and the financial health on one
/// page, a tab each ([tab]: 'summary', 'forecast' or 'health' — the website's /insights, /insights/forecast and
/// /insights/health open on theirs). Each tab is the page it was; the alerts stay one tap away in the bar.
class AnalysisScreen extends StatefulWidget {
  const AnalysisScreen({super.key, this.tab = 'summary'});

  final String tab;

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  late String _tab = widget.tab;

  @override
  Widget build(BuildContext context) {
    return PlanningScaffold(
      title: context.t('التحليل'),
      actions: [IconButton(tooltip: context.t('التنبيهات'), icon: const Icon(LucideIcons.bellRing), onPressed: () => pushPage(context, const AlertsScreen()))],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Segmented<String>(
            options: [('summary', context.t('الملخص')), ('forecast', context.t('التوقع')), ('health', context.t('الصحة المالية'))],
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
        ),
      ),
      body: EmbeddedPage(
        child: switch (_tab) {
          'forecast' => const ForecastScreen(key: ValueKey('forecast')),
          'health' => const HealthScreen(key: ValueKey('health')),
          _ => const InsightsScreen(key: ValueKey('summary')),
        },
      ),
    );
  }
}

/// «الذكاء المالي»: the week or the month at a glance — what changed and why —
/// and the way to the analyses built on your own records.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  String _period = 'month';

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    final p = context.palette;
    Widget entry(IconData icon, String label, String hint, Widget page) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GlassSurface(
            child: ListTile(
              leading: IconTile(icon: icon, background: p.brandSoft, foreground: p.brandText, size: 36, iconSize: 17),
              title: Text(context.t(label), style: TextStyle(fontWeight: FontWeight.w700, color: p.textStrong)),
              subtitle: Text(context.t(hint), style: TextStyle(fontSize: 12, color: p.textMuted)),
              trailing: DirectionalIcon(LucideIcons.chevronRight, color: p.textFaint),
              onTap: () => pushPage(context, page),
            ),
          ),
        );
    return PlanningScaffold(
      title: context.t('الذكاء المالي'),
      actions: [IconButton(tooltip: context.t('التنبيهات'), icon: const Icon(LucideIcons.bellRing), onPressed: () => pushPage(context, const AlertsScreen()))],
      body: ServerView<PeriodSummary>(
        reloadKey: _period,
        load: () => repos.insights.summary(_period),
        builder: (context, s, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
          Segmented<String>(options: [('week', context.t('هذا الأسبوع')), ('month', context.t('هذا الشهر'))], value: _period, onChanged: (v) => setState(() => _period = v)),
          const SizedBox(height: 12),
          HeroSurface(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('من {0} إلى {1} مقارنة بـ {2} – {3}', [context.shortDate(s.from), context.shortDate(s.to), context.shortDate(s.previousFrom), context.shortDate(s.previousTo)]), style: TextStyle(fontSize: 12, color: p.textMuted)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _Figure(label: context.t('الدخل'), amount: s.income, change: s.incomeChangePercent)),
                Expanded(child: _Figure(label: context.t('المصروفات'), amount: s.expenses, change: s.expensesChangePercent, invert: true)),
              ]),
              const SizedBox(height: 10),
              Row(children: [Text(context.t('الصافي'), style: TextStyle(color: p.textMuted)), const Spacer(), SignedMoney(s.net, signed: true, style: const TextStyle(fontWeight: FontWeight.w800))]),
            ]),
          ),
          if (s.highlights.isNotEmpty) ...[
            PageHeading(context.t('أبرز ما تغير')),
            FigureCard(children: [
              for (final h in s.highlights)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(padding: const EdgeInsets.only(top: 5), child: Container(width: 8, height: 8, decoration: BoxDecoration(color: _toneColor(p, h.tone), shape: BoxShape.circle))),
                    const SizedBox(width: 10),
                    Expanded(child: Text(highlightText(context, h), style: TextStyle(fontSize: 13, height: 1.5, color: p.text))),
                  ]),
                ),
            ]),
          ],
          if (s.drivers.isNotEmpty) ...[
            PageHeading(context.t('لماذا تغير الإنفاق')),
            FigureCard(children: [for (final d in s.drivers) _DriverRow(d: d)]),
          ],
          PageHeading(context.t('التحليلات')),
          // As a tab of «التحليل», the health and the forecast are the tabs beside it.
          if (!EmbeddedPage.of(context)) ...[
            entry(LucideIcons.heartPulse, 'الصحة المالية', 'مؤشر من 6 عوامل بطريقة حساب واضحة', const HealthScreen()),
            entry(LucideIcons.chartLine, 'توقع التدفق النقدي', 'رصيد محافظك بعد 7 و30 و90 يوماً', const ForecastScreen()),
          ],
          entry(LucideIcons.chartPie, 'تحليل الإنفاق', 'حسب التصنيف ومقارنة الفترات والاتجاهات', SpendingScreen(initialYear: DateTime.now().year, initialMonth: DateTime.now().month)),
          entry(LucideIcons.lightbulb, 'التوصيات', 'اقتراحات من أرقامك مع أثرها', const RecommendationsScreen()),
          entry(LucideIcons.scanSearch, 'العمليات غير المعتادة', 'مصروفات غير معتادة وتكرار محتمل', const AnomaliesScreen()),
          entry(LucideIcons.repeat, 'اقتراحات التكرار', 'عمليات تتكرر ولم تُسجل كمعاملات متكررة', const RecurringSuggestionsScreen()),
          entry(LucideIcons.scale, 'صافي الثروة', 'الأصول والالتزامات وتطورها', const NetWorthScreen()),
          FootNote(context.t('كل التحليلات محسوبة على الخادم من بياناتك المسجلة فقط، بنفس أرقام لوحة التحكم والتقارير. لا تُسجل أي عملية مالية تلقائياً.')),
        ]),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.amount, required this.change, this.invert = false});

  final String label;
  final Money amount;
  final String? change;
  final bool invert;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
        FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: SignedMoney(amount, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
        PercentText(change, invert: invert, style: const TextStyle(fontSize: 12)),
      ]);
}

class _DriverRow extends StatelessWidget {
  const _DriverRow({required this.d});

  final SummaryCategory d;

  @override
  Widget build(BuildContext context) {
    final parts = [
      if (!d.countEffect.isZero) context.t('عدد العمليات {0} ← {1}: {2}', [d.previousCount, d.count, moneyLabel(context, d.countEffect, signed: true)]),
      if (!d.sizeEffect.isZero) context.t('متوسط العملية: {0}', [moneyLabel(context, d.sizeEffect, signed: true)]),
    ];
    return FigureRow(label: d.name, hint: parts.join(' · '), value: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [SignedMoney(d.change, signed: true), PercentText(d.changePercent, invert: true, style: const TextStyle(fontSize: 11.5))]));
  }
}

// ---------------------------------------------------------------- spending

/// «تحليل الإنفاق»: a month by category against the month before (its same days while the month runs),
/// the average and last year; trends, the busiest weekday, and what repeats.
class SpendingScreen extends StatefulWidget {
  const SpendingScreen({super.key, required this.initialYear, required this.initialMonth});

  final int initialYear;
  final int initialMonth;

  @override
  State<SpendingScreen> createState() => _SpendingScreenState();
}

class _SpendingScreenState extends State<SpendingScreen> {
  late int _y = widget.initialYear;
  late int _m = widget.initialMonth;

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    final now = DateTime.now();
    return PlanningScaffold(
      title: context.t('تحليل الإنفاق'),
      body: ServerView<SpendingAnalysis>(
        reloadKey: '$_y-$_m',
        load: () => repos.insights.spending(_y, _m),
        builder: (context, a, _) => _SpendingBody(
          a: a,
          stepper: PeriodStepper(
            label: context.monthLabel(_y, _m),
            canNext: _y < now.year || (_y == now.year && _m < now.month),
            onStep: (d) => setState(() {
              final i = _y * 12 + (_m - 1) + d;
              _y = i ~/ 12;
              _m = i % 12 + 1;
            }),
          ),
        ),
      ),
    );
  }
}

class _SpendingBody extends StatelessWidget {
  const _SpendingBody({required this.a, required this.stepper});

  final SpendingAnalysis a;
  final Widget stepper;

  static const _weekdays = ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final maxDay = a.weekdays.fold(Money.zero, (m, v) => v > m ? v : m);
    final byId = {for (final c in a.categories) c.id: c};
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
      stepper,
      const SizedBox(height: 12),
      StatGrid(children: [
        StatTile(label: context.t('إجمالي الإنفاق'), hint: context.t('{0} عملية', [a.count]), child: SignedMoney(a.total)),
        StatTile(
          label: context.t(a.partial ? 'مقابل نفس الأيام من {0}' : 'مقابل {0}', [a.previousLabel]),
          hint: moneyLabel(context, a.partial ? a.previousSameDays : a.previousTotal),
          child: Row(mainAxisSize: MainAxisSize.min, children: [SignedMoney(a.changeVsPrevious, signed: true), const SizedBox(width: 4), PercentText(a.changeVsPreviousPercent, invert: true, style: const TextStyle(fontSize: 12))]),
        ),
        if (a.averageTotal != null && !a.partial) StatTile(label: context.t('مقابل متوسط {0} شهور', [a.averageMonths]), hint: moneyLabel(context, a.averageTotal!), child: PercentText(a.changeVsAveragePercent, invert: true)),
        if (a.lastYearTotal != null && !a.partial) StatTile(label: context.t('مقابل نفس الشهر العام الماضي'), hint: moneyLabel(context, a.lastYearTotal!), child: PercentText(a.changeVsLastYearPercent, invert: true)),
        if (a.pace != null) StatTile(label: context.t('بنفس الوتيرة حتى آخر الشهر'), hint: context.t('تقدير: يوم {0} من {1}', [a.daysElapsed, a.daysInMonth]), child: SignedMoney(a.pace!)),
      ]),
      if (a.history.length >= 2) ...[
        PageHeading(context.t('اتجاه الإنفاق الشهري')),
        GlassSurfaceBox(child: LineChart(points: [for (var i = 0; i < a.history.length; i++) (x: DateTime(a.year, a.month - (a.history.length - 1 - i)), y: a.history[i].total)], format: (v) => moneyLabel(context, v), dateLabel: (d) => context.monthLabel(d.year, d.month))),
        if (a.trend != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t(switch (a.trend) { 'rising' => 'الاتجاه: إنفاقك يزيد شهراً بعد شهر', 'falling' => 'الاتجاه: إنفاقك يقل شهراً بعد شهر', _ => 'الاتجاه: إنفاقك مستقر' }), style: TextStyle(fontSize: 12.5, color: p.textMuted))),
      ],
      if (a.increases.isNotEmpty || a.decreases.isNotEmpty) ...[
        PageHeading(context.t('أكثر ما تغير')),
        FigureCard(children: [
          for (final id in [...a.increases, ...a.decreases])
            if (byId[id] case final c?)
              FigureRow(
                label: c.name,
                hint: c.drivers == null ? null : context.t('عدد العمليات: {0} · متوسط العملية: {1}', [moneyLabel(context, c.drivers!.count, signed: true), moneyLabel(context, c.drivers!.size, signed: true)]),
                value: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [SignedMoney(c.changeVsPrevious, signed: true), PercentText(c.changeVsPreviousPercent, invert: true, style: const TextStyle(fontSize: 11.5))]),
              ),
        ]),
      ],
      PageHeading(context.t('حسب التصنيف')),
      if (a.categories.isEmpty) Text(context.t('لا توجد مصروفات في هذا الشهر'), style: TextStyle(color: p.textMuted)),
      for (final c in a.categories)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GlassSurface(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: c.color == null ? p.brandText : Color(c.color!), shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Expanded(child: Text(c.name, style: TextStyle(fontWeight: FontWeight.w700, color: p.textStrong))),
                SignedMoney(c.current, style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 6),
              UsageBar(fraction: c.current.shareOf(a.total).clamp(0, 1), color: c.color == null ? p.brandText : Color(c.color!), semanticLabel: '${c.name} ${percentText(c.sharePercent)}'),
              const SizedBox(height: 6),
              Wrap(spacing: 10, runSpacing: 2, children: [
                Text('${percentText(c.sharePercent)} ${context.t('من الإجمالي')}', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                Row(mainAxisSize: MainAxisSize.min, children: [Text('${context.t('عن السابق')} ', style: TextStyle(fontSize: 11.5, color: p.textMuted)), PercentText(c.changeVsPreviousPercent, invert: true, style: const TextStyle(fontSize: 11.5))]),
                if (c.average != null) Text(context.t('المتوسط {0}', [moneyLabel(context, c.average!)]), style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                if (c.trend != null) ToneBadge(label: context.t(switch (c.trend) { 'rising' => 'يزيد', 'falling' => 'يقل', _ => 'مستقر' }), tone: c.trend == 'rising' ? Tone.warn : c.trend == 'falling' ? Tone.good : Tone.neutral),
              ]),
              // Its spending by subcategory (share of the category), and what is left without one.
              if (c.subcategories.isNotEmpty) ...[
                const SizedBox(height: 8),
                for (final s in c.subcategories)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 18, top: 2),
                    child: Row(children: [
                      Expanded(child: Text(s.name, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text))),
                      Text('${percentText(s.sharePercent)}  ', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                      SignedMoney(s.amount, style: const TextStyle(fontSize: 12.5)),
                    ]),
                  ),
                if ((c.current - c.subcategories.fold(Money.zero, (a, s) => a + s.amount)).isPositive)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 18, top: 2),
                    child: Row(children: [
                      Expanded(child: Text(context.t('بدون تصنيف فرعي'), style: TextStyle(fontSize: 12.5, color: p.textMuted))),
                      SignedMoney(c.current - c.subcategories.fold(Money.zero, (a, s) => a + s.amount), style: const TextStyle(fontSize: 12.5)),
                    ]),
                  ),
              ],
            ]),
          ),
        ),
      if (a.busiestWeekday != null) ...[
        PageHeading(context.t('عاداتك في الإنفاق')),
        GlassSurfaceBox(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < 7; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  SizedBox(width: 72, child: Text(context.t(_weekdays[i]), style: TextStyle(fontSize: 12, fontWeight: i == a.busiestWeekday ? FontWeight.w800 : FontWeight.w500, color: p.text))),
                  Expanded(child: UsageBar(fraction: a.weekdays[i].shareOf(maxDay).clamp(0, 1), color: i == a.busiestWeekday ? p.warning : p.brandText, semanticLabel: '${context.t(_weekdays[i])} ${moneyLabel(context, a.weekdays[i])}')),
                  const SizedBox(width: 8),
                  SizedBox(width: 92, child: Text(moneyLabel(context, a.weekdays[i]), textAlign: TextAlign.end, style: TextStyle(fontSize: 11.5, color: p.textMuted))),
                ]),
              ),
            if (a.firstTenDaysPercent != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t('في المتوسط {0}% من إنفاقك الشهري يحدث في أول 10 أيام.', [a.firstTenDaysPercent!]), style: TextStyle(fontSize: 12.5, color: p.textMuted))),
          ]),
        ),
        Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('متوسط إنفاق كل يوم في آخر 12 أسبوعاً (بدون المدفوعات المجدولة).'), style: TextStyle(fontSize: 11.5, color: p.textFaint))),
      ],
      if (a.recurring.isNotEmpty) ...[
        PageHeading(context.t('مصروفات تتكرر'), action: TextButton(onPressed: () => pushPage(context, const RecurringSuggestionsScreen()), child: Text(context.t('الكل')))),
        FigureCard(children: [for (final r in a.recurring.take(4)) FigureRow(label: r.name, hint: context.t(frequencyLabels[r.frequency] ?? r.frequency), value: SignedMoney(r.amount))]),
      ],
    ]);
  }
}

// ---------------------------------------------------------------- forecast

class ForecastScreen extends StatefulWidget {
  const ForecastScreen({super.key});

  @override
  State<ForecastScreen> createState() => _ForecastScreenState();
}

class _ForecastScreenState extends State<ForecastScreen> {
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('توقع التدفق النقدي'),
      body: ServerView<CashFlowForecast>(
        load: repos.insights.forecast,
        builder: (context, f, _) {
          final p = context.palette;
          final h = f.horizons.firstWhere((x) => x.days == _days);
          final points = [for (final d in f.days.take(_days + 1)) (x: d.date, y: d.balance)];
          final items = [for (final i in f.items) if (!i.date.isAfter(h.date)) i];
          final shortIndex = f.shortfall == null ? -1 : points.indexWhere((x) => !x.x.isBefore(f.shortfall!.date));
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            Segmented<int>(options: [(7, context.t('7 أيام')), (30, context.t('30 يوماً')), (90, context.t('90 يوماً'))], value: _days, onChanged: (v) => setState(() => _days = v)),
            const SizedBox(height: 12),
            if (f.shortfall != null && !f.shortfall!.date.isAfter(h.date))
              Padding(padding: const EdgeInsets.only(bottom: 12), child: Notice(text: context.t('قد ينخفض رصيدك تحت الصفر يوم {0} ({1}).', [context.longDate(f.shortfall!.date), moneyLabel(context, f.shortfall!.balance)]), tone: Tone.bad, icon: LucideIcons.triangleAlert)),
            HeroSurface(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t('الرصيد المتوقع يوم {0}', [context.longDate(h.date)]), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
                SignedMoney(h.balance, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: h.balance.isNegative ? p.expense : p.textStrong)),
                const SizedBox(height: 6),
                Row(children: [
                  Text(context.t('موثوقية التوقع'), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
                  const SizedBox(width: 8),
                  ToneBadge(label: '${h.confidence}% · ${context.t(switch (h.level) { 'high' => 'عالية', 'medium' => 'متوسطة', _ => 'منخفضة' })}', tone: h.level == 'high' ? Tone.good : h.level == 'medium' ? Tone.warn : Tone.bad),
                ]),
              ]),
            ),
            const SizedBox(height: 12),
            StatGrid(children: [
              StatTile(label: context.t('رصيد اليوم'), child: SignedMoney(f.startBalance)),
              StatTile(label: context.t('دخل مجدول'), child: SignedMoney(h.scheduledIn)),
              StatTile(label: context.t('مدفوعات مجدولة'), child: SignedMoney(h.scheduledOut)),
              StatTile(label: context.t('إنفاق متوقع غير مجدول'), hint: context.t('{0} يومياً', [moneyLabel(context, f.dailyVariable)]), child: SignedMoney(h.variableOut)),
              StatTile(label: context.t('أقل رصيد في الفترة'), hint: context.longDate(h.lowestDate), child: SignedMoney(h.lowestBalance)),
            ]),
            PageHeading(context.t('الرصيد يوماً بيوم')),
            GlassSurfaceBox(child: LineChart(points: points, markers: {if (shortIndex >= 0) shortIndex}, format: (v) => moneyLabel(context, v, currency: f.currency), dateLabel: context.longDate, semanticsLabel: context.t('الرصيد يوماً بيوم'))),
            if (f.wallets.isNotEmpty) ...[
              PageHeading(context.t('المحافظ')),
              FigureCard(children: [for (final w in f.wallets) FigureRow(label: w.name, hint: context.t('اليوم {0}', [moneyLabel(context, w.balance)]), value: SignedMoney(w.at[_days] ?? w.balance))]),
              Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('الإنفاق غير المجدول موزع على المحافظ بنسبة ما صُرف منها سابقاً.'), style: TextStyle(fontSize: 11.5, color: p.textFaint))),
            ],
            PageHeading(context.t('المواعيد المحسوبة')),
            if (items.isEmpty) Text(context.t('لا توجد مواعيد مجدولة في هذه الفترة'), style: TextStyle(color: p.textMuted)),
            if (items.isNotEmpty)
              FigureCard(children: [
                for (final i in items.take(30))
                  FigureRow(
                    label: i.name.isEmpty ? context.t(forecastSourceLabels[i.source] ?? i.source) : i.name,
                    hint: '${context.t(forecastSourceLabels[i.source] ?? i.source)} · ${context.longDate(i.date)}${i.overdue ? ' · ${context.t('متأخر')}' : ''}',
                    value: SignedMoney(i.flow == 'in' ? i.amount : -i.amount, signed: true),
                  ),
                if (items.length > 30) FigureRow(label: context.t('و{0} موعداً آخر', [items.length - 30]), value: const SizedBox()),
              ]),
            PageHeading(context.t('الافتراضات')),
            FigureCard(children: [
              for (final a in f.assumptions)
                Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9), child: Text('• ${assumptionText(context, a, f.currency)}', style: TextStyle(fontSize: 12.5, height: 1.5, color: p.text))),
            ]),
            PageHeading(context.t('كيف تُحسب الموثوقية')),
            FigureCard(children: [
              for (final x in h.factors)
                FigureRow(
                  label: context.t(switch (x.key) { 'history' => 'طول السجل', 'volatility' => 'ثبات الإنفاق', 'known_share' => 'نسبة المدفوعات المعروفة', 'unknown_amounts' => 'مواعيد بدون مبلغ', _ => 'بُعد الفترة' }),
                  hint: x.value.isEmpty ? null : x.value,
                  value: Text('× ${x.multiplier}', textDirection: TextDirection.ltr),
                ),
            ]),
            FootNote(context.t('الموثوقية = 100 × طول السجل (حتى 90 يوماً) × ثبات الإنفاق الأسبوعي × نسبة المدفوعات المعروفة × مواعيد بدون مبلغ × بُعد الفترة. توقع وليس وعداً.')),
          ]);
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- health

class HealthScreen extends StatelessWidget {
  const HealthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('الصحة المالية'),
      body: ServerView<HealthScore>(
        load: repos.insights.health,
        builder: (context, h, _) {
          final p = context.palette;
          final color = h.score == null ? p.textFaint : h.score! >= 65 ? p.income : h.score! >= 45 ? p.warning : p.expense;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            HeroSurface(
              child: Row(children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: Stack(alignment: Alignment.center, children: [
                    SizedBox.expand(child: CircularProgressIndicator(value: (h.score ?? 0) / 100, strokeWidth: 8, color: color, backgroundColor: p.neutralSoft)),
                    Text(h.score == null ? '—' : '${h.score}', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: p.textStrong)),
                  ]),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(context.t('مؤشر الصحة المالية'), style: TextStyle(fontSize: 13, color: p.textMuted)),
                    Text(h.grade == null ? context.t('لا تكفي البيانات') : context.t(healthGradeLabels[h.grade]!), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
                    Text(context.t('العوامل المحسوبة: {0} من 100 من الأوزان', [h.coveredWeight]), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
                  ]),
                ),
              ]),
            ),
            if (h.score == null) ...[const SizedBox(height: 12), Notice(text: context.t('لا يُعرض مؤشر إلا إذا توفرت بيانات لنصف الأوزان على الأقل — لا نخترع رقماً. سجّل دخلك ومصروفاتك لعدة أشهر.'), tone: Tone.warn)],
            PageHeading(context.t('العوامل')),
            for (final f in h.factors)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassSurface(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: Text(context.t(healthFactorLabels[f.key]!), style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong))),
                      Text(context.t('الوزن {0}', [f.weight]), style: TextStyle(fontSize: 11.5, color: p.textFaint)),
                      const SizedBox(width: 10),
                      Text(f.score == null ? '—' : '${f.score}/100', style: TextStyle(fontWeight: FontWeight.w900, color: p.textStrong)),
                    ]),
                    const SizedBox(height: 6),
                    UsageBar(fraction: (f.score ?? 0) / 100, color: f.score == null ? p.textFaint : f.score! >= 65 ? p.income : f.score! >= 45 ? p.warning : p.expense, semanticLabel: '${context.t(healthFactorLabels[f.key]!)} ${f.score ?? '—'}'),
                    const SizedBox(height: 6),
                    if (f.missing != null)
                      Text(context.t('غير محسوب: {0}', [context.t(healthMissingLabels[f.missing] ?? f.missing!)]), style: TextStyle(fontSize: 12, color: p.warning))
                    else
                      Text(context.t('القيمة: {0}', [healthValueText(context, f)]), style: TextStyle(fontSize: 12.5, color: p.text)),
                    for (final e in f.inputs.entries)
                      if (e.value != null) Text('${context.t(_inputLabels[e.key] ?? e.key)}: ${e.value is String && paramMoney(f.inputs, e.key) != null && _moneyInputs.contains(e.key) ? moneyLabel(context, paramMoney(f.inputs, e.key)!) : e.value}', style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                    const SizedBox(height: 4),
                    Text(context.t(healthFactorRules[f.key]!), style: TextStyle(fontSize: 11, height: 1.5, color: p.textFaint)),
                  ]),
                ),
              ),
            FootNote(context.t('المؤشر = Σ (درجة العامل × وزنه) ÷ مجموع أوزان العوامل المحسوبة. كل الأرقام من بياناتك المسجلة.')),
          ]);
        },
      ),
    );
  }
}

const _moneyInputs = {'income', 'expenses', 'obligations30', 'monthlyIncome', 'liquidity', 'monthlyExpenses', 'totalAssets', 'totalLiabilities', 'averageIncome'};
const _inputLabels = {
  'income': 'الدخل',
  'expenses': 'المصروفات',
  'months': 'الشهور',
  'obligations30': 'مدفوعات 30 يوماً',
  'monthlyIncome': 'متوسط الدخل الشهري',
  'liquidity': 'السيولة المتاحة',
  'monthlyExpenses': 'متوسط المصروفات الشهرية',
  'totalAssets': 'إجمالي الأصول',
  'totalLiabilities': 'إجمالي الالتزامات',
  'monthsWithIncome': 'شهور بها دخل',
  'deficitMonths': 'شهور بعجز',
  'averageIncome': 'متوسط الدخل',
};

// ---------------------------------------------------------------- alerts, anomalies, recommendations, recurring

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('التنبيهات الذكية'),
      body: ServerView<SmartAlerts>(
        load: repos.insights.alerts,
        builder: (context, s, _) {
          final p = context.palette;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            OutlinedButton.icon(onPressed: () => openForm(context, AlertSettingsScreen(settings: s.settings)), icon: const Icon(LucideIcons.slidersHorizontal, size: 18), label: Text(context.t('تخصيص التنبيهات'))),
            const SizedBox(height: 12),
            if (s.alerts.isEmpty) EmptyCard(icon: LucideIcons.bellOff, title: context.t('لا توجد تنبيهات الآن'), text: context.t('كل شيء ضمن الحدود التي حددتها.')),
            for (final a in s.alerts) ...[
              GlassSurface(
                child: InkWell(
                  onTap: () => openInsightLink(context, a.actionUrl),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(a.severity == 'info' ? LucideIcons.info : LucideIcons.triangleAlert, size: 18, color: a.severity == 'critical' ? p.expense : a.severity == 'warning' ? p.warning : p.brandText),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(alertText(context, a).$1, style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong)),
                          const SizedBox(height: 2),
                          Text(alertText(context, a).$2, style: TextStyle(fontSize: 12.5, height: 1.5, color: p.text)),
                        ]),
                      ),
                      if (a.dismissible) IconButton(visualDensity: VisualDensity.compact, tooltip: context.t('إخفاء'), icon: Icon(LucideIcons.x, size: 16, color: p.textMuted), onPressed: () => runAction(context, () => repos.insights.dismiss(a.key), 'تم الإخفاء')),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (s.dismissed > 0) Text(context.t('تنبيهات أخفيتها: {0}', [s.dismissed]), style: TextStyle(fontSize: 12, color: p.textFaint)),
            FootNote(context.t('تصلك هذه التنبيهات كإشعارات مرة واحدة لكل حدث (حسب تفضيلات الإشعارات «مالية»)، والتذكيرات بالمواعيد والأقساط والشهادات كما هي.')),
          ]);
        },
      ),
    );
  }
}

class AlertSettingsScreen extends StatefulWidget {
  const AlertSettingsScreen({super.key, required this.settings});

  final AlertSettings settings;

  @override
  State<AlertSettingsScreen> createState() => _AlertSettingsScreenState();
}

class _AlertSettingsScreenState extends State<AlertSettingsScreen> with FormStateKit {
  late final s = widget.settings;
  late bool _low = s.lowBalanceEnabled;
  // No limit of ours: empty until the user writes their own (the server keeps 0 then, and the alert off).
  late final _threshold = TextEditingController(text: s.lowBalanceThreshold.isZero ? '' : plainAmount(s.lowBalanceThreshold));
  late bool _spike = s.spendingChangeEnabled;
  late int _percent = s.spendingChangePercent;
  late bool _anomalies = s.anomaliesEnabled;
  late bool _forecast = s.forecastEnabled;
  late bool _budget = s.budgetEnabled;
  late bool _due = s.dueEnabled;
  late int _dueDays = s.dueDays;
  late bool _certificates = s.certificatesEnabled;
  late final _min = TextEditingController(text: plainAmount(s.minAmount));

  @override
  void dispose() {
    _threshold.dispose();
    _min.dispose();
    super.dispose();
  }

  Widget _toggle(IconData icon, String title, String subtitle, bool v, ValueChanged<bool> on) => ToggleRow(icon: icon, title: context.t(title), subtitle: context.t(subtitle), value: v, onChanged: (x) => setState(() {
        on(x);
        dirty = true;
      }));

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('تخصيص التنبيهات'),
        saveLabel: context.t('حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (_low && !amountOk(_threshold.text)) 'lowBalanceThreshold': 'اكتب الحد اللي تحب يوصلك تنبيه لما الرصيد يقل عنه', if (!amountOk(_min.text, allowZero: true)) 'minAmount': 'أدخل مبلغاً صحيحاً'})) return;
          submit(
            () => Repos.of(context).insights.saveAlertSettings({
              'lowBalanceEnabled': _low,
              if (amountOk(_threshold.text)) 'lowBalanceThreshold': _threshold.text.trim(),
              'spendingChangeEnabled': _spike,
              'spendingChangePercent': _percent,
              'anomaliesEnabled': _anomalies,
              'forecastEnabled': _forecast,
              'budgetEnabled': _budget,
              'dueEnabled': _due,
              'dueDays': _dueDays,
              'certificatesEnabled': _certificates,
              'minAmount': _min.text.trim(),
            }),
            'تم حفظ الإعدادات',
          );
        },
        children: [
          GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(children: [
              _toggle(LucideIcons.walletMinimal, 'انخفاض الرصيد', 'محفظة رصيدها أقل من الحد اللي تحدده', _low, (v) => _low = v),
              _toggle(LucideIcons.chartLine, 'توقع نقص السيولة', 'رصيد متوقع تحت الصفر خلال 30 يوماً', _forecast, (v) => _forecast = v),
              _toggle(LucideIcons.trendingUp, 'تغير الإنفاق', 'تصنيف أعلى من معتاده هذا الشهر', _spike, (v) => _spike = v),
              _toggle(LucideIcons.scanSearch, 'العمليات غير المعتادة', 'مصروف غير معتاد أو تكرار محتمل', _anomalies, (v) => _anomalies = v),
              _toggle(LucideIcons.piggyBank, 'الميزانية', 'تجاوز الميزانية أو الاقتراب من حدها', _budget, (v) => _budget = v),
              _toggle(LucideIcons.calendarClock, 'المدفوعات والأقساط', 'ما يستحق قريباً أو تأخر', _due, (v) => _due = v),
              _toggle(LucideIcons.landmark, 'الشهادات', 'العوائد والاستحقاق', _certificates, (v) => _certificates = v),
            ]),
          ),
          if (_low) FormSection(child: MoneyField(label: context.t('نبّهني لما رصيد محفظة يقل عن'), controller: _threshold, error: err('lowBalanceThreshold'), onChanged: (_) => touch())),
          if (_spike)
            FormSection(
              child: ChoiceGroup(label: context.t('نسبة تغير الإنفاق'), children: [
                for (final v in const [20, 30, 50, 100]) ChoicePill(label: '$v%', selected: _percent == v, onTap: () => setState(() => _percent = v)),
              ]),
            ),
          if (_due)
            FormSection(
              child: ChoiceGroup(label: context.t('قبل الموعد بـ'), children: [
                for (final v in const [1, 3, 7, 14]) ChoicePill(label: context.t('{0} يوم', [v]), selected: _dueDays == v, onTap: () => setState(() => _dueDays = v)),
              ]),
            ),
          FormSection(child: MoneyField(label: context.t('تجاهل ما يقل عن (للعمليات غير المعتادة وتغير الإنفاق)'), controller: _min, error: err('minAmount'), onChanged: (_) => touch())),
        ],
      );
}

class AnomaliesScreen extends StatelessWidget {
  const AnomaliesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('العمليات غير المعتادة'),
      body: ServerView<List<Anomaly>>(
        load: repos.insights.anomalies,
        builder: (context, list, _) {
          final p = context.palette;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            if (list.isEmpty) EmptyCard(icon: LucideIcons.shieldCheck, title: context.t('لا شيء غير معتاد'), text: context.t('لم نجد في آخر 30 يوماً مصروفاً غير معتاد أو تكراراً محتملاً.')),
            for (final a in list) ...[
              GlassSurface(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text(anomalyTitle(context, a.kind), style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong))),
                    SignedMoney(a.amount, style: const TextStyle(fontWeight: FontWeight.w800)),
                  ]),
                  Text([context.longDate(a.date), ?a.categoryName, ?a.walletName].join(' · '), style: TextStyle(fontSize: 12, color: p.textMuted)),
                  const SizedBox(height: 6),
                  Text(anomalyReason(context, a), style: TextStyle(fontSize: 12.5, height: 1.5, color: p.text)),
                  const SizedBox(height: 6),
                  Row(children: [
                    if (a.kind != 'category_spike') TextButton(onPressed: () => openInsightLink(context, '/expenses?id=${a.transactionIds.last}'), child: Text(context.t('عرض العملية'))),
                    const Spacer(),
                    TextButton(onPressed: () => runAction(context, () => repos.insights.dismiss(a.key), 'لن يظهر مرة أخرى'), child: Text(context.t('طبيعي — تجاهل'))),
                  ]),
                ]),
              ),
              const SizedBox(height: 8),
            ],
            FootNote(context.t('يُقارن كل مصروف بوسيط مصروفات تصنيفه السابقة (5 على الأقل)، ولا تُحسب المدفوعات المجدولة. «تجاهل» يخفي التنبيه فلا يتكرر.')),
          ]);
        },
      ),
    );
  }
}

class RecommendationsScreen extends StatelessWidget {
  const RecommendationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('التوصيات'),
      body: ServerView<({List<Recommendation> list, HealthScore health})>(
        load: repos.insights.recommendations,
        builder: (context, r, _) {
          final p = context.palette;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            if (r.list.isEmpty) EmptyCard(icon: LucideIcons.thumbsUp, title: context.t('لا توجد توصيات الآن'), text: context.t('أرقامك ضمن الحدود: ميزانياتك وسيولتك ومعدل ادخارك.')),
            for (final x in r.list) ...[
              GlassSurface(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text(recommendationText(context, x).$1, style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong))),
                    ToneBadge(label: context.t(switch (x.priority) { 'high' => 'مهم', 'medium' => 'متوسط', _ => 'اقتراح' }), tone: x.priority == 'high' ? Tone.bad : x.priority == 'medium' ? Tone.warn : Tone.neutral),
                  ]),
                  const SizedBox(height: 6),
                  Text(recommendationText(context, x).$2, style: TextStyle(fontSize: 12.5, height: 1.55, color: p.text)),
                  if (x.monthly != null) ...[
                    const SizedBox(height: 6),
                    Text(context.t('الأثر: {0} شهرياً — {1} في السنة', [moneyLabel(context, x.monthly!), moneyLabel(context, x.yearly!)]), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.income)),
                  ],
                  Row(children: [
                    if (x.actionUrl != null) TextButton(onPressed: () => x.kind == 'make_recurring' ? pushPage(context, const RecurringSuggestionsScreen()) : openInsightLink(context, x.actionUrl), child: Text(context.t('افتح'))),
                    const Spacer(),
                    TextButton(onPressed: () => runAction(context, () => repos.insights.dismiss(x.key), 'تم الإخفاء'), child: Text(context.t('إخفاء'))),
                  ]),
                ]),
              ),
              const SizedBox(height: 8),
            ],
            FootNote(context.t('التوصيات مبنية على أرقامك الفعلية (الميزانية والإنفاق والسيولة والتوقع) وتخص الميزانية والإنفاق والسيولة فقط. ليست نصيحة استثمارية ولا وعداً بأي عائد.')),
          ]);
        },
      ),
    );
  }
}

/// Repeating transactions without a schedule: each one opens the recurring form filled in — saved only if you save it.
class RecurringSuggestionsScreen extends StatelessWidget {
  const RecurringSuggestionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('اقتراحات التكرار'),
      body: ServerView<List<RecurringCandidate>>(
        load: repos.insights.recurring,
        builder: (context, list, _) {
          final p = context.palette;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            if (list.isEmpty) EmptyCard(icon: LucideIcons.repeat, title: context.t('لا توجد اقتراحات'), text: context.t('نقترح هنا ما تكرر 3 مرات على الأقل بانتظام ولم تسجله معاملة متكررة.')),
            for (final c in list) ...[
              GlassSurface(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text(c.name, style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong))),
                    SignedMoney(c.kind == 'income' ? c.amount : -c.amount, signed: c.kind == 'income', style: const TextStyle(fontWeight: FontWeight.w800)),
                  ]),
                  Text(
                    context.t('{0} · تكرر {1} مرات منذ {2} · {3}{4}', [context.t(frequencyLabels[c.frequency] ?? c.frequency), c.occurrences, context.longDate(c.firstDate), c.walletName, c.amountVaries ? ' · ${context.t('المبلغ يتغير')}' : '']),
                    style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted),
                  ),
                  Text(context.t('المرة القادمة المتوقعة: {0}', [context.longDate(c.nextDate)]), style: TextStyle(fontSize: 12, color: p.textMuted)),
                  Row(children: [
                    TextButton.icon(
                      icon: const Icon(LucideIcons.repeat, size: 16),
                      label: Text(context.t('سجّلها كمعاملة متكررة')),
                      onPressed: () => openForm(
                        context,
                        RecurringFormScreen(
                          prefill: RecurringDraft(
                            kind: c.kind,
                            name: c.name,
                            amount: plainAmount(c.amount),
                            walletId: c.walletId,
                            refId: c.categoryId,
                            frequency: c.frequency == 'biweekly' ? 'weekly' : c.frequency,
                            interval: c.frequency == 'biweekly' ? 2 : 1,
                            startDate: c.nextDate.isBefore(today()) ? today() : c.nextDate,
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    TextButton(onPressed: () => runAction(context, () => repos.insights.dismiss(c.key), 'لن يُقترح مرة أخرى'), child: Text(context.t('تجاهل'))),
                  ]),
                ]),
              ),
              const SizedBox(height: 8),
            ],
            FootNote(context.t('لا تُسجل أي عملية تلقائياً: تفتح نموذج المعاملة المتكررة معبأ، وتراجعه وتحفظه بنفسك (يمكنك جعلها تنتظر تأكيدك في كل مرة).')),
          ]);
        },
      ),
    );
  }
}
