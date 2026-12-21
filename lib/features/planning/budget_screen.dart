import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/period/period.dart';
import '../../core/theme/palette.dart';
import '../../data/planning/planning_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';
import '../../ui/widgets/surfaces.dart';
import 'common.dart';

/// An amount for a form field: "1250.5" → "1250.50", no grouping.
String plainAmount(Money m) => m.formatAbs().replaceAll(',', '');

Tone budgetTone(String status) => switch (status) { 'over_budget' => Tone.bad, 'near_limit' => Tone.warn, 'normal' => Tone.good, _ => Tone.neutral };

Color budgetColor(MallyPalette p, String status) => switch (status) { 'over_budget' => p.expense, 'near_limit' => p.warning, _ => p.income };

/// «الميزانية الشهرية» (web BudgetPage): each category's limit for the month
/// against what was actually spent in it — every figure from the server
/// (actual = the month's expenses in that category; usage, status and totals
/// computed there, exactly as on the web).
class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key, required this.initial});

  final MonthPeriod initial;

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  late MonthPeriod _period = widget.initial;
  String _filter = 'all';

  Future<void> _edit(MonthlyBudget data, BudgetLine line) async {
    if (line.archived) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar(); // never over the form's save button
    final m = await Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => BudgetFormScreen(line: line, year: data.year, month: data.month, label: data.label)));
    if (m != null && mounted) showDone(context, context.t(m));
  }

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    final now = MonthPeriod.of(DateTime.now());
    return PlanningScaffold(
      title: context.t('الميزانية الشهرية'),
      body: ServerView<MonthlyBudget>(
        reloadKey: _period,
        load: () => repos.planning.budget(_period.year, _period.month),
        builder: (context, data, _) => _body(context, data, now),
      ),
    );
  }

  Widget _body(BuildContext context, MonthlyBudget data, MonthPeriod now) {
    final p = context.palette;
    final t = data.totals;
    final counts = {for (final f in const ['all', 'over_budget', 'near_limit', 'normal', 'unbudgeted']) f: f == 'all' ? data.lines.length : data.lines.where((l) => l.status == f).length};
    final lines = [for (final l in data.lines) if (_filter == 'all' || l.status == _filter) l];
    // No limit set yet: the category spent on most is offered first.
    final candidates = [for (final l in data.lines) if (!l.archived) l]..sort((a, b) => b.actual.compareTo(a.actual));
    final firstPick = t.budgetedCount == 0 ? candidates.firstOrNull : null;
    final usage = t.overallUsagePercent == null ? 0.0 : (double.tryParse(t.overallUsagePercent!) ?? 0) / 100;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
      children: [
        PeriodStepper(label: context.monthLabel(_period.year, _period.month), canNext: _period.isBefore(now.shift(12)), onStep: (d) => setState(() => _period = _period.shift(d))),
        const SizedBox(height: 12),
        if (firstPick != null) ...[
          GlassSurface(
            child: StateMessage(
              icon: LucideIcons.piggyBank,
              tone: StateTone.brand,
              title: context.t('لم تضع ميزانية لـ {0} بعد', [context.monthLabel(data.year, data.month)]),
              description: context.t('ضع حداً شهرياً لكل تصنيف تهتم به، وتابع ما صرفته منه هنا مع تنبيه عند 25% و50% و75% و100%. يمكنك جعل الحد ثابتاً لكل شهر أو لهذا الشهر فقط.'),
              actionLabel: context.t('ضع ميزانية لـ «{0}»', [firstPick.name]),
              onAction: () => _edit(data, firstPick),
            ),
          ),
          const SizedBox(height: 12),
        ],
        HeroSurface(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(context.t('إجمالي الميزانية'), style: TextStyle(fontSize: 13, color: p.textMuted))),
              if (t.budgetedCount > 0) ToneBadge(label: context.t(budgetStatusLabels[t.overallStatus] ?? t.overallStatus), tone: budgetTone(t.overallStatus)),
            ]),
            FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: AnimatedMoneyText(t.totalBudget, currency: data.currency, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: p.textStrong))),
            Text(context.t('{0} تصنيف بميزانية', [t.budgetedCount]), style: TextStyle(fontSize: 12, color: p.textMuted)),
            if (t.budgetedCount > 0) ...[
              const SizedBox(height: 14),
              UsageBar(fraction: usage.clamp(0.0, 1.0), color: budgetColor(p, t.overallStatus), semanticLabel: context.t('الاستخدام الكلي')),
              const SizedBox(height: 6),
              Text('${context.t('الاستخدام الكلي')} ${percentText(t.overallUsagePercent)}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.text)),
            ],
          ]),
        ),
        const SizedBox(height: 10),
        StatGrid(children: [
          StatTile(label: context.t('إجمالي الفعلي'), hint: context.t('للتصنيفات التي لها ميزانية'), child: MoneyText(t.totalActual, currency: data.currency)),
          StatTile(label: context.t('إجمالي المتبقي'), child: SignedMoney(t.totalRemaining, currency: data.currency)),
          StatTile(
            label: context.t('تجاوزت الميزانية'),
            hint: context.t('{0} قريبة من الحد', [t.nearLimitCount]),
            child: Text('${t.overBudgetCount}', style: TextStyle(color: t.overBudgetCount > 0 ? p.expense : p.textStrong)),
          ),
          StatTile(label: context.t('الاستخدام الكلي'), hint: t.overallUsagePercent == null ? context.t('لا توجد ميزانية محددة') : null, child: Text(percentText(t.overallUsagePercent))),
        ]),
        if (!t.unbudgetedActual.isZero) ...[
          const SizedBox(height: 10),
          Notice(
            tone: Tone.warn,
            text: '${context.t('مصروفات في تصنيفات بدون ميزانية في {0}:', [context.monthLabel(data.year, data.month)])} ${t.unbudgetedActual.formatAbs()} ${context.t('(غير محسوبة في الإجماليات أعلاه)')}',
          ),
        ],
        if (data.otherCurrencies.isNotEmpty) ...[
          const SizedBox(height: 10),
          Notice(
            text:
                '${context.t('مصروفات بعملات أخرى في {0}:', [context.monthLabel(data.year, data.month)])} ${[for (final c in data.otherCurrencies) '${c.amount.formatAbs()} ${c.currency}'].join(' · ')} ${context.t('(الميزانيات بعملة الحساب، فلا تُحسب فيها ولا تُحوَّل)')}',
          ),
        ],
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final f in const ['all', 'over_budget', 'near_limit', 'normal', 'unbudgeted'])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoicePill(
                  label: '${context.t(f == 'all' ? 'الكل' : budgetStatusLabels[f]!)} (${counts[f]})',
                  selected: _filter == f,
                  onTap: () => setState(() => _filter = f),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        if (lines.isEmpty)
          GlassSurface(child: StateMessage(icon: LucideIcons.filter, title: context.t('لا توجد تصنيفات بهذه الحالة')))
        else
          for (final l in lines) Padding(padding: const EdgeInsets.only(bottom: 10), child: _BudgetRow(line: l, currency: data.currency, onTap: l.archived ? null : () => _edit(data, l))),
        FootNote(context.t('الاستخدام = الفعلي ÷ الميزانية. من 80% حتى 100% «قريب من الحد»، وأكثر من 100% «تجاوز الميزانية». عند ميزانية = صفر لا تُحسب نسبة الاستخدام.')),
      ],
    );
  }
}

class _BudgetRow extends StatelessWidget {
  const _BudgetRow({required this.line, required this.currency, required this.onTap});

  final BudgetLine line;
  final String currency;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = line;
    final usage = l.usagePercent == null ? (l.status == 'over_budget' ? 1.0 : 0.0) : (double.tryParse(l.usagePercent!) ?? 0) / 100;
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      semanticLabel: context.t('تعديل ميزانية {0}', [l.name]),
      child: GlassSurface(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: l.color == null ? p.textFaint : Color(l.color!), shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(
              child: Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(l.name, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong)),
                if (l.categoryStatus != 'active') ToneBadge(label: context.t(l.archived ? 'مؤرشف' : 'غير نشط'), tone: Tone.neutral),
              ]),
            ),
            ToneBadge(label: context.t(budgetStatusLabels[l.status] ?? l.status), tone: budgetTone(l.status)),
          ]),
          const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t('الفعلي'), style: TextStyle(fontSize: 11.5, color: p.textMuted)),
                MoneyText(l.actual, currency: currency, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(l.budgetSource == 'month' ? context.t('الميزانية · لهذا الشهر') : context.t('الميزانية'), style: TextStyle(fontSize: 11.5, color: l.budgetSource == 'month' ? p.brandText : p.textMuted)),
              if (l.budget == null) Text('—', style: TextStyle(fontSize: 15, color: p.textFaint)) else MoneyText(l.budget!, currency: currency, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.text)),
            ]),
          ]),
          if (l.budget != null) ...[
            const SizedBox(height: 10),
            UsageBar(fraction: usage.clamp(0.0, 1.0), color: budgetColor(p, l.status), height: 6),
            const SizedBox(height: 6),
            Row(children: [
              Text(l.usagePercent == null ? context.t('غير محسوب') : percentText(l.usagePercent), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.text)),
              const Spacer(),
              Text('${context.t('المتبقي')} ', style: TextStyle(fontSize: 12, color: p.textMuted)),
              SignedMoney(l.remaining ?? Money.zero, currency: currency, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            ]),
          ] else if (!l.archived)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t('اضغط لوضع ميزانية'), style: TextStyle(fontSize: 12, color: p.brandText, fontWeight: FontWeight.w700))),
          if (l.subcategories.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final s in l.subcategories)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 18, top: 3),
                child: Row(children: [
                  Expanded(child: Text(s.name, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text))),
                  MoneyText(s.actual, currency: currency, style: TextStyle(fontSize: 12.5, color: p.text)),
                  if (s.budget != null) ...[
                    Text(' / ', style: TextStyle(fontSize: 12, color: p.textFaint)),
                    MoneyText(s.budget!, currency: currency, style: TextStyle(fontSize: 12, color: p.textMuted)),
                    if (s.status == 'over_budget' || s.status == 'near_limit') ...[
                      const SizedBox(width: 6),
                      ToneBadge(label: context.t(budgetStatusLabels[s.status] ?? s.status), tone: budgetTone(s.status)),
                    ],
                  ],
                ]),
              ),
          ],
        ]),
      ),
    );
  }
}

/// One category's budget (web BudgetFormModal): every month (the category's
/// default) or this month only (it takes precedence); empty removes it.
class BudgetFormScreen extends StatefulWidget {
  const BudgetFormScreen({super.key, required this.line, required this.year, required this.month, required this.label});

  final BudgetLine line;
  final int year;
  final int month;
  final String label;

  @override
  State<BudgetFormScreen> createState() => _BudgetFormScreenState();
}

class _BudgetFormScreenState extends State<BudgetFormScreen> {
  late final BudgetLine _l = widget.line;
  late String _scope = _l.budgetSource == 'month' ? 'month' : 'default';
  late final _amount = TextEditingController(text: _initialFor(_scope));
  String? _error;
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;
  bool _dirty = false;

  String _initialFor(String scope) {
    final m = scope == 'month' ? (_l.budgetSource == 'month' ? _l.budget : null) : _l.defaultBudget;
    return m == null ? '' : plainAmount(m);
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save({bool remove = false}) async {
    if (_phase != ButtonPhase.idle) return;
    final text = remove ? '' : _amount.text.trim();
    final error = amountError(text, required: false, allowZero: true);
    if (error != null) {
      HapticFeedback.mediumImpact();
      return setState(() => _error = error);
    }
    setState(() => _phase = ButtonPhase.loading);
    final repos = Repos.of(context);
    try {
      await repos.planning.setBudget(_l.categoryId, year: widget.year, month: widget.month, scope: remove ? 'month' : _scope, amount: text.isEmpty ? null : text);
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (mounted) Navigator.of(context).pop(remove ? 'تمت إزالة ميزانية الشهر' : 'تم حفظ الميزانية');
    } on WriteFailure catch (e) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _phase = ButtonPhase.idle;
        _error = e.fields['amount'];
        _formError = e.fields['amount'] == null ? e.message : null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final label = context.monthLabel(widget.year, widget.month);
    return FormPage(
      title: context.t('ميزانية {0}', [_l.name]),
      saveLabel: context.t('حفظ'),
      phase: _phase,
      dirty: _dirty,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: _save,
      actions: [
        if (_l.budgetSource == 'month') TextButton(onPressed: _phase == ButtonPhase.idle ? () => _save(remove: true) : null, child: Text(context.t('إزالة ميزانية الشهر'), style: TextStyle(color: p.expense))),
      ],
      children: [
        GlassSurface(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Expanded(child: Text(context.t('المصروف الفعلي في {0}', [label]), style: TextStyle(fontSize: 13, color: p.textMuted))),
            MoneyText(_l.actual, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong)),
          ]),
        ),
        FormSection(
          label: context.t('تطبيق الميزانية على'),
          child: Column(children: [
            SelectTile(
              icon: LucideIcons.repeat,
              title: context.t('كل الشهور'),
              hint: context.t('الميزانية الشهرية الافتراضية للتصنيف — تُطبق على كل شهر ليس له ميزانية خاصة.'),
              selected: _scope == 'default',
              multi: false,
              onTap: () => setState(() {
                _scope = 'default';
                _amount.text = _initialFor('default');
                _error = null;
              }),
            ),
            const SizedBox(height: 8),
            SelectTile(
              icon: LucideIcons.calendar,
              title: context.t('{0} فقط', [label]),
              hint: context.t('ميزانية خاصة بهذا الشهر تتقدم على الميزانية الافتراضية.'),
              selected: _scope == 'month',
              multi: false,
              onTap: () => setState(() {
                _scope = 'month';
                _amount.text = _initialFor('month');
                _error = null;
              }),
            ),
          ]),
        ),
        FormSection(
          child: MoneyField(
            label: context.t('مبلغ الميزانية'),
            controller: _amount,
            large: true,
            error: _error == null ? null : context.t(_error!),
            onChanged: (_) => setState(() {
              _dirty = true;
              _error = null;
              _formError = null;
            }),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(context.t(_scope == 'default' ? 'اتركه فارغاً لإلغاء الميزانية الافتراضية' : 'اتركه فارغاً لإزالة ميزانية هذا الشهر'), style: TextStyle(fontSize: 12, color: p.textMuted)),
        ),
      ],
    );
  }
}
