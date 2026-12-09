import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/recurring/recurring_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../recurring/recurring_screens.dart' show openRecurring, recurrenceLabel;
import '../wealth/kit.dart' show moneyLabel;

/// «إعدادات المحفظة» (the web's WalletSettingsCard): the wallet's settings at a glance on its page — type, status,
/// when following it started, savings, the transfer-fee rule on transfers from it, notes and the recurring schedules
/// on it — with «تعديل» opening the same form. A credit card's wallet is managed from its card.
class WalletSettingsSection extends StatefulWidget {
  const WalletSettingsSection({super.key, required this.wallet, required this.onEdit});

  final Wallet wallet;
  final VoidCallback? onEdit;

  @override
  State<WalletSettingsSection> createState() => _WalletSettingsSectionState();
}

class _WalletSettingsSectionState extends State<WalletSettingsSection> {
  List<Recurring>? _schedules;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final all = await Repos.of(context).recurring.list();
      final id = widget.wallet.id;
      if (mounted) setState(() => _schedules = [for (final r in all) if (r.status != 'ended' && (r.walletId == id || r.toWalletId == id)) r]);
    } catch (_) {
      if (mounted) setState(() => _schedules = const []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final w = widget.wallet;
    final label = TextStyle(fontSize: 12.5, color: p.textMuted);
    final value = TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.text);
    Widget row(String name, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.t(name), style: label),
            const SizedBox(width: 12),
            Expanded(child: Text(text, textAlign: TextAlign.end, style: value)),
          ]),
        );
    final fee = walletFeeSummary(context, w.fee, w.currency);
    final status = switch (w.status) { 'archived' => 'مؤرشفة', 'inactive' => 'غير نشطة', _ => 'نشطة' };
    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(LucideIcons.settings2, size: 17, color: p.textMuted),
          const SizedBox(width: 8),
          Expanded(child: Text(context.t('إعدادات المحفظة'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong))),
          if (widget.onEdit != null) TextButton.icon(onPressed: widget.onEdit, icon: const Icon(LucideIcons.pencil, size: 15), label: Text(context.t('تعديل'))),
        ]),
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (w.isCreditCard)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(context.t('محفظة بطاقة ائتمان — الاسم والحالة والحد من صفحة البطاقة.'), style: label),
              ),
            row('النوع', '${context.t(w.type.label)} · ${w.currency}'),
            row('الحالة', context.t(status)),
            row('بداية المتابعة', context.longDate(w.openingDate)),
            row('محفظة ادخار', context.t(w.isSavings ? 'نعم' : 'لا')),
            if (!w.isCreditCard) row('رسوم التحويل منها', fee ?? context.t('بدون رسوم')),
            if (w.notes != null && w.notes!.trim().isNotEmpty) row('ملاحظات', w.notes!.trim()),
            const Divider(height: 18),
            Row(children: [
              Icon(LucideIcons.repeat, size: 14, color: p.textMuted),
              const SizedBox(width: 6),
              Expanded(child: Text(context.t('معاملات متكررة على هذه المحفظة'), style: label)),
            ]),
            const SizedBox(height: 4),
            if (_schedules == null)
              Text(context.t('جارٍ التحميل…'), style: label)
            else if (_schedules!.isEmpty)
              Text(context.t('لا توجد'), style: label)
            else
              for (final r in _schedules!)
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => openRecurring(context, r.id),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Expanded(
                        child: Text(
                          [r.name, recurrenceLabel(context, r.frequency, r.interval), if (r.status == 'paused') context.t('متوقفة')].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: value,
                        ),
                      ),
                      const SizedBox(width: 8),
                      MoneyText(r.kind == 'income' || r.toWalletId == w.id ? r.amount : -r.amount, currency: r.currency, signed: true, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.textStrong)),
                    ]),
                  ),
                ),
          ]),
        ),
      ]),
    );
  }
}

/// The web's transferFeeSummary: «1% من المبلغ · حد أدنى 5 ج.م · تُخصم من هذه المحفظة فوق المبلغ»; null without a fee.
String? walletFeeSummary(BuildContext context, WalletFeeRule f, String currency) {
  if (!f.enabled || f.method == null) return null;
  String money(String v) => moneyLabel(context, Money.parse(v), currency: currency);
  bool set(String? v) => v != null && v.trim().isNotEmpty;
  final parts = <String>[
    if (f.method == 'percentage' && set(f.percent)) context.t('{0}% من المبلغ', [_plain(f.percent!)]),
    if (f.method == 'per_unit' && set(f.perUnit) && set(f.unitAmount)) context.t('{0} لكل {1}', [money(f.perUnit!), money(f.unitAmount!)]),
    if (set(f.fixed) && !Money.parse(f.fixed!).isZero) f.method == 'fixed' ? money(f.fixed!) : context.t('+ {0} ثابتة', [money(f.fixed!)]),
    if (set(f.min)) context.t('حد أدنى {0}', [money(f.min!)]),
    if (set(f.max)) context.t('حد أقصى {0}', [money(f.max!)]),
    context.t(f.payer == 'source' ? 'تُخصم من هذه المحفظة فوق المبلغ' : 'تُخصم من المبلغ الواصل للمستلم'),
  ];
  return parts.join(' · ');
}

/// «1.50» → «1.5», «2.00» → «2».
String _plain(String v) => v.contains('.') ? v.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '') : v;
