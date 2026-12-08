import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/mally_app.dart';
import '../../../core/i18n/strings.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/palette.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/transactions/transaction_writes.dart';
import '../../../data/wallets/wallets_repository.dart';
import '../../../ui/widgets/feedback.dart';
import '../../../ui/widgets/money_text.dart';
import '../../../ui/widgets/states.dart';
import '../tx_form_screen.dart';
import '../../wallets/instruments.dart' show instrumentLine;

/// A transfer's details (web TransferDetails): the two wallets, the amount,
/// the fee the server worked out and who paid it, a conversion's rate, notes —
/// with edit and delete. Read from the server first (`GET /api/transfers/:id`).
Future<void> showTransferDetails(BuildContext context, int id) {
  final p = context.palette;
  final load = Repos.of(context).writes.getTransfer(id);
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
      child: FutureBuilder<Transfer>(
        future: load,
        builder: (sheet, snap) => AnimatedSwitcher(
          duration: sheet.motion(Motion.medium),
          child: switch (snap) {
            AsyncSnapshot(:final data?) => _TransferBody(transfer: data),
            AsyncSnapshot(:final error?) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                child: StateMessage(icon: LucideIcons.fileX, tone: StateTone.error, title: sheet.t(error is WriteFailure ? error.message : 'حدث خطأ غير متوقع')),
              ),
            _ => const Padding(padding: EdgeInsets.fromLTRB(20, 8, 20, 32), child: Shimmer(child: SkeletonBox(height: 220, radius: 20))),
          },
        ),
      ),
    ),
  );
}

class _TransferBody extends StatelessWidget {
  const _TransferBody({required this.transfer});

  final Transfer transfer;

  Future<void> _edit(BuildContext context) async {
    final navigator = Navigator.of(context);
    final root = navigator.context;
    navigator.pop();
    final message = await openTxForm(root, transfer: transfer);
    if (message != null && root.mounted) showDone(root, root.t(message));
  }

  Future<void> _delete(BuildContext context) async {
    final t = transfer;
    final ok = await confirmAction(
      context,
      title: context.t('حذف التحويل'),
      message: context.t('سيعود المبلغ من «{0}» إلى «{1}»، وتُحذف رسومه إن وجدت.', [t.toWalletName, t.fromWalletName]),
      confirmLabel: context.t('حذف'),
    );
    if (!ok || !context.mounted) return;
    final repos = Repos.of(context);
    final navigator = Navigator.of(context);
    final root = navigator.context;
    try {
      await repos.writes.deleteTransfer(t.id);
      repos.changed();
      navigator.pop();
      if (root.mounted) showDone(root, root.t('تم حذف التحويل'));
    } on WriteFailure catch (e) {
      if (context.mounted) showProblem(context, context.t(e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = transfer;
    final muted = TextStyle(fontSize: 12.5, color: p.textMuted);
    // Each side's wallet, and the payment instrument used on that side (when one).
    Widget wallet(String label, String name, String? instrument) => Expanded(
          child: Column(
            children: [
              Text(context.t(label), style: muted),
              const SizedBox(height: 2),
              Text(name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
              if (instrumentLine(context, instrument) case final line?) Text(line, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: muted),
            ],
          ),
        );
    Widget row(String label, Widget value) => Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.isDark ? const Color(0x0FFFFFFF) : p.divider))),
          child: Row(children: [Text(context.t(label), style: TextStyle(fontSize: 13.5, color: p.textMuted)), const SizedBox(width: 16), Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: value))]),
        );
    final valueStyle = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.text);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(context.t('تفاصيل التحويل'), textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong))),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
            decoration: BoxDecoration(color: p.isDark ? const Color(0x0AFFFFFF) : p.background, borderRadius: BorderRadius.circular(20), border: Border.all(color: p.isDark ? const Color(0x14FFFFFF) : p.divider)),
            child: Column(
              children: [
                FittedBox(fit: BoxFit.scaleDown, child: MoneyText(t.amount, currency: t.fromCurrency, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: p.textStrong))),
                if (t.toAmount != null) ...[
                  const SizedBox(height: 2),
                  Row(mainAxisSize: MainAxisSize.min, children: [Text('${context.t('وصل')} ', style: muted), MoneyText(t.toAmount!, currency: t.toCurrency, style: muted.copyWith(fontWeight: FontWeight.w700))]),
                ],
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    wallet('من', t.fromWalletName, t.fromInstrumentName),
                    Padding(padding: const EdgeInsets.only(top: 10), child: Icon(Directionality.of(context) == TextDirection.rtl ? LucideIcons.arrowLeft : LucideIcons.arrowRight, size: 20, color: p.brandText)),
                    wallet('إلى', t.toWalletName, t.toInstrumentName),
                  ],
                ),
                const SizedBox(height: 10),
                Text('${context.weekday(t.date)} · ${context.longDate(t.date)}', style: muted),
              ],
            ),
          ),
          const SizedBox(height: 8),
          row(
            'الرسوم',
            t.feeAmount.isPositive
                ? Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    MoneyText(t.feeAmount, currency: t.feePayer == 'destination' ? t.toCurrency : t.fromCurrency, style: valueStyle),
                    Text(context.t(t.feePayer == 'destination' ? '· على المحفظة المستلمة' : '· على المحفظة المرسلة'), style: muted),
                  ])
                : Text(context.t(t.applyFee ? 'بدون رسوم' : 'لم تُطبق الرسوم'), style: valueStyle),
          ),
          if (t.exchangeRate != null) row('سعر الصرف', Text('${t.exchangeRate} ${t.rateBase ?? ''}/${t.rateQuote ?? ''}', textDirection: TextDirection.ltr, style: valueStyle)),
          row('ملاحظات', Text(t.notes ?? '—', textAlign: TextAlign.end, style: valueStyle)),
          row('تاريخ التسجيل', Text(context.timestamp(t.createdAt), style: valueStyle.copyWith(fontSize: 12.5))),
          const SizedBox(height: 18),
          // A merge's transfer (P1·S8) is changed or removed only by undoing the merge, from the account's screen.
          if (t.consolidationId != null)
            Row(children: [
              Icon(LucideIcons.gitMerge, size: 16, color: context.palette.textMuted),
              const SizedBox(width: 6),
              Expanded(child: Text(context.t('تحويل دمج — يتعدّل أو يتحذف بالتراجع عن الدمج فقط'), style: muted)),
            ])
          else
            Row(
              children: [
                Expanded(child: SheetButton(icon: LucideIcons.trash2, label: context.t('حذف'), onTap: () => _delete(context))),
                const SizedBox(width: 10),
                Expanded(child: SheetButton(icon: LucideIcons.pencil, label: context.t('تعديل'), color: MallyColors.brand600, onTap: () => _edit(context))),
              ],
            ),
        ],
      ),
    );
  }
}
