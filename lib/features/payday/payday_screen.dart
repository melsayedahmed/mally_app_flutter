import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/navigation.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/period/period.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/salary/salary_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';
import '../../ui/widgets/surfaces.dart';
import '../planning/common.dart';
import 'payday_forms.dart';

Tone paymentTone(String status) => switch (status) { 'received' => Tone.good, 'partial' => Tone.warn, 'overdue' => Tone.bad, 'today' => Tone.brand, _ => Tone.neutral };

Tone lineTone(SalaryPlanLine l) => l.overdue
    ? Tone.bad
    : switch (l.status) { 'paid' => Tone.good, 'awaiting_confirmation' || 'needs_amount' => Tone.warn, 'failed' => Tone.bad, _ => Tone.neutral };

/// «اليوم» · «غداً» · «بعد يومين» · «بعد 5 أيام» (web daysUntilText).
String daysUntilText(BuildContext context, int n) => n == 0
    ? context.t('اليوم')
    : n == 1
        ? context.t('غداً')
        : n == 2
            ? context.t('بعد يومين')
            : context.t('بعد {0} {1}', [n, context.t(n <= 10 ? 'أيام' : 'يوماً')]);

/// «يوم القبض» (web PaydayPage): the salary planner. When the salary comes
/// (the schedule), what is taken from each payment until the next one
/// (deductions, recurring obligations, association installments, card and
/// debt payments), and each payment planned vs actual. Every figure is the
/// server's plan; nothing changes a balance until a receipt or a payment is
/// recorded — then it is an ordinary income, expense, transfer or repayment.
class PaydayScreen extends StatefulWidget {
  const PaydayScreen({super.key});

  @override
  State<PaydayScreen> createState() => _PaydayScreenState();
}

class _PaydayScreenState extends State<PaydayScreen> {
  MonthPeriod _period = MonthPeriod.of(DateTime.now());
  DateTime? _selected;
  late final _repos = Repos.of(context);

  Future<void> _form(Widget form) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar(); // never over the form's save button
    final m = await Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => form));
    if (m != null && mounted) showDone(context, m);
  }

  Future<void> _run(Future<void> Function() call, String done) async {
    try {
      await call();
      _repos.changed();
      if (mounted) showDone(context, done);
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    return PlanningScaffold(
      title: context.t('يوم القبض'),
      body: ServerView<SalaryPlan>(
        reloadKey: _period,
        load: () => _repos.salary.plan(_period.year, _period.month),
        builder: (context, data, _) => _body(context, data),
      ),
    );
  }

  Widget _body(BuildContext context, SalaryPlan data) {
    final p = context.palette;
    final payments = data.payments;
    final preferred = payments.where((x) => x.scheduledDate == data.next?.scheduledDate).firstOrNull ?? payments.where((x) => !x.expectedDate.isBefore(data.today)).firstOrNull ?? payments.firstOrNull;
    final current = payments.where((x) => x.scheduledDate == _selected).firstOrNull ?? preferred;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
      children: [
        if (data.schedule.isDefault) ...[
          Notice(
            text: context.t('الخطة الحالية تفترض قبضاً يومي 1 و 16 بنصف الدخل المتوقع لكل منهما. اضبط جدول مرتبك الفعلي — شهري، أسبوعي، كل أسبوعين أو مواعيد مخصصة.'),
            action: TextButton.icon(onPressed: () => _form(ScheduleFormScreen(schedule: data.schedule)), icon: const Icon(LucideIcons.settings2, size: 16), label: Text(context.t('ضبط جدول المرتب'))),
          ),
          const SizedBox(height: 12),
        ],
        _Overview(data: data, onReceive: (x) => _form(ReceiveSalaryScreen(payment: x, schedule: data.schedule, candidates: data.incomeCandidates))),
        PageHeading(context.t('خطة القبض')),
        PeriodStepper(
          label: context.monthLabel(_period.year, _period.month),
          onStep: (d) => setState(() {
            _period = _period.shift(d);
            _selected = null;
          }),
        ),
        const SizedBox(height: 10),
        if (payments.isEmpty)
          GlassSurface(child: StateMessage(icon: LucideIcons.calendarDays, title: context.t('لا يوجد قبض متوقع في هذا الشهر'), description: context.t('تحقق من جدول المرتب وأول موعد قبض متوقع.')))
        else ...[
          SizedBox(
            height: 128,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: payments.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) => _PaymentChip(payment: payments[i], selected: payments[i] == current, onTap: () => setState(() => _selected = payments[i].scheduledDate)),
            ),
          ),
          const SizedBox(height: 12),
          if (current != null) _PaymentDetail(key: ValueKey(current.scheduledDate), payment: current, data: data, form: _form, run: _run),
        ],
        PageHeading(
          context.t('خصومات القبض'),
          action: TextButton.icon(onPressed: () => _form(DeductionFormScreen(recurring: data.recurring)), icon: const Icon(LucideIcons.plus, size: 16), label: Text(context.t('خصم جديد'))),
        ),
        _Deductions(data: data, form: _form, run: _run),
        PageHeading(context.t('المعاملات المتكررة في الخطة'), action: TextButton(onPressed: () => openLink(context, '/recurring-transactions'), child: Text(context.t('إدارتها')))),
        _Recurring(items: data.recurring, run: _run),
        PageHeading(context.t('جدول المرتب'), action: TextButton.icon(onPressed: () => _form(ScheduleFormScreen(schedule: data.schedule)), icon: const Icon(LucideIcons.pencil, size: 16), label: Text(context.t(data.schedule.isDefault ? 'ضبط الجدول' : 'تعديل')))),
        _ScheduleCard(schedule: data.schedule),
        if (data.upcoming.isNotEmpty) ...[
          PageHeading(context.t('القبض بعد ذلك')),
          FigureCard(children: [
            for (final u in data.upcoming)
              FigureRow(
                label: '${context.weekday(u.expectedDate)} ${context.shortDate(u.expectedDate)}',
                hint: u.items > 0 ? context.t('{0} خصم/التزام · {1}', [u.items, u.planned.formatAbs()]) : context.t('لا خصومات'),
                value: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  if (u.expectedAmount == null) Text('—', style: TextStyle(color: p.textFaint)) else MoneyText(u.expectedAmount!),
                  Text(context.t('متبقٍ {0}', [u.remainingPlanned == null ? '—' : u.remainingPlanned!.formatAbs()]), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: p.textMuted)),
                ]),
              ),
          ]),
        ],
        FootNote(context.t('كل الأرقام المخططة تقديرية ولا تغيّر أي رصيد. المرتب يُحسب مستلماً فقط عند تسجيله أو ربطه بدخل، والخصم يُحسب مدفوعاً فقط عند تسجيل عمليته. المعاملة المتكررة المرتبطة بخصم تُحسب مرة واحدة.')),
      ],
    );
  }
}

Widget _money(BuildContext context, Money? v, {TextStyle? style}) => v == null ? Text('—', style: (style ?? const TextStyle()).copyWith(color: context.palette.textFaint)) : MoneyText(v, style: style);

class _Overview extends StatelessWidget {
  const _Overview({required this.data, required this.onReceive});

  final SalaryPlan data;
  final ValueChanged<SalaryPayment> onReceive;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final next = data.next;
    final t = data.totals;
    final shortfall = next?.totals.remainingPlanned?.isNegative ?? false;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      HeroSurface(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            IconTile(icon: LucideIcons.calendarClock, background: MallyColors.brand600, foreground: Colors.white, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t('القبض القادم'), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
                Text(next == null ? context.t('لا يوجد قبض متوقع قريباً') : '${context.weekday(next.expectedDate)} ${context.longDate(next.expectedDate)}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
                if (next != null)
                  Text(
                    [daysUntilText(context, next.daysUntil ?? 0), data.schedule.label, if (next.dateOverridden) context.t('موعد معدَّل')].join(' · '),
                    style: TextStyle(fontSize: 12, color: p.textMuted),
                  ),
              ]),
            ),
          ]),
          if (next != null) ...[
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _HeroFigure(label: context.t('المرتب المتوقع'), value: _money(context, next.expectedAmount), hint: next.amountOverridden ? context.t('مبلغ معدَّل لهذا القبض') : null)),
              Expanded(child: _HeroFigure(label: context.t('المتبقي المتوقع'), value: _money(context, next.totals.remainingPlanned), hint: context.t(next.totals.hasUnknown ? 'تقديري — بعض المبالغ غير محددة' : 'تقديري، قبل أي مصروفات أخرى'), strong: true)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _HeroFigure(label: context.t('الخصومات المخططة'), value: MoneyText(next.totals.deductions), hint: context.t('{0} خصم', [next.deductions.length]))),
              Expanded(child: _HeroFigure(label: context.t('التزامات قبل القبض التالي'), value: MoneyText(next.totals.obligations), hint: context.t('{0} التزام', [next.obligations.length]))),
            ]),
            if (next.status != 'received') ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: p.income, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(46)),
                onPressed: () => onReceive(next),
                icon: const Icon(LucideIcons.check, size: 18),
                label: Text(context.t(next.status == 'partial' ? 'تسجيل باقي المرتب' : 'تأكيد الاستلام'), style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ],
        ]),
      ),
      if (shortfall) ...[const SizedBox(height: 10), Notice(tone: Tone.bad, icon: LucideIcons.triangleAlert, text: context.t('الخصومات والالتزامات المخططة أكبر من المرتب المتوقع لهذا القبض.'))],
      if (next != null && next.expectedAmount == null) ...[
        const SizedBox(height: 10),
        Notice(
          tone: Tone.warn,
          icon: LucideIcons.triangleAlert,
          text: context.t('لا يوجد مبلغ متوقع لهذا القبض.'),
          action: data.schedule.amountSource == 'income_plan' ? TextButton(onPressed: () => openLink(context, '/income-planning'), child: Text(context.t('حدد الدخل المتوقع للشهر'))) : null,
        ),
      ],
      const SizedBox(height: 10),
      StatGrid(children: [
        StatTile(label: context.t('مرتب {0}', [t.label]), child: _money(context, t.expected)),
        StatTile(label: context.t('المستلم هذا الشهر'), child: MoneyText(t.received)),
        StatTile(label: context.t('مخطط خصمه هذا الشهر'), child: MoneyText(t.planned)),
        StatTile(label: context.t('المتبقي المتوقع للشهر'), child: t.remainingPlanned == null ? Text('—', style: TextStyle(color: p.textFaint)) : SignedMoney(t.remainingPlanned!)),
      ]),
    ]);
  }
}

class _HeroFigure extends StatelessWidget {
  const _HeroFigure({required this.label, required this.value, this.hint, this.strong = false});

  final String label;
  final Widget value;
  final String? hint;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: p.textMuted)),
      DefaultTextStyle.merge(
        style: TextStyle(fontSize: strong ? 18 : 16, fontWeight: FontWeight.w800, color: strong ? p.brandText : p.textStrong),
        child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: value),
      ),
      if (hint != null) Text(hint!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, color: p.textFaint)),
    ]);
  }
}

class _PaymentChip extends StatelessWidget {
  const _PaymentChip({required this.payment, required this.selected, required this.onTap});

  final SalaryPayment payment;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final x = payment;
    final expected = x.expectedAmount;
    final used = expected == null || !expected.isPositive ? 0.0 : x.totals.planned.shareOf(expected).clamp(0.0, 1.0);
    return Semantics(
      selected: selected,
      button: true,
      child: Pressable(
        onTap: onTap,
        haptic: PressHaptic.selection,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 156,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? p.brandSoft : (p.isDark ? const Color(0x0DFFFFFF) : Colors.white),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? p.brandText : (p.isDark ? const Color(0x17FFFFFF) : p.divider), width: selected ? 1.5 : 1),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(context.weekday(x.expectedDate), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: p.textMuted))),
              ToneBadge(label: context.t(salaryPaymentStatusLabels[x.status] ?? x.status), tone: paymentTone(x.status)),
            ]),
            const SizedBox(height: 4),
            Text(context.shortDate(x.expectedDate), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
            _money(context, expected, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text)),
            const Spacer(),
            UsageBar(fraction: used, color: used >= 1 ? p.expense : MallyColors.brand500, height: 5),
            const SizedBox(height: 4),
            Text(context.t('متبقٍ {0}', [x.totals.remainingPlanned == null ? '—' : x.totals.remainingPlanned!.formatAbs()]), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: p.textMuted)),
          ]),
        ),
      ),
    );
  }
}

typedef _Form = Future<void> Function(Widget form);
typedef _Run = Future<void> Function(Future<void> Function() call, String done);

class _PaymentDetail extends StatelessWidget {
  const _PaymentDetail({super.key, required this.payment, required this.data, required this.form, required this.run});

  final SalaryPayment payment;
  final SalaryPlan data;
  final _Form form;
  final _Run run;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final x = payment;
    final repos = Repos.of(context);
    final periodLast = x.periodEnd == null ? null : DateTime(x.periodEnd!.year, x.periodEnd!.month, x.periodEnd!.day - 1);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GlassSurface(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('${context.t('قبض {0}', [context.weekday(x.expectedDate)])} ${context.longDate(x.expectedDate)}', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.textStrong)),
            ToneBadge(label: context.t(salaryPaymentStatusLabels[x.status] ?? x.status), tone: paymentTone(x.status)),
          ]),
          const SizedBox(height: 4),
          Text(
            [
              if (x.dateOverridden || x.scheduledDate != x.expectedDate) '${context.t('موعده في الجدول')} ${context.shortDate(x.scheduledDate)}',
              periodLast == null ? context.t('آخر قبض في الخطة') : '${context.t('يغطي حتى')} ${context.shortDate(periodLast)} ${context.t('(قبل القبض التالي)')}',
              if (x.fromEarlierSchedule) context.t('من جدول سابق'),
              ?x.note,
            ].join(' · '),
            style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (!x.fromEarlierSchedule) OutlinedButton.icon(onPressed: () => form(AdjustPaymentScreen(payment: x)), icon: const Icon(LucideIcons.calendarDays, size: 16), label: Text(context.t('تعديل الموعد/المبلغ'))),
            if (x.status != 'received')
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: p.income, foregroundColor: Colors.white),
                onPressed: () => form(ReceiveSalaryScreen(payment: x, schedule: data.schedule, candidates: data.incomeCandidates)),
                icon: const Icon(LucideIcons.check, size: 16),
                label: Text(context.t(x.status == 'partial' ? 'تسجيل الباقي' : 'تأكيد الاستلام')),
              ),
          ]),
        ]),
      ),
      const SizedBox(height: 10),
      FigureCard(title: context.t('الخطة (تقديرية)'), children: [
        FigureRow(label: context.t('المرتب المتوقع'), value: _money(context, x.expectedAmount)),
        FigureRow(label: context.t('− الخصومات'), value: MoneyText(x.totals.deductions)),
        FigureRow(label: context.t('− الالتزامات'), value: MoneyText(x.totals.obligations)),
        FigureRow(label: context.t('= المتبقي المتوقع'), strong: true, value: x.totals.remainingPlanned == null ? Text('—', style: TextStyle(color: p.textFaint)) : SignedMoney(x.totals.remainingPlanned!)),
      ]),
      const SizedBox(height: 10),
      FigureCard(title: context.t('الفعلي (عمليات مسجلة)'), subtitle: context.t('من هذا القبض فقط — ليس إجمالي رصيد محافظك.'), children: [
        FigureRow(label: context.t('المستلم'), value: MoneyText(x.received)),
        FigureRow(label: context.t('− المدفوع'), value: MoneyText(x.totals.paid)),
        FigureRow(label: context.t('= المتبقي من المستلم'), strong: true, value: SignedMoney(x.totals.remainingActual)),
      ]),
      for (final r in x.receipts) ...[
        const SizedBox(height: 8),
        GlassSurface(
          padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
          child: Row(children: [
            Icon(LucideIcons.wallet, size: 17, color: p.income),
            const SizedBox(width: 8),
            Expanded(child: Text('${context.t('استلام')} ${context.shortDate(r.date)} ${context.t('في {0}', [r.walletName])}', style: TextStyle(fontSize: 13, color: p.text))),
            MoneyText(r.amount, style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong)),
            IconButton(
              tooltip: context.t('فك ربط هذا الدخل'),
              icon: Icon(LucideIcons.unlink, size: 17, color: p.textMuted),
              onPressed: () async {
                if (await confirmAction(context, title: context.t('فك ربط هذا الدخل'), message: context.t('فك الربط (يبقى الدخل مسجلاً)'), confirmLabel: context.t('فك الربط'))) {
                  await run(() => repos.salary.unlinkReceipt(x.scheduledDate, r.incomeTransactionId), context.mounted ? context.t('تم فك الربط — الدخل ما زال مسجلاً') : '');
                }
              },
            ),
          ]),
        ),
      ],
      PageHeading(context.t('خصومات القبض'), top: 16),
      if (x.deductions.isEmpty)
        _Empty(text: context.t('لا توجد خصومات على هذا القبض.'))
      else
        _Lines(lines: x.deductions, payment: x, data: data, form: form, run: run),
      PageHeading(context.t('التزامات مستحقة قبل القبض التالي'), top: 16),
      if (x.obligations.isEmpty)
        _Empty(text: context.t('لا توجد معاملات متكررة أو أقساط مستحقة في هذه الفترة.'))
      else
        _Lines(lines: x.obligations, payment: x, data: data, form: form, run: run),
      if (x.excluded.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('${context.t('غير محسوبة في الخطة:')} ${[for (final l in x.excluded) '${l.name} (${context.shortDate(l.dueDate)})'].join(context.t('، '))}', style: TextStyle(fontSize: 12, color: p.textMuted)),
        ),
      if (x.postponed.isNotEmpty) ...[
        const SizedBox(height: 10),
        GlassSurface(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(context.t('مؤجلة لقبض لاحق — غير محسوبة في هذا القبض'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.warning)),
            for (final l in x.postponed)
              Row(children: [
                Expanded(child: Text('${l.name}${l.detail == null ? '' : ' · ${l.detail}'} · ${context.t('إلى')} ${context.shortDate(l.postponedTo!)}', style: TextStyle(fontSize: 12, color: p.text))),
                _money(context, l.amount, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.textStrong)),
                TextButton(onPressed: () => run(() => repos.salary.undoPostpone(l.key), context.t('رجع «{0}» لموعده', [l.name])), child: Text(context.t('إلغاء التأجيل'))),
              ]),
          ]),
        ),
      ],
    ]);
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => GlassSurface(padding: const EdgeInsets.all(14), child: Text(text, style: TextStyle(fontSize: 13, color: context.palette.textMuted)));
}

class _Lines extends StatelessWidget {
  const _Lines({required this.lines, required this.payment, required this.data, required this.form, required this.run});

  final List<SalaryPlanLine> lines;
  final SalaryPayment payment;
  final SalaryPlan data;
  final _Form form;
  final _Run run;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GlassSurface(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        for (var i = 0; i < lines.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: p.isDark ? const Color(0x0FFFFFFF) : p.divider),
          _LineRow(line: lines[i], payment: payment, data: data, form: form, run: run),
        ],
      ]),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line, required this.payment, required this.data, required this.form, required this.run});

  final SalaryPlanLine line;
  final SalaryPayment payment;
  final SalaryPlan data;
  final _Form form;
  final _Run run;

  IconData get _icon => switch (line.source) {
        'credit_card' => LucideIcons.creditCard,
        'association' => LucideIcons.users,
        'debt' => LucideIcons.landmark,
        _ => line.recurringKind == 'transfer' ? LucideIcons.arrowLeftRight : (line.recurringId != null ? LucideIcons.repeat : LucideIcons.circleDollarSign),
      };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = line;
    final repos = Repos.of(context);
    final deduction = l.deductionId == null ? null : data.deductions.where((d) => d.id == l.deductionId).firstOrNull;
    final actions = <Widget>[];
    void obligation(String label, String url) {
      actions.add(TextButton(onPressed: () => openLink(context, url), child: Text(context.t(label))));
      if (l.postponable && payment.periodEnd != null) {
        actions.add(TextButton.icon(
          onPressed: () => run(() => repos.salary.postpone(payment.scheduledDate, l.key), context.t('اتأجل «{0}» للقبض التالي', [l.name])),
          icon: const Icon(LucideIcons.calendarClock, size: 15),
          label: Text(context.t('تأجيل')),
        ));
      }
      if (l.postponedFrom != null) {
        actions.add(TextButton.icon(onPressed: () => run(() => repos.salary.undoPostpone(l.key), context.t('رجع «{0}» لموعده', [l.name])), icon: const Icon(LucideIcons.undo2, size: 15), label: Text(context.t('إلغاء التأجيل'))));
      }
    }

    if (l.recurringId != null) {
      if (l.occurrenceId != null && (l.status == 'awaiting_confirmation' || l.status == 'failed')) {
        actions.add(FilledButton(
          style: FilledButton.styleFrom(backgroundColor: MallyColors.brand600, visualDensity: VisualDensity.compact),
          onPressed: () => run(() => repos.recurring.confirm(l.occurrenceId!), context.t('تم تسجيل العملية')),
          child: Text(context.t('تسجيل')),
        ));
      } else {
        actions.add(TextButton(onPressed: () => openLink(context, '/recurring-transactions?id=${l.recurringId}'), child: Text(context.t('المعاملة المتكررة'))));
      }
    } else if (l.source == 'credit_card') {
      obligation('البطاقة', '/credit-cards/${l.cardId}');
    } else if (l.source == 'association') {
      obligation('الجمعيات', l.associationId == null ? '/associations' : '/associations?association=${l.associationId}');
    } else if (l.source == 'debt') {
      obligation('الدين', '/debts?id=${l.debtId}');
    } else if (deduction != null) {
      if (l.status == 'paid') {
        actions.add(TextButton.icon(
          onPressed: () async {
            final ok = await confirmAction(
              context,
              title: context.t('إلغاء الدفع'),
              message: context.t(l.hasTransaction ? 'ستُحذف العملية المسجلة لهذا الخصم ويعود رصيد المحفظة كما كان.' : 'سيعود الخصم غير مدفوع.'),
              confirmLabel: context.t('إلغاء الدفع'),
            );
            if (ok && context.mounted) await run(() => repos.salary.undoDeductionPayment(deduction.id, l.dueDate), context.t('تم إلغاء الدفع'));
          },
          icon: const Icon(LucideIcons.undo2, size: 15),
          label: Text(context.t('إلغاء الدفع')),
        ));
      } else {
        if (deduction.kind == 'variable') actions.add(TextButton.icon(onPressed: () => form(VariableAmountScreen(line: l)), icon: const Icon(LucideIcons.pencil, size: 15), label: Text(context.t('المبلغ'))));
        if (deduction.active) {
          actions.add(FilledButton(
            style: FilledButton.styleFrom(backgroundColor: MallyColors.brand600, visualDensity: VisualDensity.compact),
            onPressed: () => form(PayDeductionScreen(line: l, deduction: deduction)),
            child: Text(context.t('دفع')),
          ));
        }
      }
    }

    final shown = l.paidAmount ?? l.amount;
    return Opacity(
      opacity: l.status == 'skipped' ? 0.6 : 1,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconTile(icon: _icon, background: p.neutralSoft, foreground: p.textMuted, size: 34, iconSize: 16, radius: 10),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(l.name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
                  ToneBadge(label: context.t(l.overdue && l.status == 'planned' ? 'متأخر' : salaryLineStatusLabels[l.status] ?? l.status), tone: lineTone(l)),
                  if (l.recurringId != null && l.source == 'deduction') ToneBadge(label: context.t('متكررة'), tone: Tone.brand),
                ]),
                Text(
                  [
                    l.onPaymentDate ? context.t('يوم القبض') : '${context.t('مستحق')} ${context.shortDate(l.dueDate)}',
                    if (l.postponedFrom != null) '${context.t('مؤجل من')} ${context.shortDate(l.postponedFrom!)}',
                    ?l.detail,
                    if (l.percent != null && l.deductionKind != 'fixed') '${Money.parse(l.percent!).value}%',
                  ].join(' · '),
                  style: TextStyle(fontSize: 12, color: p.textMuted),
                ),
                if (l.duplicateOf != null)
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text(context.t('قد يكون مكرراً مع خصم «{0}» — اربطهما حتى لا يُحسب مرتين.', [l.duplicateOf!]), style: TextStyle(fontSize: 11.5, color: p.warning))),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              _money(context, shown, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
              if (l.paidAmount != null && l.amount != null && l.paidAmount != l.amount)
                Text(l.amount!.formatAbs(), style: TextStyle(fontSize: 11, color: p.textFaint, decoration: TextDecoration.lineThrough)),
            ]),
          ]),
          if (actions.isNotEmpty) Align(alignment: AlignmentDirectional.centerEnd, child: Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: actions)),
        ]),
      ),
    );
  }
}

class _Deductions extends StatelessWidget {
  const _Deductions({required this.data, required this.form, required this.run});

  final SalaryPlan data;
  final _Form form;
  final _Run run;

  String _timing(BuildContext context, SalaryDeduction d) {
    if (d.recurringId != null) return context.t('حسب المعاملة المتكررة');
    if (d.timing == 'day_of_month') return context.t('يوم {0} {1}', [d.dayOfMonth ?? '', d.intervalMonths == 1 ? context.t('من كل شهر') : context.t('كل {0} أشهر', [d.intervalMonths])]);
    if (d.timing == 'once') return context.t('مرة واحدة · {0}', [context.shortDate(d.startDate)]);
    return context.t(deductionTimingLabels[d.timing] ?? d.timing);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final repos = Repos.of(context);
    if (data.deductions.isEmpty) {
      return GlassSurface(
        child: StateMessage(
          icon: LucideIcons.circleDollarSign,
          tone: StateTone.brand,
          title: context.t('لا توجد خصومات بعد'),
          description: context.t('أضف الإيجار، الادخار، أقساط القروض… وحدد من أي قبض تُخصم. لا يتغير أي رصيد حتى تؤكد الدفع.'),
          actionLabel: context.t('إضافة خصم'),
          onAction: () => form(DeductionFormScreen(recurring: data.recurring)),
        ),
      );
    }
    return GlassSurface(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        for (var i = 0; i < data.deductions.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: p.isDark ? const Color(0x0FFFFFFF) : p.divider),
          Builder(builder: (context) {
            final d = data.deductions[i];
            return Opacity(
              opacity: d.active ? 1 : 0.6,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 4, 8),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Text(d.name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
                        if (!d.active) ToneBadge(label: context.t('موقوف'), tone: Tone.neutral),
                        if (d.recurringName != null) ToneBadge(label: d.recurringName!, tone: Tone.brand),
                      ]),
                      Text([_timing(context, d), if (d.recurringId == null) context.t(deductionActionLabels[d.action] ?? d.action)].join(' · '), style: TextStyle(fontSize: 12, color: p.textMuted)),
                      Text(deductionAmountLabel(context, d), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.text)),
                    ]),
                  ),
                  PopupMenuButton<String>(
                    tooltip: context.t('خيارات'),
                    icon: Icon(LucideIcons.ellipsisVertical, color: p.textMuted),
                    onSelected: (v) async {
                      switch (v) {
                        case 'edit':
                          await form(DeductionFormScreen(item: d, recurring: data.recurring));
                        case 'toggle':
                          await run(() => repos.salary.setDeductionActive(d.id, !d.active), context.t(d.active ? 'تم إيقاف الخصم' : 'تم تفعيل الخصم'));
                        case 'delete':
                          if (await confirmAction(context, title: context.t('حذف الخصم'), message: context.t('سيُحذف «{0}» من الخطة. المصروفات والتحويلات التي سُجلت له تبقى كما هي.', [d.name]), confirmLabel: context.t('حذف')) &&
                              context.mounted) {
                            await run(() => repos.salary.deleteDeduction(d.id), context.t('تم حذف الخصم'));
                          }
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'edit', child: Text(context.t('تعديل'))),
                      PopupMenuItem(value: 'toggle', child: Text(context.t(d.active ? 'إيقاف' : 'تفعيل'))),
                      PopupMenuItem(value: 'delete', child: Text(context.t('حذف'), style: TextStyle(color: p.expense))),
                    ],
                  ),
                ]),
              ),
            );
          }),
        ],
      ]),
    );
  }
}

/// «15,000.00» · «10% من المرتب» · «حوالي 500.00» (shared deductionAmountLabel).
String deductionAmountLabel(BuildContext context, SalaryDeduction d) {
  String pct() => Money.parse(d.percent ?? '0').value.toString();
  if (d.recurringId != null) return d.recurringAmount?.formatAbs() ?? '—';
  if (d.kind == 'percent_gross') return context.t('{0}% من المرتب', [pct()]);
  if (d.kind == 'percent_net') return context.t('{0}% من الصافي', [pct()]);
  if (d.kind == 'variable') return d.amount == null ? context.t('يُحدد كل مرة') : context.t('حوالي {0}', [d.amount!.formatAbs()]);
  return d.amount?.formatAbs() ?? '—';
}

class _Recurring extends StatelessWidget {
  const _Recurring({required this.items, required this.run});

  final List<SalaryRecurring> items;
  final _Run run;

  @override
  Widget build(BuildContext context) {
    final repos = Repos.of(context);
    final active = [for (final r in items) if (r.status != 'ended') r];
    if (active.isEmpty) {
      return GlassSurface(child: StateMessage(icon: LucideIcons.repeat, title: context.t('لا توجد مصروفات أو تحويلات متكررة'), description: context.t('الإيجار والاشتراكات والادخار الشهري تظهر هنا تلقائياً عند إضافتها كمعاملات متكررة.')));
    }
    return GlassSurface(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(children: [
        for (final r in active)
          ToggleRow(
            icon: r.kind == 'transfer' ? LucideIcons.arrowLeftRight : LucideIcons.repeat,
            title: r.name,
            subtitle: [
              '${r.amount.formatAbs()} · ${r.frequencyLabel}',
              if (r.nextDate != null) '${context.t('القادم')} ${context.shortDate(r.nextDate!)}',
              if (r.status == 'paused') context.t('متوقفة'),
              if (r.deductionName != null) context.t('مرتبطة بخصم «{0}» — تُحسب مرة واحدة', [r.deductionName!]),
            ].join(' · '),
            value: r.included,
            onChanged: r.deductionId != null ? null : (v) => run(() => repos.salary.setRecurringIncluded(r.id, v), context.t(v ? 'أصبحت ضمن الخطة' : 'لن تُحسب في الخطة')),
          ),
      ]),
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.schedule});

  final SalarySchedule schedule;

  @override
  Widget build(BuildContext context) {
    final s = schedule;
    return FigureCard(children: [
      FigureRow(label: context.t('التكرار'), value: Text(context.t(salaryFrequencyLabels[s.frequency] ?? s.frequency))),
      FigureRow(label: context.t('المواعيد'), value: Text(s.label, textAlign: TextAlign.end)),
      FigureRow(
        label: context.t('المبلغ'),
        value: Text(
            s.amountSource == 'income_plan'
                ? context.t('من تخطيط الدخل الشهري')
                : [for (final x in s.slots) '${x.day == null ? '' : '${context.t('يوم {0}:', [x.day!])} '}${x.amount?.formatAbs() ?? '—'}'].join(' · '),
            textAlign: TextAlign.end,
          ),
      ),
      FigureRow(label: context.t('في العطلات'), value: Text(context.t(salaryWeekendRuleLabels[s.weekendRule] ?? s.weekendRule), textAlign: TextAlign.end)),
      FigureRow(label: context.t('الجمعيات'), value: Text(context.t(salaryAssociationTimingLabels[s.associationTiming] ?? s.associationTiming), textAlign: TextAlign.end)),
      FigureRow(label: context.t('يصل إلى'), value: Text(s.walletName ?? context.t('تُحدد عند الاستلام'))),
    ]);
  }
}
