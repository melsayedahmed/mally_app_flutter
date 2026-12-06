import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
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
import '../../ui/widgets/surfaces.dart';
import 'budget_screen.dart' show plainAmount;
import 'common.dart';

Tone incomePlanTone(String status) => switch (status) { 'matched' || 'above' => Tone.good, 'below' => Tone.warn, _ => Tone.neutral };

String _monthName(BuildContext context, int month) => context.monthLabel(2000, month).split(' ').first;

/// «تخطيط الدخل» (web IncomePlanningPage): the income expected each month of
/// the year against the income actually recorded. Actual and difference come
/// from the server (actual = the month's income transactions; never stored).
/// The salary planner splits these amounts over the paydays when its schedule
/// takes them from here.
class IncomePlanScreen extends StatefulWidget {
  const IncomePlanScreen({super.key, required this.year, required this.selectedMonth});

  final int year;

  /// The month the app is on: highlighted, and «from this month» when filling.
  final int selectedMonth;

  @override
  State<IncomePlanScreen> createState() => _IncomePlanScreenState();
}

class _IncomePlanScreenState extends State<IncomePlanScreen> {
  late int _year = widget.year;

  Future<void> _open(Widget form) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar(); // never over the form's save button
    final m = await Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => form));
    if (m != null && mounted) showDone(context, m);
  }

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    return PlanningScaffold(
      title: context.t('تخطيط الدخل'),
      body: ServerView<IncomePlanYear>(
        reloadKey: _year,
        load: () => repos.planning.incomePlan(_year),
        builder: (context, data, _) => _body(context, data),
      ),
    );
  }

  Widget _body(BuildContext context, IncomePlanYear data) {
    final p = context.palette;
    final t = data.totals;
    final now = DateTime.now();
    final highlight = data.year == now.year || data.year == widget.year ? widget.selectedMonth : 0;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
      children: [
        PeriodStepper(label: '${data.year}', canNext: data.year < now.year + 5, onStep: (d) => setState(() => _year += d)),
        const SizedBox(height: 12),
        Notice(text: context.t('حدد الدخل المتوقع لكل شهر. الدخل الفعلي يُحسب دائماً من عمليات الدخل المسجلة، والفرق = الفعلي − المتوقع.')),
        const SizedBox(height: 10),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: p.brandSoft, foregroundColor: p.brandText, minimumSize: const Size(0, 44)),
            onPressed: () => _open(IncomePlanFillScreen(data: data, selectedMonth: highlight == 0 ? 1 : highlight)),
            icon: const Icon(LucideIcons.calendarRange, size: 18),
            label: Text(context.t('تعبئة عدة شهور'), style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ),
        const SizedBox(height: 12),
        StatGrid(children: [
          StatTile(label: context.t('الدخل المتوقع {0}', [data.year]), hint: '${t.plannedMonths} ${context.t('/ 12 شهر لها خطة')}', child: MoneyText(t.expectedTotal)),
          StatTile(label: context.t('الدخل الفعلي {0}', [data.year]), child: MoneyText(t.actualTotal)),
          StatTile(label: context.t('الفرق (الفعلي − المتوقع)'), child: SignedMoney(t.difference, signed: true)),
          StatTile(
            label: context.t('الحالة السنوية'),
            hint: t.plannedMonths > 0 && t.plannedMonths < 12
                ? '${context.t('في الشهور المخططة فقط:')} ${t.differenceInPlannedMonths.isNegative ? '−' : '+'}${t.differenceInPlannedMonths.formatAbs()} (${percentText(t.achievedPercent)})'
                : (t.achievedPercent == null ? null : context.t('المحقق {0}%', [t.achievedPercent!])),
            child: ToneBadge(label: context.t(incomePlanStatusLabels[t.status] ?? t.status), tone: incomePlanTone(t.status)),
          ),
        ]),
        const SizedBox(height: 16),
        for (final m in data.months)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _MonthRow(
              month: m,
              name: _monthName(context, m.month),
              current: m.month == highlight,
              onTap: () => _open(IncomePlanMonthScreen(year: data.year, month: m)),
            ),
          ),
        GlassSurface(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(context.t('إجمالي {0}', [data.year]), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong))),
              ToneBadge(label: context.t(incomePlanStatusLabels[t.status] ?? t.status), tone: incomePlanTone(t.status)),
            ]),
            const SizedBox(height: 8),
            _pair(context, 'المتوقع', MoneyText(t.expectedTotal)),
            _pair(context, 'الفعلي', MoneyText(t.actualTotal)),
            _pair(context, 'الفرق', SignedMoney(t.difference, signed: true)),
          ]),
        ),
      ],
    );
  }

  Widget _pair(BuildContext context, String label, Widget value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(context.t(label), style: TextStyle(fontSize: 13, color: context.palette.textMuted))),
          DefaultTextStyle.merge(style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: context.palette.textStrong), child: value),
        ]),
      );
}

class _MonthRow extends StatelessWidget {
  const _MonthRow({required this.month, required this.name, required this.current, required this.onTap});

  final IncomePlanMonth month;
  final String name;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = month;
    final achieved = m.achievedPercent == null ? null : (double.tryParse(m.achievedPercent!) ?? 0) / 100;
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      semanticLabel: context.t('تعديل {0}', [name]),
      child: Container(
        decoration: current ? BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: p.brandText.withValues(alpha: 0.6), width: 1.5)) : null,
        child: GlassSurface(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
                  ToneBadge(label: context.t(incomePlanStatusLabels[m.status] ?? m.status), tone: incomePlanTone(m.status)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                MoneyText(m.actual, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
                Text(context.t('الفعلي'), style: TextStyle(fontSize: 11, color: p.textMuted)),
              ]),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Text('${context.t('المتوقع')} ', style: TextStyle(fontSize: 12, color: p.textMuted)),
              if (m.expected == null) Text('—', style: TextStyle(fontSize: 12.5, color: p.textFaint)) else MoneyText(m.expected!, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text)),
              const Spacer(),
              if (m.difference != null) ...[
                Text('${context.t('الفرق')} ', style: TextStyle(fontSize: 12, color: p.textMuted)),
                SignedMoney(m.difference!, signed: true, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              ],
            ]),
            if (achieved != null) ...[
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: UsageBar(fraction: achieved.clamp(0.0, 1.0), color: m.status == 'below' ? p.warning : p.income, height: 6)),
                const SizedBox(width: 8),
                Text('${context.t('التحقق')} ${percentText(m.achievedPercent)}', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.text)),
              ]),
            ],
          ]),
        ),
      ),
    );
  }
}

/// One month's expected income (web MonthPlanModal); empty removes the plan.
class IncomePlanMonthScreen extends StatefulWidget {
  const IncomePlanMonthScreen({super.key, required this.year, required this.month});

  final int year;
  final IncomePlanMonth month;

  @override
  State<IncomePlanMonthScreen> createState() => _IncomePlanMonthScreenState();
}

class _IncomePlanMonthScreenState extends State<IncomePlanMonthScreen> {
  late final _amount = TextEditingController(text: widget.month.expected == null ? '' : plainAmount(widget.month.expected!));
  String? _error;
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;
  bool _dirty = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_phase != ButtonPhase.idle) return;
    final text = _amount.text.trim();
    final error = amountError(text, required: false, allowZero: true);
    if (error != null) {
      HapticFeedback.mediumImpact();
      return setState(() => _error = error);
    }
    setState(() => _phase = ButtonPhase.loading);
    final repos = Repos.of(context);
    final done = context.t('تم حفظ الدخل المتوقع');
    try {
      await repos.planning.setIncomePlan(widget.year, widget.month.month, text.isEmpty ? null : text);
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (mounted) Navigator.of(context).pop(done);
    } on WriteFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = ButtonPhase.idle;
        _error = e.fields['expectedAmount'];
        _formError = _error == null ? e.message : null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final name = _monthName(context, widget.month.month);
    return FormPage(
      title: context.t('الدخل المتوقع — {0} {1}', [name, widget.year]),
      saveLabel: context.t('حفظ'),
      phase: _phase,
      dirty: _dirty,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: _save,
      children: [
        GlassSurface(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Expanded(child: Text(context.t('الدخل الفعلي حتى الآن (من عمليات الدخل المسجلة)'), style: TextStyle(fontSize: 12.5, color: p.textMuted))),
            MoneyText(widget.month.actual, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong)),
          ]),
        ),
        FormSection(
          child: MoneyField(
            label: context.t('الدخل المتوقع'),
            controller: _amount,
            large: true,
            error: _error == null ? null : context.t(_error!),
            onChanged: (_) => setState(() {
              _dirty = true;
              _error = null;
            }),
          ),
        ),
        Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t('اتركه فارغاً لإزالة الخطة (لا يوجد خطة)'), style: TextStyle(fontSize: 12, color: p.textMuted))),
      ],
    );
  }
}

/// One amount for several months of the year at once (web FillModal; atomic on the server).
class IncomePlanFillScreen extends StatefulWidget {
  const IncomePlanFillScreen({super.key, required this.data, required this.selectedMonth});

  final IncomePlanYear data;
  final int selectedMonth;

  @override
  State<IncomePlanFillScreen> createState() => _IncomePlanFillScreenState();
}

class _IncomePlanFillScreenState extends State<IncomePlanFillScreen> {
  final _amount = TextEditingController();
  String _scope = 'empty';
  String? _error;
  ButtonPhase _phase = ButtonPhase.idle;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  List<int> get _targets => [
        for (final m in widget.data.months)
          if (_scope == 'all' || (_scope == 'empty' && m.expected == null) || (_scope == 'fromSelected' && m.month >= widget.selectedMonth)) m.month,
      ];

  Future<void> _save() async {
    if (_phase != ButtonPhase.idle) return;
    final text = _amount.text.trim();
    final error = text.isEmpty ? 'أدخل مبلغاً صحيحاً' : amountError(text, allowZero: true);
    final targets = _targets;
    if (error != null || targets.isEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() => _error = error ?? 'لا توجد شهور مطابقة');
    }
    setState(() => _phase = ButtonPhase.loading);
    final repos = Repos.of(context);
    final done = context.t('تم تحديد الدخل المتوقع لـ {0} شهر', [targets.length]);
    try {
      await repos.planning.setIncomePlans(widget.data.year, {for (final m in targets) m: text});
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (mounted) Navigator.of(context).pop(done);
    } on WriteFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = ButtonPhase.idle;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = _targets.length;
    final from = _monthName(context, widget.selectedMonth);
    return FormPage(
      title: context.t('تعبئة الدخل المتوقع — {0}', [widget.data.year]),
      saveLabel: context.t('تطبيق على {0} شهر', [count]),
      phase: _phase,
      dirty: _amount.text.isNotEmpty,
      onSave: _save,
      children: [
        MoneyField(label: context.t('الدخل المتوقع لكل شهر'), controller: _amount, large: true, error: _error == null ? null : context.t(_error!), onChanged: (_) => setState(() => _error = null)),
        FormSection(
          label: context.t('الشهور'),
          child: Column(children: [
            for (final (v, label) in [('empty', context.t('الشهور التي ليس لها خطة فقط')), ('fromSelected', context.t('من {0} حتى ديسمبر', [from])), ('all', context.t('كل شهور السنة (استبدال الموجود)'))])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SelectTile(icon: LucideIcons.calendarRange, title: label, selected: _scope == v, multi: false, onTap: () => setState(() => _scope = v)),
              ),
          ]),
        ),
      ],
    );
  }
}

