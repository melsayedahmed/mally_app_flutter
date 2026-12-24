import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/navigation.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/period/period.dart';
import '../../core/theme/palette.dart';
import '../../data/reports/reports_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';
import '../planning/budget_screen.dart' show budgetTone;
import '../planning/common.dart';
import '../wealth/liquidity_screen.dart';
import 'annual_chart.dart';
import 'export_screen.dart';
import 'file_sheet.dart';

/// «التقارير» (web reports/monthly, /annual, /financial, /liquidity): the
/// month's report (the same engine as the dashboard: both always agree), the
/// year month by month, the precise financial reports (real consumption,
/// accrual, true cash flow with its reconciliation, savings rate, financing
/// costs), and «صافي السيولة» over this month, two or three.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key, required this.initial, this.tab = 'monthly'});

  final MonthPeriod initial;
  final String tab;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late String _tab = widget.tab;
  late MonthPeriod _period = widget.initial;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final now = MonthPeriod.of(DateTime.now());
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('التقارير'),
      actions: [
        IconButton(
          tooltip: context.t('تصدير البيانات'),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ExportScreen())),
          icon: Icon(LucideIcons.download, color: p.brandText),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Segmented<String>(
            options: [('monthly', context.t('شهري')), ('annual', context.t('سنوي')), ('financial', context.t('مالي دقيق')), ('liquidity', context.t('السيولة'))],
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
        ),
      ),
      body: switch (_tab) {
        'annual' => ServerView<AnnualReport>(
            key: const ValueKey('annual'),
            reloadKey: _period.year,
            load: () => repos.reports.annual(_period.year),
            builder: (context, r, _) => _Annual(r: r, stepper: PeriodStepper(label: '${_period.year}', canNext: _period.year < now.year, onStep: (d) => setState(() => _period = MonthPeriod(_period.year + d, _period.month)))),
          ),
        'financial' => _Financial(period: _period, now: now, onPeriod: (v) => setState(() => _period = v)),
        'liquidity' => const LiquidityView(key: ValueKey('liquidity')),
        _ => ServerView<MonthlyReport>(
            key: const ValueKey('monthly'),
            reloadKey: _period,
            load: () => repos.reports.monthly(_period.year, _period.month),
            builder: (context, r, _) => _Monthly(
              r: r,
              period: _period,
              stepper: PeriodStepper(label: context.monthLabel(_period.year, _period.month), canNext: _period.isBefore(now), onStep: (d) => setState(() => _period = _period.shift(d))),
            ),
          ),
      },
    );
  }
}

// ---------------------------------------------------------------- monthly

class _Monthly extends StatelessWidget {
  const _Monthly({required this.r, required this.period, required this.stepper});

  final MonthlyReport r;
  final MonthPeriod period;
  final Widget stepper;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final repos = Repos.of(context);
    final c = r.currency;
    Widget m(String key, {bool colorNegative = false}) => colorNegative ? SignedMoney(r.m(key), currency: c) : MoneyText(r.m(key), currency: c);
    final top = r.topCategory;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
      children: [
        stepper,
        const SizedBox(height: 10),
        Text(context.t('من {0} إلى {1}', [context.longDate(r.start), context.longDate(r.end)]), style: TextStyle(fontSize: 12, color: p.textMuted)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
            onPressed: () => generateAndOffer(context, () => repos.reports.monthlyCsv(period.year, period.month)),
            icon: const Icon(LucideIcons.fileSpreadsheet, size: 17),
            label: Text(context.t('تصدير CSV / Excel')),
          ),
          _ReviewButton(period: period),
        ]),
        const SizedBox(height: 12),
        StatGrid(children: [
          StatTile(label: context.t('إجمالي الدخل'), child: MoneyText(r.income, currency: c)),
          StatTile(label: context.t('إجمالي المصروفات'), child: MoneyText(r.expenses, currency: c)),
          StatTile(label: context.t('الصافي'), hint: context.t('الدخل − المصروفات'), child: SignedMoney(r.net, currency: c)),
          StatTile(label: context.t('نسبة الادخار'), hint: context.t(r.savingsRatePercent == null ? 'لا يوجد دخل هذا الشهر' : 'الصافي ÷ الدخل'), child: Text(percentText(r.savingsRatePercent))),
        ]),
        PageHeading(context.t('الأموال')),
        FigureCard(subtitle: context.t('القيم الحالية اليوم وليست في نهاية الشهر المحدد — لا تتوفر أرصدة تاريخية'), title: context.t('الأموال'), children: [
          FigureRow(label: context.t('إجمالي أرصدة المحافظ'), hint: context.t('المحافظ والحسابات النشطة — بدون البطاقات الائتمانية'), value: m('totalWalletBalance')),
          if (!r.m('creditCardCredit').isZero) FigureRow(label: context.t('رصيد دائن على البطاقات'), hint: context.t('مبالغ زائدة دفعتها للبطاقات — مستحقة لك'), value: m('creditCardCredit')),
          FigureRow(label: context.t('السيولة المتاحة'), hint: context.t('أرصدة المحافظ − الديون − مديونية البطاقات'), value: m('availableLiquidity', colorNegative: true)),
          FigureRow(label: context.t('قيمة الاستثمارات'), hint: context.t('الذهب + الفضة + الشهادات القائمة + البورصة + سحابات الادخار'), value: m('investmentValue')),
          FigureRow(label: context.t('— الذهب'), hint: context.t('بالقيمة الحالية حيث يوجد سعر، وإلا بسعر الشراء'), value: m('goldValue')),
          if (!r.m('silverValue').isZero) FigureRow(label: context.t('— الفضة'), value: m('silverValue')),
          FigureRow(label: context.t('— الشهادات البنكية'), value: m('certificatesValue')),
          if (!r.m('stocksValue').isZero) FigureRow(label: context.t('— البورصة'), value: m('stocksValue')),
          if (!r.m('cloudsValue').isZero) FigureRow(label: context.t('— سحابات الادخار'), value: m('cloudsValue')),
          if (!r.m('assetsValue').isZero) FigureRow(label: context.t('الأصول والممتلكات'), hint: context.t('حصتك من آخر قيمة تقديرية للأصول المملوكة'), value: m('assetsValue')),
          FigureRow(label: context.t('إجمالي الأصول'), hint: context.t('المحافظ + السلف + الاستثمارات + الأصول'), value: m('totalAssets')),
          if (!r.m('assetInstallments').isZero) FigureRow(label: context.t('أقساط الأصول المتبقية'), hint: context.t('ما تبقى من ثمن الأصول المشتراة بالتقسيط'), value: m('assetInstallments')),
          FigureRow(label: context.t('إجمالي الالتزامات'), hint: context.t(r.m('assetInstallments').isZero ? 'الديون + مديونية البطاقات' : 'الديون + مديونية البطاقات + أقساط الأصول'), value: m('totalLiabilities')),
          FigureRow(label: context.t('صافي المركز المالي'), hint: context.t('إجمالي الأصول − إجمالي الالتزامات'), strong: true, value: m('netFinancialPosition', colorNegative: true)),
        ]),
        PageHeading(context.t('الالتزامات')),
        FigureCard(children: [
          FigureRow(label: context.t('سلف لم تُرد'), hint: context.t('مبالغ لك عند الآخرين'), value: MoneyText(r.loansOutstanding, currency: c)),
          FigureRow(label: context.t('ديون لسه عليا'), hint: context.t('مبالغ عليك للآخرين'), value: MoneyText(r.debtsOutstanding, currency: c)),
          FigureRow(label: context.t('إجمالي مديونية البطاقات'), hint: context.t('المبلغ المستحق على البطاقات الائتمانية'), value: m('creditCardDebt')),
          FigureRow(label: context.t('المتبقي في الجمعيات'), hint: context.t('أقساط متبقية في الجمعيات النشطة'), value: MoneyText(r.associationsRemaining, currency: c)),
        ]),
        PageHeading(context.t('الميزانية'), action: TextButton(onPressed: () => openLink(context, '/budget'), child: Text(context.t('الميزانية الشهرية')))),
        if (r.budget.budgetedCount == 0)
          GlassSurface(child: StateMessage(icon: LucideIcons.piggyBank, title: context.t('لا توجد ميزانية لهذا الشهر'), description: context.t('حدّد ميزانية للتصنيفات من صفحة الميزانية الشهرية.')))
        else
          FigureCard(
            title: context.t('الاستخدام {0}', [percentText(r.budget.overallUsagePercent)]),
            trailing: ToneBadge(label: context.t(const {'normal': 'طبيعي', 'near_limit': 'قريب من الحد', 'over_budget': 'تجاوز الميزانية'}[r.budget.overallStatus] ?? 'بدون ميزانية'), tone: budgetTone(r.budget.overallStatus)),
            children: [
              FigureRow(label: context.t('إجمالي الميزانية'), value: MoneyText(r.budget.totalBudget, currency: c)),
              FigureRow(label: context.t('الصرف الفعلي'), value: MoneyText(r.budget.totalActual, currency: c)),
              FigureRow(label: context.t('المتبقي'), value: SignedMoney(r.budget.totalRemaining, currency: c)),
              FigureRow(
                label: '${context.t('تصنيفات تجاوزت الميزانية (')}${r.budget.overBudgetCount})',
                hint: r.overBudget.isEmpty ? context.t('لم يتجاوز أي تصنيف ميزانيته هذا الشهر.') : [for (final o in r.overBudget) '${o.name}: ${o.actual.formatAbs()} ${context.t('من')} ${o.budget.formatAbs()} · ${percentText(o.usagePercent)}'].join('\n'),
                value: const SizedBox.shrink(),
              ),
            ],
          ),
        PageHeading(context.t('إحصائيات رئيسية')),
        FigureCard(children: [
          FigureRow(
            label: context.t('أعلى تصنيف صرفاً'),
            hint: top?.sharePercent == null ? null : context.t('{0}% من المصروفات', [top!.sharePercent!]),
            value: top == null ? const Text('—') : Text('${top.name} · ${top.amount.formatAbs()}'),
          ),
          FigureRow(label: context.t('متوسط الصرف اليومي'), hint: context.t('إجمالي المصروفات ÷ {0} يوم', [r.daysInMonth]), value: MoneyText(r.averageDailySpending, currency: c)),
          FigureRow(label: context.t('إجمالي العمليات'), hint: context.t('{0} دخل · {1} مصروف', [r.incomeTransactions, r.expenseTransactions]), value: Text('${r.totalTransactions}')),
        ]),
        FootNote(context.t('كل رقم في هذا التقرير محسوب على الخادم من نفس بيانات لوحة التحكم، فلا يختلف عنها.')),
      ],
    );
  }
}

/// «أنهيت مراجعة الشهر» — this month or last month only (the monthly review challenge).
class _ReviewButton extends StatefulWidget {
  const _ReviewButton({required this.period});

  final MonthPeriod period;

  @override
  State<_ReviewButton> createState() => _ReviewButtonState();
}

class _ReviewButtonState extends State<_ReviewButton> {
  List<String>? _reviewed;
  bool _busy = false;

  String get _key => widget.period.toString();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final r = await Repos.of(context).reports.reviewedMonths();
        if (mounted) setState(() => _reviewed = r);
      } on WriteFailure {
        // No review button when the challenge can't be read.
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = MonthPeriod.of(DateTime.now());
    final reviewed = _reviewed;
    if (reviewed == null || (widget.period != now && widget.period != now.shift(-1))) return const SizedBox.shrink();
    final p = context.palette;
    if (reviewed.contains(_key)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(LucideIcons.calendarCheck2, size: 17, color: p.brandText), const SizedBox(width: 6), Text(context.t('تمت مراجعة الشهر'), style: TextStyle(fontWeight: FontWeight.w800, color: p.brandText))]),
      );
    }
    return FilledButton.icon(
      onPressed: _busy
          ? null
          : () async {
              setState(() => _busy = true);
              try {
                await Repos.of(context).reports.completeReview(widget.period.year, widget.period.month);
                if (!mounted) return;
                setState(() => _reviewed = [...reviewed, _key]);
                showDone(this.context, this.context.t('أحسنت! تم تسجيل مراجعة الشهر'));
              } on WriteFailure catch (e) {
                if (mounted) showProblem(this.context, this.context.t(e.message));
              } finally {
                if (mounted) setState(() => _busy = false);
              }
            },
      icon: const Icon(LucideIcons.calendarCheck2, size: 17),
      label: Text(context.t('أنهيت مراجعة الشهر')),
    );
  }
}

// ---------------------------------------------------------------- annual

class _Annual extends StatelessWidget {
  const _Annual({required this.r, required this.stepper});

  final AnnualReport r;
  final Widget stepper;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = r.currency;
    final empty = r.activeMonths == 0;
    String name(int m) => context.monthLabel(2000, m).split(' ').first;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
      children: [
        stepper,
        const SizedBox(height: 12),
        StatGrid(children: [
          StatTile(label: context.t('إجمالي الدخل'), hint: r.averageIncome == null ? null : '${context.t('متوسط شهري')} ${r.averageIncome!.formatAbs()}', child: MoneyText(r.totals.income, currency: c)),
          StatTile(label: context.t('إجمالي المصروفات'), hint: r.averageExpenses == null ? null : '${context.t('متوسط شهري')} ${r.averageExpenses!.formatAbs()}', child: MoneyText(r.totals.expenses, currency: c)),
          StatTile(label: context.t('الصافي'), hint: context.t('الدخل − المصروفات'), child: SignedMoney(r.totals.net, currency: c)),
          StatTile(label: context.t('نسبة الادخار'), hint: context.t('{0} شهر به عمليات', [r.activeMonths]), child: Text(percentText(r.totals.savingsRatePercent))),
        ]),
        PageHeading(context.t('الدخل مقابل المصروفات والصافي')),
        if (empty)
          GlassSurface(child: StateMessage(icon: LucideIcons.chartColumn, title: context.t('لا توجد عمليات في {0}', [r.year]), description: context.t('سجّل دخلاً أو مصروفاً أو اختر سنة أخرى.')))
        else
          GlassSurface(padding: const EdgeInsets.fromLTRB(10, 14, 10, 10), child: AnnualChart(months: r.months, currency: c, monthName: name)),
        PageHeading(context.t('الشهور')),
        GlassSurface(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (final row in [...r.months, r.totals])
              Builder(builder: (context) {
                final total = row.month == 0;
                final quiet = !total && row.quiet;
                final ink = quiet ? p.textFaint : p.textMuted;
                return Container(
                  color: total ? (p.isDark ? const Color(0x0AFFFFFF) : const Color(0x08000000)) : null,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: Text(total ? context.t('إجمالي {0}', [r.year]) : name(row.month), style: TextStyle(fontSize: 14, fontWeight: total ? FontWeight.w800 : FontWeight.w700, color: quiet ? p.textFaint : p.textStrong))),
                      if (quiet) MoneyText(row.net, currency: c, style: TextStyle(fontWeight: FontWeight.w800, color: p.textFaint)) else SignedMoney(row.net, currency: c, style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                    Wrap(spacing: 12, children: [
                      Text('${context.t('الدخل')} ${row.income.formatAbs()}', style: TextStyle(fontSize: 11.5, color: ink)),
                      Text('${context.t('المصروفات')} ${row.expenses.formatAbs()}', style: TextStyle(fontSize: 11.5, color: ink)),
                      Text('${context.t('نسبة الادخار')} ${percentText(row.savingsRatePercent)}', style: TextStyle(fontSize: 11.5, color: ink)),
                    ]),
                  ]),
                );
              }),
          ]),
        ),
        FootNote(context.t('الصافي = الدخل − المصروفات')),
      ],
    );
  }
}

// ---------------------------------------------------------------- financial

class _Financial extends StatefulWidget {
  const _Financial({required this.period, required this.now, required this.onPeriod});

  final MonthPeriod period;
  final MonthPeriod now;
  final ValueChanged<MonthPeriod> onPeriod;

  @override
  State<_Financial> createState() => _FinancialState();
}

class _FinancialState extends State<_Financial> {
  String _scope = 'month';

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    final period = widget.period;
    return ServerView<(FinancialReport, Money?)>(
      key: const ValueKey('financial'),
      reloadKey: '$_scope|$period',
      load: () async {
        final r = await repos.reports.financial(period.year, period.month, _scope);
        Money? netWorth;
        try {
          netWorth = (await repos.reports.monthly(period.year, period.month)).m('netFinancialPosition');
        } on WriteFailure {
          netWorth = null;
        }
        return (r, netWorth);
      },
      builder: (context, data, _) => _report(context, data.$1, data.$2),
    );
  }

  Widget _report(BuildContext context, FinancialReport r, Money? netWorth) {
    final p = context.palette;
    final c = r.currency;
    final period = widget.period;
    final h = r.headline;
    final prev = r.previous;
    String? change(String key, {bool? lowerIsBetter}) {
      if (prev == null) return null;
      final d = h.of(key) - prev.of(key);
      if (d.isZero) return context.t(_scope == 'year' ? 'كالسنة السابقة' : 'كالشهر السابق');
      return '${d.isPositive ? '▲' : '▼'} ${d.abs().formatAbs()} ${context.t(_scope == 'year' ? 'عن السنة السابقة' : 'عن الشهر السابق')}';
    }

    final headline = [
      ('income', 'الدخل', false),
      ('consumption', 'الاستهلاك الفعلي', false),
      ('obligations', 'الالتزامات المالية المدفوعة', false),
      ('investingNet', 'صافي حركات الاستثمار', true),
      ('cashNet', 'صافي التدفق النقدي', true),
    ];
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
      children: [
        _scope == 'month'
            ? PeriodStepper(label: context.monthLabel(period.year, period.month), canNext: period.isBefore(widget.now), onStep: (d) => widget.onPeriod(period.shift(d)))
            : PeriodStepper(label: '${period.year}', canNext: period.year < widget.now.year, onStep: (d) => widget.onPeriod(MonthPeriod(period.year + d, period.month))),
        const SizedBox(height: 10),
        Segmented<String>(options: [('month', context.t('الشهر المحدد')), ('year', context.t('السنة كاملة'))], value: _scope, onChanged: (v) => setState(() => _scope = v)),
        const SizedBox(height: 8),
        Text(context.t('من {0} إلى {1}', [context.longDate(r.start), context.longDate(r.end)]), style: TextStyle(fontSize: 12, color: p.textMuted)),
        if (r.unknown.$2 > 0) ...[
          const SizedBox(height: 10),
          Notice(tone: Tone.warn, text: '${context.t('{0} مصروف لا يمكن معرفة أصله من روابطه (سجلات قديمة أو مستوردة) — معروضة كـ«غير مصنّف» ولم تُخمَّن.', [r.unknown.$2])} ${r.unknown.$1.formatAbs()}'),
        ],
        const SizedBox(height: 12),
        StatGrid(children: [
          for (final (key, label, colored) in headline)
            StatTile(label: context.t(label), hint: change(key), child: colored ? SignedMoney(h.of(key), currency: c) : MoneyText(h.of(key), currency: c)),
          StatTile(label: context.t('صافي الثروة'), hint: context.t('اليوم، من التقرير الشهري — لا تتوفر قيم تاريخية'), child: netWorth == null ? const Text('—') : SignedMoney(netWorth, currency: c)),
        ]),
        const SizedBox(height: 10),
        StatGrid(children: [
          StatTile(label: context.t('نسبة الادخار الحالية'), hint: context.t('(الدخل − كل المصروفات) ÷ الدخل — كما في التقرير الشهري'), child: Text(percentText(r.currentSavingsPercent))),
          StatTile(
            label: context.t('نسبة الادخار المصححة'),
            hint: context.t(r.savingsIncomplete ? 'تقديرية: توجد مصروفات غير مصنّفة' : '(الدخل عدا استلام الجمعيات − المصروفات عدا أقساط الجمعيات) ÷ الدخل عدا استلام الجمعيات'),
            child: Text(percentText(r.correctedSavingsPercent)),
          ),
        ]),
        PageHeading(context.t('تقرير الاستهلاك')),
        FigureCard(subtitle: context.t('ما أنفقته فعلاً حسب التصنيف؛ أصل التقسيط في تاريخ الشراء، والفوائد والرسوم منفصلة.'), title: context.t('تقرير الاستهلاك'), children: [
          if (r.byCategory.isEmpty) FigureRow(label: context.t('لا توجد حركات في هذه الفترة'), value: const SizedBox.shrink()),
          for (final x in r.byCategory)
            FigureRow(
              label: x.name,
              hint: '${context.t('استهلاك')} ${x.consumption.formatAbs()} · ${context.t('أصل التقسيط')} ${x.installmentPrincipal.formatAbs()}',
              value: MoneyText(x.total, currency: c),
            ),
          FigureRow(label: context.t('الإجمالي'), strong: true, hint: '${context.t('استهلاك')} ${r.consumption.formatAbs()} · ${context.t('أصل التقسيط')} ${r.installmentPrincipal.formatAbs()}', value: MoneyText(r.consumptionTotal, currency: c)),
          if (r.excluded.isNotEmpty)
            FigureRow(label: context.t('مستبعد من الاستهلاك:'), hint: [for (final k in r.excluded) '${context.t(financialExpenseKindLabels[k.kind] ?? k.kind)} ${k.amount.formatAbs()}'].join(' · '), value: const SizedBox.shrink()),
        ]),
        PageHeading(context.t('المصروفات حسب طبيعتها (أساس الاستحقاق)')),
        FigureCard(children: [
          for (final k in r.accrual)
            if (k.count > 0) FigureRow(label: context.t(financialExpenseKindLabels[k.kind] ?? k.kind), hint: context.t('العدد: {0}', [k.count]), value: MoneyText(k.amount, currency: c)),
          FigureRow(label: context.t('الإجمالي'), strong: true, value: MoneyText(r.accrualTotal, currency: c)),
        ]),
        PageHeading(context.t('التدفق النقدي الحقيقي')),
        FigureCard(subtitle: context.t('محافظ النقد فقط: التحويل بين محافظك لا يُحتسب، وشراء البطاقة يظهر عند سدادها.'), title: context.t('التدفق النقدي الحقيقي'), children: [
          for (final section in const ['operating', 'investing', 'financing', 'unclassified'])
            if (r.cashLines.any((l) => l.section == section && l.count > 0)) ...[
              Builder(builder: (context) {
                final s = r.cashSections.firstWhere((x) => x.section == section);
                return FigureRow(label: context.t(cashFlowSectionLabels[section]!), strong: true, hint: '${context.t('داخل')} ${s.inflow.formatAbs()} · ${context.t('خارج')} ${s.outflow.formatAbs()}', value: SignedMoney(s.net, currency: c));
              }),
              for (final l in r.cashLines)
                if (l.section == section && l.count > 0)
                  FigureRow(label: '   ${context.t(cashFlowLineLabels[l.line] ?? l.line)}', hint: '${context.t('داخل')} ${l.inflow.formatAbs()} · ${context.t('خارج')} ${l.outflow.formatAbs()}', value: SignedMoney(l.inflow - l.outflow, currency: c)),
            ],
          FigureRow(label: context.t('صافي التدفق النقدي'), strong: true, value: SignedMoney(r.cashNet, currency: c)),
          FigureRow(label: context.t('تحويلات بين محافظك (مستبعدة)'), value: Text('${r.internalTransfers.$1.formatAbs()} (${r.internalTransfers.$2})')),
          FigureRow(label: context.t('حركات دفاتر البطاقات (ليست نقداً)'), value: Text('${r.cardLedger.$1.formatAbs()} (${r.cardLedger.$2})')),
          FigureRow(label: context.t('أقساط سُددت من خارج التطبيق (بلا مصدر نقدي مسجل)'), value: Text('${r.externalCardPayments.$1.formatAbs()} (${r.externalCardPayments.$2})')),
          FigureRow(
            label: context.t('المطابقة مع حركات المحافظ:'),
            value: r.reconciliationDifference.isZero ? ToneBadge(label: context.t('مطابق'), tone: Tone.good) : ToneBadge(label: '${context.t('فرق')} ${r.reconciliationDifference.formatAbs()}', tone: Tone.bad),
          ),
        ]),
        PageHeading(context.t('تكلفة التمويل والرسوم')),
        FigureCard(subtitle: context.t('رسوم بيع الذهب مخصومة من حصيلة البيع وليست مصروفاً؛ تظهر هنا فقط ولا تُخصم مرتين.'), title: context.t('تكلفة التمويل والرسوم'), children: [
          for (final k in r.financingCosts) FigureRow(label: context.t(financingCostLabels[k.kind] ?? k.kind), hint: context.t('العدد: {0}', [k.count]), value: MoneyText(k.amount, currency: c)),
          FigureRow(label: context.t('الإجمالي'), strong: true, value: MoneyText(r.financingTotal, currency: c)),
        ]),
        FootNote(context.t('الاستهلاك = المصروفات العادية + أصل مشتريات التقسيط (في تاريخ الشراء). لا تدخل أقساط الجمعيات (ادخار يعود عند الاستلام) ولا فوائد التقسيط ورسومه ولا فوائد الديون ولا الرسوم ولا المصروفات غير المصنّفة. أصل الديون والتحويلات والاستثمارات ليست مصروفات أصلاً. خطة تقسيط ملغاة لا يبقى لها مصروف.')),
      ],
    );
  }
}
