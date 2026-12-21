import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/settlements/settlements_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';
import '../../ui/widgets/surfaces.dart';
import 'repayment_form.dart';
import 'settlement_form_screen.dart';

const _installmentStatus = {'upcoming': 'قادم', 'due': 'مستحق', 'partial': 'مدفوع جزئياً', 'paid': 'مدفوع', 'overdue': 'متأخر'};

/// One loan or debt (web SettlementDetail): what was lent or owed, how much
/// came back, what is left, each repayment — and for an installment loan its
/// schedule, the next installment and early settlement. Repay, edit, delete.
class SettlementDetailScreen extends StatefulWidget {
  const SettlementDetailScreen({super.key, required this.kind, required this.id});

  final SettlementKind kind;
  final int id;

  @override
  State<SettlementDetailScreen> createState() => _SettlementDetailScreenState();
}

class _SettlementDetailScreenState extends State<SettlementDetailScreen> {
  Settlement? _s;
  String? _error;
  late final _repos = Repos.of(context);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
      _repos.changes.addListener(_load);
    });
  }

  @override
  void dispose() {
    _repos.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await _repos.settlements.get(widget.kind, widget.id);
      if (mounted) setState(() => _s = s);
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e.code == 'NOT_FOUND' ? 'السجل غير موجود — ربما حُذف' : e.message);
    }
  }

  Future<void> _repay({LoanInstallment? installment}) async {
    final message = await showRepaymentForm(context, _s!, installment: installment);
    if (message != null && mounted) showDone(context, context.t(message));
  }

  Future<void> _settleEarly() async {
    final message = await showSettleLoanForm(context, _s!);
    if (message != null && mounted) showDone(context, context.t(message));
  }

  Future<void> _editRepayment(Repayment r) async {
    final message = await showEditRepaymentForm(context, _s!, r);
    if (message != null && mounted) showDone(context, context.t(message));
  }

  Future<void> _deleteRepayment(Repayment r) async {
    final ok = await confirmAction(context, title: context.t('حذف الدفعة'), message: context.t('ستُحذف الدفعة ويعود المتبقي كما كان، وتتعدل المحفظة.'), confirmLabel: context.t('حذف'));
    if (!ok || !mounted) return;
    try {
      await _repos.settlements.deleteRepayment(widget.kind, widget.id, r.id);
      _repos.changed();
      if (mounted) showDone(context, context.t('تم حذف الدفعة'));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    }
  }

  Future<void> _delete() async {
    final loan = widget.kind == SettlementKind.loan;
    final ok = await confirmAction(
      context,
      title: context.t(loan ? 'حذف السلفة' : 'حذف الدين'),
      message: context.t('ستُحذف مع دفعاتها، وتعود المحافظ كما كانت قبلها.'),
      confirmLabel: context.t('حذف'),
    );
    if (!ok || !mounted) return;
    try {
      await _repos.settlements.delete(widget.kind, widget.id);
      _repos.changed();
      if (!mounted) return;
      Navigator.of(context).pop();
      showDone(context, context.t(loan ? 'تم حذف السلفة' : 'تم حذف الدين'));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = _s;
    final loan = widget.kind == SettlementKind.loan;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        title: Text(s?.personName ?? context.t(loan ? 'السلفة' : 'الدين'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
        actions: s == null
            ? null
            : [
                IconButton(
                  tooltip: context.t('تعديل'),
                  onPressed: () async {
                    final message = await openSettlementForm(context, kind: widget.kind, settlement: s);
                    if (message != null && context.mounted) showDone(context, context.t(message));
                  },
                  icon: Icon(LucideIcons.pencil, size: 20, color: p.text),
                ),
                IconButton(tooltip: context.t('حذف'), onPressed: _delete, icon: Icon(LucideIcons.trash2, size: 20, color: p.text)),
              ],
      ),
      body: AmbientBackground(
        child: s == null
            ? Center(child: _error == null ? const CircularProgressIndicator(strokeWidth: 2.6) : Padding(padding: const EdgeInsets.all(20), child: StateMessage(icon: LucideIcons.fileX, tone: StateTone.error, title: context.t(_error!))))
            : RefreshIndicator(
                onRefresh: _load,
                color: p.brandText,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
                  children: [
                    _hero(context, s),
                    if (s.loan != null) ...[const SizedBox(height: 14), _loanCard(context, s)],
                    if (s.installments.isNotEmpty) ...[const SizedBox(height: 18), _title(context, 'جدول الأقساط'), const SizedBox(height: 8), _schedule(context, s)],
                    const SizedBox(height: 18),
                    _title(context, loan ? 'ما رُدّ' : 'الدفعات'),
                    const SizedBox(height: 8),
                    _repayments(context, s),
                    const SizedBox(height: 18),
                    _facts(context, s),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _title(BuildContext context, String t) => Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Semantics(header: true, child: Text(context.t(t), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: context.palette.textStrong))));

  Widget _hero(BuildContext context, Settlement s) {
    final p = context.palette;
    final loan = s.kind == SettlementKind.loan;
    return HeroSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(context.t('المتبقي'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.textMuted))),
            if (s.isOverdue) DotBadge(label: context.t('متأخر'), background: p.expenseSoft, foreground: p.expense) else if (!s.isOpen) DotBadge(label: context.t(loan ? 'تم الاسترداد' : 'تم السداد'), background: p.incomeSoft, foreground: p.income),
          ]),
          FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: MoneyText(s.remaining, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: p.textStrong))),
          const SizedBox(height: 10),
          UsageBar(fraction: s.principal.isZero ? 0 : s.settled.shareOf(s.principal), color: loan ? p.income : p.brandText, semanticLabel: context.t('ما تم سداده')),
          const SizedBox(height: 8),
          Row(children: [
            Text('${context.t(loan ? 'رُدّ' : 'سُدّد')} ', style: TextStyle(fontSize: 12.5, color: p.textMuted)),
            MoneyText(s.settled, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text)),
            Text(' ${context.t('من')} ', style: TextStyle(fontSize: 12.5, color: p.textMuted)),
            MoneyText(s.principal, style: TextStyle(fontSize: 12.5, color: p.textMuted)),
            const Spacer(),
            Text('${s.settledPercent}%', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.text)),
          ]),
          if (s.isOpen) ...[
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: SheetButton(
                  icon: LucideIcons.plus,
                  label: context.t(loan ? 'تسجيل استرداد' : (s.loan?.next != null ? 'دفع القسط القادم' : 'تسجيل سداد')),
                  color: MallyColors.brand600,
                  onTap: () => _repay(installment: s.installments.where((i) => i.status != 'paid').firstOrNull),
                ),
              ),
              if (s.debtType == DebtType.installment) ...[const SizedBox(width: 10), Expanded(child: SheetButton(label: context.t('سداد مبكر'), onTap: _settleEarly))],
            ]),
          ],
        ],
      ),
    );
  }

  Widget _loanCard(BuildContext context, Settlement s) {
    final p = context.palette;
    final l = s.loan!;
    Widget cell(String label, Widget v) => Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(context.t(label), style: TextStyle(fontSize: 11.5, color: p.textMuted)), FittedBox(fit: BoxFit.scaleDown, child: v)]));
    final style = TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong);
    return GlassSurface(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          cell('الأقساط', Text('${l.paidCount} / ${l.count}', textDirection: TextDirection.ltr, style: style)),
          cell('إجمالي العقد', MoneyText(l.contractTotal, style: style)),
          cell('متبقي العقد', MoneyText(l.contractRemaining, style: style)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          cell('الفوائد', MoneyText(l.totalInterest, style: style.copyWith(fontSize: 13))),
          cell('الرسوم', MoneyText(l.totalFees, style: style.copyWith(fontSize: 13))),
          cell('المتأخر', MoneyText(l.overdueAmount, style: style.copyWith(fontSize: 13, color: l.overdueAmount.isPositive ? p.expense : p.textStrong))),
        ]),
        if (l.next != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: p.brandSoft, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              Icon(LucideIcons.calendarClock, size: 18, color: p.brandText),
              const SizedBox(width: 8),
              Expanded(child: Text(context.t('القسط {0} · {1}', [l.next!.number, context.longDate(l.next!.dueDate)]), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.brandText))),
              MoneyText(l.next!.remaining, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.brandText)),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _schedule(BuildContext context, Settlement s) {
    final p = context.palette;
    return GlassSurface(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        for (var i = 0; i < s.installments.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, indent: 14, endIndent: 14, color: p.isDark ? const Color(0x0FFFFFFF) : p.divider),
          Builder(builder: (context) {
            final it = s.installments[i];
            final (bg, fg) = switch (it.status) {
              'paid' => (p.incomeSoft, p.income),
              'overdue' => (p.expenseSoft, p.expense),
              'partial' || 'due' => (p.warningSoft, p.warning),
              _ => (p.neutralSoft, p.textMuted),
            };
            return Pressable(
              onTap: it.status == 'paid' || !s.isOpen ? null : () => _repay(installment: it),
              scale: 0.985,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  Container(width: 30, height: 30, alignment: Alignment.center, decoration: BoxDecoration(color: bg, shape: BoxShape.circle), child: Text('${it.number}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: fg))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(context.longDate(it.dueDate), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
                      Text(context.t(_installmentStatus[it.status] ?? it.status), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    MoneyText(it.amount, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
                    if (it.status == 'partial') Row(mainAxisSize: MainAxisSize.min, children: [Text('${context.t('المتبقي')} ', style: TextStyle(fontSize: 10.5, color: p.textMuted)), MoneyText(it.remaining, style: TextStyle(fontSize: 10.5, color: p.textMuted))]),
                  ]),
                ]),
              ),
            );
          }),
        ],
      ]),
    );
  }

  Widget _repayments(BuildContext context, Settlement s) {
    final p = context.palette;
    if (s.repayments.isEmpty) return GlassSurface(child: StateMessage(icon: LucideIcons.receipt, title: context.t('لا توجد دفعات بعد')));
    return GlassSurface(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        for (var i = 0; i < s.repayments.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, indent: 14, endIndent: 14, color: p.isDark ? const Color(0x0FFFFFFF) : p.divider),
          Builder(builder: (context) {
            final r = s.repayments.reversed.elementAt(i);
            return ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 60),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 4, 8),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(context.longDate(r.date), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
                      Text([r.walletName ?? context.t('بدون محفظة'), ?r.notes].join(' · '), style: TextStyle(fontSize: 12, color: p.textMuted)),
                    ]),
                  ),
                  MoneyText(r.amount, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong)),
                  IconButton(tooltip: context.t('تعديل الدفعة'), onPressed: () => _editRepayment(r), icon: Icon(LucideIcons.pencil, size: 17, color: p.textFaint)),
                  IconButton(tooltip: context.t('حذف الدفعة'), onPressed: () => _deleteRepayment(r), icon: Icon(LucideIcons.trash2, size: 17, color: p.textFaint)),
                ]),
              ),
            );
          }),
        ],
      ]),
    );
  }

  Widget _facts(BuildContext context, Settlement s) {
    final p = context.palette;
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [Text(context.t(label), style: TextStyle(fontSize: 13.5, color: p.textMuted)), const SizedBox(width: 16), Expanded(child: Text(value, textAlign: TextAlign.end, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.text)))]),
        );
    return GlassSurface(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(children: [
        row('التاريخ', context.longDate(s.date)),
        row('المحفظة', s.affectsWallet ? (s.walletName ?? '—') : context.t('بدون تأثير على المحافظ')),
        if (s.dueDate != null) row('تاريخ الاستحقاق', context.longDate(s.dueDate!)),
        row('ملاحظات', s.notes ?? '—'),
      ]),
    );
  }
}
