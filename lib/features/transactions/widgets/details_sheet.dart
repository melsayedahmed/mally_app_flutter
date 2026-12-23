import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/mally_app.dart';
import '../../../core/i18n/strings.dart';
import '../../../core/money/money.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/palette.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/transactions/transaction_models.dart';
import '../../../data/transactions/transactions_repository.dart';
import '../../../ui/motion/pressable.dart';
import '../../../ui/widgets/money_text.dart';
import '../../../data/wallets/wallets_repository.dart';
import '../../../ui/widgets/feedback.dart';
import '../../../ui/widgets/states.dart';
import '../tx_form_screen.dart';
import 'refunds_section.dart';
import 'tx_row.dart';
import '../../../data/wallets/payment_instruments.dart' show InstrumentKind;

/// Why a linked record is managed elsewhere (web LINK_TEXT).
String _linkText(TxRecord r) => switch (r.linkedTo!) {
      TxLink.expenseFee => 'هذه رسوم عملية على مصروف وتُدار مع المصروف الأصلي: تتغير أو تُحذف معه.',
      TxLink.association => r.kind == TxKind.income ? 'هذا الدخل استلام من جمعية ويُدار من شاشة الجمعيات: حذف الاستلام يحذفه.' : 'هذا المصروف ناتج عن قسط جمعية ويُدار من شاشة الجمعيات.',
      TxLink.transfer => 'هذا المصروف رسوم تحويل ويُدار من شاشة التحويلات: يتغير أو يُحذف مع التحويل.',
      TxLink.certificate => 'هذا الدخل ناتج عن عائد شهادة بنكية ويُدار من شاشة الشهادات.',
      TxLink.freelance => 'هذا الدخل تحصيل من مشروع فريلانس ويُدار من شاشة الفريلانس: التراجع عن التحصيل يحذفه.',
      TxLink.installmentPlan => 'هذا المصروف جزء من خطة تقسيط على بطاقة ائتمان ويُدار من صفحة الخطة في البطاقات.',
      TxLink.debt => 'هذا المصروف فوائد ورسوم دفعة على قرض بالتقسيط ويُدار من صفحة الديون: يتغير أو يُحذف مع الدفعة.',
      TxLink.asset => 'هذا المصروف صيانة أو رسوم سداد على أصل ويُدار من صفحة الأصل: يُلغى مع السداد.',
    };

/// The details of an income or an expense (web TransactionDetailsModal), as a
/// bottom sheet. [record] is either at hand (from its list) or read first
/// (from the movements) — the sheet opens at once and shows it when it arrives.
Future<void> showTxDetails(BuildContext context, Future<TxRecord> record) {
  final p = context.palette;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: p.isDark ? const Color(0xFF12161B) : Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    sheetAnimationStyle: AnimationStyle(duration: context.motion(const Duration(milliseconds: 320)), curve: Motion.easeOutSoft, reverseDuration: context.motion(Motion.medium)),
    builder: (sheet) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.86),
      child: FutureBuilder<TxRecord>(
        future: record,
        builder: (sheet, snapshot) => AnimatedSwitcher(
          duration: sheet.motion(Motion.medium),
          child: switch (snapshot) {
            AsyncSnapshot(:final data?) => _Details(record: data),
            AsyncSnapshot(:final error?) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                child: StateMessage(
                  icon: LucideIcons.fileX,
                  tone: StateTone.error,
                  title: sheet.t(error is TransactionsLoadFailure ? error.message : 'حدث خطأ غير متوقع'),
                ),
              ),
            _ => const Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 32),
                child: Shimmer(child: Column(children: [SkeletonBox(height: 150, radius: 20), SizedBox(height: 14), SkeletonBox(height: 180, radius: 16)])),
              ),
          },
        ),
      ),
    ),
  );
}

class _Details extends StatelessWidget {
  const _Details({required this.record});

  final TxRecord record;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = record;
    final income = r.kind == TxKind.income;
    final kindColor = income ? p.income : p.expense;
    final transferFee = r.transferAmount != null;
    final muted = TextStyle(fontSize: 12, height: 1.5, color: p.textMuted);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(context.t(income ? 'تفاصيل الدخل' : 'تفاصيل المصروف'), textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong))),
          const SizedBox(height: 14),
          // What it is, then the amount, the day, and what it did to the wallet.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            decoration: BoxDecoration(color: p.isDark ? const Color(0x0AFFFFFF) : p.background, borderRadius: BorderRadius.circular(20), border: Border.all(color: p.isDark ? const Color(0x14FFFFFF) : p.divider)),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: income ? p.incomeSoft : p.expenseSoft, borderRadius: BorderRadius.circular(20)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [ColorDot(color: kindColor, size: 6), const SizedBox(width: 6), Text(context.t(income ? 'دخل' : 'مصروف'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: kindColor))],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (r.refColor != null) ...[ColorDot(color: Color(r.refColor!), size: 10), const SizedBox(width: 8)],
                    Flexible(child: Text(r.refLabel, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong))),
                  ],
                ),
                const SizedBox(height: 6),
                FittedBox(fit: BoxFit.scaleDown, child: MoneyText(r.outgoingTotal ?? r.amount, currency: r.currency, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: p.textStrong, letterSpacing: -0.6))),
                if (r.outgoingTotal != null) Text(context.t('إجمالي ما خرج من المحفظة'), style: muted),
                if (r.hasFee) Text(context.t('مبلغ المصروف (بدون الرسوم)'), style: muted),
                if (r.linkedTo == TxLink.expenseFee && r.parentAmount != null) FeeLine(parts: [context.t('رسوم على مصروف'), r.parentAmount!], color: p.textMuted, currency: r.currency),
                const SizedBox(height: 4),
                Text('${context.weekday(r.date)} · ${context.longDate(r.date)}', style: muted),
                const SizedBox(height: 6),
                Text(
                  context.t(income ? 'يزيد رصيد «{0}»' : 'يقلل رصيد «{0}»', [r.walletName]),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text),
                ),
              ],
            ),
          ),
          if (r.hasFee)
            _Breakdown(currency: r.currency, rows: [
              (context.t('مبلغ المصروف'), r.amount),
              (context.t('رسوم العملية (مصروف منفصل)'), r.feeAmount!),
              (context.t('إجمالي الخصم من المحفظة'), r.amount + r.feeAmount!),
            ]),
          if (transferFee)
            _Breakdown(currency: r.currency, rows: [
              (context.t('مبلغ التحويل'), r.transferAmount!),
              (context.t('رسوم التحويل (المصروف المحتسب)'), r.amount),
              if (r.outgoingTotal != null) (context.t('إجمالي الخارج'), r.outgoingTotal!),
            ]),
          const SizedBox(height: 8),
          _Field(
            label: context.t(income ? 'مصدر الدخل' : 'التصنيف'),
            child: Row(mainAxisSize: MainAxisSize.min, children: [if (r.refColor != null) ...[ColorDot(color: Color(r.refColor!)), const SizedBox(width: 6)], Flexible(child: Text(r.refName))]),
          ),
          _Field(label: context.t('المحفظة'), child: Text(r.walletName)),
          // Paid in another currency (server 0142): what was paid and the bank's rate; the amount is the wallet's.
          if (r.paidInOtherCurrency)
            _Field(
              label: context.t('المبلغ الأصلي'),
              child: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: [
                MoneyText(r.originalAmount!, currency: r.originalCurrency!),
                Text(' × ${r.originalRate}', style: TextStyle(color: p.textMuted)),
              ]),
            ),
          // How it was paid or received: a record made without one (every older record) says so.
          _Field(
            label: context.t('وسيلة الدفع'),
            child: r.instrumentName == null
                ? Text(context.t('بدون وسيلة دفع'), style: TextStyle(color: context.palette.textFaint))
                : Text([r.instrumentName!, if (r.instrumentKind != null) context.t(InstrumentKind.fromApi(r.instrumentKind).label)].join(' · ')),
          ),
          _Field(
            label: context.t('الوسوم'),
            child: r.tags.isEmpty ? Text(context.t('بدون وسوم'), style: TextStyle(color: p.textFaint)) : TagList(tags: r.tags),
          ),
          _Field(label: context.t('ملاحظات'), child: Text(r.notes ?? r.description ?? '—')),
          _Field(label: context.t('تاريخ التسجيل'), child: Text(context.timestamp(r.createdAt), style: const TextStyle(fontSize: 12.5))),
          if (r.updatedAt != r.createdAt) _Field(label: context.t('آخر تعديل'), last: true, child: Text(context.timestamp(r.updatedAt), style: const TextStyle(fontSize: 12.5))),
          // Refunds of an ordinary expense (P1·S11): what came back, and recording one.
          if (!income && r.linkedTo == null) ExpenseRefundsSection(key: ValueKey('refunds-${r.id}'), record: r),
          if (r.linkedTo != null)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: p.warningSoft, borderRadius: BorderRadius.circular(14)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(padding: const EdgeInsets.only(top: 2), child: Icon(LucideIcons.lock, size: 14, color: p.warning)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(context.t(_linkText(r)), style: TextStyle(fontSize: 12, height: 1.6, color: p.warning))),
                ],
              ),
            )
          else ...[
            // Editing and deleting come with the forms (next phase).
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(child: _SheetButton(icon: LucideIcons.trash2, label: context.t('حذف'), onTap: () => _delete(context))),
                const SizedBox(width: 10),
                Expanded(child: _SheetButton(icon: LucideIcons.pencil, label: context.t('تعديل'), primary: true, onTap: () => _edit(context))),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Edit: the sheet closes and the form opens on the record.
  Future<void> _edit(BuildContext context) async {
    final navigator = Navigator.of(context);
    final root = navigator.context;
    navigator.pop();
    final message = await openTxForm(root, record: record);
    if (message != null && root.mounted) showDone(root, root.t(message));
  }

  /// Delete, after saying what it does to the wallet (web ConfirmDialog + deleteHint).
  Future<void> _delete(BuildContext context) async {
    final r = record;
    final income = r.kind == TxKind.income;
    final ok = await confirmAction(
      context,
      title: context.t(income ? 'حذف الدخل' : 'حذف المصروف'),
      message: '${context.t('سيتم حذف عملية بمبلغ {0} بتاريخ {1} ({2}).', ['${r.amount.formatAbs()} ${r.currency == 'EGP' ? context.t('ج.م') : r.currency}', context.longDate(r.date), r.refName])}\n'
          '${context.t(income ? 'سيقل رصيد المحفظة بنفس المبلغ وتتحدث إجماليات الدخل والادخار فوراً.' : 'سيعود المبلغ إلى رصيد المحفظة وتتحدث إجماليات المصروفات والميزانية فوراً.')}',
      confirmLabel: context.t('حذف'),
    );
    if (!ok || !context.mounted) return;
    final repos = Repos.of(context);
    final navigator = Navigator.of(context);
    final root = navigator.context;
    try {
      await repos.writes.deleteTx(r.kind, r.id);
      repos.changed();
      navigator.pop();
      if (root.mounted) showDone(root, root.t(income ? 'تم حذف الدخل' : 'تم حذف المصروف'));
    } on WriteFailure catch (e) {
      if (context.mounted) showProblem(context, context.t(e.message));
    }
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.rows, required this.currency});

  final List<(String, Money)> rows;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: p.isDark ? const Color(0x14FFFFFF) : p.divider)),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              constraints: const BoxConstraints(minHeight: 44),
              decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: p.isDark ? const Color(0x0FFFFFFF) : p.divider))),
              child: Row(
                children: [
                  Expanded(child: Text(rows[i].$1, style: TextStyle(fontSize: 13, color: p.textMuted))),
                  MoneyText(rows[i].$2, currency: currency, style: TextStyle(fontSize: 13.5, fontWeight: i == 0 ? FontWeight.w600 : FontWeight.w800, color: p.text)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A label on the start side, its value on the end side (web Row of the details list).
class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child, this.last = false});

  final String label;
  final Widget child;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: p.isDark ? const Color(0x0FFFFFFF) : p.divider))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 13.5, color: p.textMuted)),
          const SizedBox(width: 16),
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: DefaultTextStyle.merge(textAlign: TextAlign.end, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.text), child: child),
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetButton extends StatelessWidget {
  const _SheetButton({required this.icon, required this.label, required this.onTap, this.primary = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fg = primary ? Colors.white : p.text;
    return Pressable(
      onTap: onTap,
      haptic: PressHaptic.light,
      semanticLabel: label,
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: primary ? null : (p.isDark ? const Color(0x0DFFFFFF) : p.background),
          gradient: primary ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [MallyColors.brand500, MallyColors.brand700]) : null,
          borderRadius: BorderRadius.circular(16),
          border: primary ? null : Border.all(color: p.isDark ? const Color(0x17FFFFFF) : p.divider),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [Icon(icon, size: 17, color: fg), const SizedBox(width: 8), ExcludeSemantics(child: Text(label, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: fg)))],
        ),
      ),
    );
  }
}
