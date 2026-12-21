import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/associations/associations_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';
import '../../ui/widgets/surfaces.dart';
import 'association_forms.dart';
import 'associations_screen.dart' show frequencyLabels;

/// One association (web AssociationDetail): what is paid and left, the next
/// step (pay the installment, or collect a turn that has come), your turns —
/// whole and half — over the periods, the payments (reversible) and the payouts.
class AssociationDetailScreen extends StatefulWidget {
  const AssociationDetailScreen({super.key, required this.id});

  final int id;

  @override
  State<AssociationDetailScreen> createState() => _AssociationDetailScreenState();
}

class _AssociationDetailScreenState extends State<AssociationDetailScreen> {
  Association? _a;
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
      final a = await _repos.associations.get(widget.id);
      if (mounted) setState(() => _a = a);
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e.code == 'NOT_FOUND' ? 'السجل غير موجود — ربما حُذف' : e.message);
    }
  }

  Future<void> _pay() async {
    final m = await openAssociationPay(context, _a!);
    if (m != null && mounted) showDone(context, context.t(m));
  }

  Future<void> _collect(AssociationTurn turn) async {
    final m = await openAssociationCollect(context, _a!, turn);
    if (m != null && mounted) showDone(context, context.t(m));
  }

  Future<void> _editPayment(AssociationPayment payment) async {
    final m = await openAssociationPaymentEdit(context, _a!, payment);
    if (m != null && mounted) showDone(context, context.t(m));
  }

  Future<void> _reverse(AssociationPayment payment) async {
    if (!payment.canReverse) {
      if (payment.reverseBlockedReason != null) showProblem(context, context.t(payment.reverseBlockedReason!));
      return;
    }
    final reason = await askReason(context, title: context.t('التراجع عن الدفعة'), message: context.t('تُعكس الدفعة ويعود مبلغها إلى المحفظة، وتبقى في السجل.'), confirmLabel: context.t('تراجع'));
    if (reason == null) return;
    try {
      await _repos.associations.reversePayment(widget.id, payment.id, reason: reason);
      _repos.changed();
      if (mounted) showDone(context, context.t('تم التراجع عن الدفعة'));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    }
  }

  Future<void> _delete() async {
    final ok = await confirmAction(context, title: context.t('حذف الجمعية'), message: context.t('تُحذف الجمعية بدفعاتها واستلاماتها، وتعود المحافظ كما كانت.'), confirmLabel: context.t('حذف'));
    if (!ok || !mounted) return;
    try {
      await _repos.associations.delete(widget.id);
      _repos.changed();
      if (!mounted) return;
      Navigator.of(context).pop();
      showDone(context, context.t('تم حذف الجمعية'));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final a = _a;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        title: Text(a?.name ?? context.t('الجمعية'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
        actions: a == null
            ? null
            : [
                IconButton(
                  tooltip: context.t('تعديل'),
                  icon: Icon(LucideIcons.pencil, size: 20, color: p.text),
                  onPressed: () async {
                    final m = await openAssociationForm(context, association: a);
                    if (m != null && context.mounted) showDone(context, context.t(m));
                  },
                ),
                IconButton(tooltip: context.t('حذف'), onPressed: _delete, icon: Icon(LucideIcons.trash2, size: 20, color: p.text)),
              ],
      ),
      body: AmbientBackground(
        child: a == null
            ? Center(child: _error == null ? const CircularProgressIndicator(strokeWidth: 2.6) : Padding(padding: const EdgeInsets.all(20), child: StateMessage(icon: LucideIcons.fileX, tone: StateTone.error, title: context.t(_error!))))
            : RefreshIndicator(
                onRefresh: _load,
                color: p.brandText,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
                  children: [
                    _hero(context, a),
                    const SizedBox(height: 18),
                    _title(context, 'أدوارك في القبض'),
                    const SizedBox(height: 8),
                    _turns(context, a),
                    const SizedBox(height: 18),
                    _title(context, 'الفترات'),
                    const SizedBox(height: 8),
                    _timeline(context, a),
                    const SizedBox(height: 18),
                    _title(context, 'الدفعات'),
                    const SizedBox(height: 8),
                    _payments(context, a),
                    if (a.payouts.isNotEmpty) ...[const SizedBox(height: 18), _title(context, 'ما قبضته'), const SizedBox(height: 8), _payouts(context, a)],
                  ],
                ),
              ),
      ),
    );
  }

  Widget _title(BuildContext context, String t) => Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Semantics(header: true, child: Text(context.t(t), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: context.palette.textStrong))));

  Widget _hero(BuildContext context, Association a) {
    final p = context.palette;
    final action = a.action;
    final collectTurn = action?.kind == 'collect' ? a.turns.where((t) => t.id == action!.turnId).firstOrNull : null;
    return HeroSurface(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${context.t(frequencyLabels[a.frequency] ?? a.frequency)} · ${context.t('{0} حصة', [a.shares])}${a.organizerName == null ? '' : ' · ${a.organizerName}'}', style: TextStyle(fontSize: 13, color: p.textMuted)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('باقي عليك'), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
              FittedBox(fit: BoxFit.scaleDown, child: MoneyText(a.remainingAmount, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: p.textStrong))),
            ]),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('باقي لك'), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
              FittedBox(fit: BoxFit.scaleDown, child: MoneyText(a.remainingToReceive, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: p.income))),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        UsageBar(fraction: (double.tryParse(a.progressPercent) ?? 0) / 100, color: p.brandText, semanticLabel: context.t('التقدم')),
        const SizedBox(height: 6),
        Row(children: [
          Text(context.t('القسط {0} من {1}', [a.currentInstallment, a.installmentsCount]), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
          const Spacer(),
          Text('${context.t('القسط')} ', style: TextStyle(fontSize: 12.5, color: p.textMuted)),
          MoneyText(a.installmentAmount, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.text)),
        ]),
        if (a.installmentsBehind > 0) Padding(padding: const EdgeInsets.only(top: 8), child: DotBadge(label: context.t('{0} أقساط متأخرة', [a.installmentsBehind]), background: p.expenseSoft, foreground: p.expense)),
        if (a.isActive && (collectTurn != null || a.next != null)) ...[
          const SizedBox(height: 14),
          Row(children: [
            if (a.next != null)
              Expanded(child: SheetButton(icon: LucideIcons.banknote, label: context.t('دفع القسط {0}', [a.next!.number]), color: collectTurn == null ? MallyColors.brand600 : null, onTap: _pay)),
            if (a.next != null && collectTurn != null) const SizedBox(width: 10),
            if (collectTurn != null) Expanded(child: SheetButton(icon: LucideIcons.gift, label: context.t('قبض الدور'), color: MallyColors.brand600, onTap: () => _collect(collectTurn))),
          ]),
        ],
      ]),
    );
  }

  Widget _turns(BuildContext context, Association a) {
    final p = context.palette;
    if (a.turns.isEmpty) return GlassSurface(child: StateMessage(icon: LucideIcons.calendarX, title: context.t('لم تُحدد أدوار القبض بعد'), description: context.t('حددها من «تعديل».')));
    return GlassSurface(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        for (var i = 0; i < a.turns.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, indent: 14, endIndent: 14, color: p.isDark ? const Color(0x0FFFFFFF) : p.divider),
          Builder(builder: (context) {
            final t = a.turns[i];
            return InkWell(
              onTap: a.isActive && !t.collected ? () => _collect(t) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: t.collected ? p.incomeSoft : p.brandSoft, borderRadius: BorderRadius.circular(12)),
                    child: Icon(t.collected ? LucideIcons.check : (t.isHalf ? LucideIcons.circleDashed : LucideIcons.gift), size: 18, color: t.collected ? p.income : p.brandText),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(context.t(t.label), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.text)),
                      Text([if (t.periodLabel != null) context.t(t.periodLabel!), if (t.date != null) context.longDate(t.date!)].join(' · '), style: TextStyle(fontSize: 12, color: p.textMuted)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    MoneyText(t.amount, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: t.collected ? p.income : p.textStrong)),
                    if (t.received.isPositive && !t.collected) Row(mainAxisSize: MainAxisSize.min, children: [Text('${context.t('قُبض')} ', style: TextStyle(fontSize: 10.5, color: p.textMuted)), MoneyText(t.received, style: TextStyle(fontSize: 10.5, color: p.textMuted))]),
                  ]),
                ]),
              ),
            );
          }),
        ],
      ]),
    );
  }

  Widget _timeline(BuildContext context, Association a) {
    final p = context.palette;
    return GlassSurface(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final period in a.timeline)
            Tooltip(
              message: '${context.t(period.label)} · ${context.longDate(period.start)}${period.turnLabel == null ? '' : ' · ${context.t(period.turnLabel!)}'}',
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: switch (period.paymentStatus) {
                    'paid' || 'prior' => p.incomeSoft,
                    'partial' => p.warningSoft,
                    _ => p.isDark ? const Color(0x0AFFFFFF) : p.background,
                  },
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: period.isCurrent ? MallyColors.brand500 : (period.isTurn ? MallyColors.amber500 : (p.isDark ? const Color(0x14FFFFFF) : p.divider)), width: period.isCurrent || period.isTurn ? 2 : 1),
                ),
                child: period.isTurn ? Icon(LucideIcons.gift, size: 17, color: MallyColors.amber500) : Text('${period.number}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _payments(BuildContext context, Association a) {
    final p = context.palette;
    if (a.payments.isEmpty) return GlassSurface(child: StateMessage(icon: LucideIcons.receipt, title: context.t('لا توجد دفعات مسجلة في التطبيق')));
    return GlassSurface(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        for (var i = 0; i < a.payments.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, indent: 14, endIndent: 14, color: p.isDark ? const Color(0x0FFFFFFF) : p.divider),
          Builder(builder: (context) {
            final pay = a.payments.reversed.elementAt(i);
            return InkWell(
              onTap: pay.reversed ? null : () => _reverse(pay),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(context.t('القسط {0}', [pay.installmentNumber]), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: pay.reversed ? p.textFaint : p.text, decoration: pay.reversed ? TextDecoration.lineThrough : null)),
                      Text([context.longDate(pay.date), ?pay.walletName, if (pay.reversed) context.t('مُلغاة')].join(' · '), style: TextStyle(fontSize: 12, color: p.textMuted)),
                    ]),
                  ),
                  MoneyText(pay.amount, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: pay.reversed ? p.textFaint : p.textStrong)),
                  if (!pay.reversed) IconButton(tooltip: context.t('تعديل الدفعة'), onPressed: () => _editPayment(pay), icon: Icon(LucideIcons.pencil, size: 17, color: p.textFaint)),
                ]),
              ),
            );
          }),
        ],
      ]),
    );
  }

  Widget _payouts(BuildContext context, Association a) {
    final p = context.palette;
    return GlassSurface(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        for (final po in a.payouts)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Expanded(child: Text([context.longDate(po.date), ?po.walletName].join(' · '), style: TextStyle(fontSize: 13.5, color: p.text))),
              MoneyText(po.amount, signed: true, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.income)),
            ]),
          ),
      ]),
    );
  }
}
