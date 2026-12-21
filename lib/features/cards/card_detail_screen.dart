import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/cards/cards_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';
import '../installments/plan_form_screen.dart';
import 'card_forms.dart';
import 'cards_screen.dart' show CardTile;
import 'statement_screen.dart';
import '../installments/installments_screen.dart' show openPlan;

/// The web's names (CreditCardDetailPage) for what the server lists; anything else is purchases.
const _obligationKinds = {'statement': 'كشف حساب', 'unbilled': 'مشتريات لم تُفوتر', 'installment': 'قسط', 'scheduled': 'قسط مستقبلي', 'opening': 'الرصيد السابق', 'initial': 'رصيد افتتاحي', 'purchase': 'مشتريات'};

/// One credit card (web CreditCardDetailPage on a phone): what is owed, the
/// limit and what is still available, the dues; record a purchase or a
/// payment; the purchases and payments (a payment can be reversed — kept in
/// the history — or deleted); settings, pausing, deleting.
class CardDetailScreen extends StatefulWidget {
  const CardDetailScreen({super.key, required this.id});

  final int id;

  @override
  State<CardDetailScreen> createState() => _CardDetailScreenState();
}

class _CardDetailScreenState extends State<CardDetailScreen> {
  CreditCard? _card;
  String? _error;
  String _tab = 'dues';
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
      final c = await _repos.cards.get(widget.id);
      if (mounted) setState(() => _card = c);
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e.code == 'NOT_FOUND' ? 'السجل غير موجود — ربما حُذف' : e.message);
    }
  }

  Future<void> _run(Future<void> Function() call, String done) async {
    try {
      await call();
      _repos.changed();
      if (mounted) showDone(context, context.t(done));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    }
  }

  Future<void> _menu(String action) async {
    final c = _card!;
    switch (action) {
      case 'edit':
        final m = await openCardForm(context, card: c);
        if (m != null && mounted) showDone(context, context.t(m));
      case 'pause':
        await _run(() => _repos.cards.setStatus(c.id, c.isActive ? 'disabled' : 'active'), c.isActive ? 'تم إيقاف البطاقة' : 'تم تفعيل البطاقة');
      case 'archive':
        await _run(() => _repos.cards.setStatus(c.id, 'archived'), 'تمت أرشفة البطاقة');
      case 'delete':
        final preview = await _repos.cards.deletePreview(c.id);
        if (!mounted) return;
        final ok = await confirmAction(
          context,
          title: context.t('حذف البطاقة'),
          message: context.t('ستختفي البطاقة من القوائم ويبقى سجلها ({0} مشتريات، {1} دفعات) ويمكن استرجاعها لاحقاً.', [preview['purchases'] ?? 0, preview['payments'] ?? 0]),
          confirmLabel: context.t('حذف'),
        );
        if (!ok || !mounted) return;
        try {
          await _repos.cards.delete(c.id);
          _repos.changed();
          if (!mounted) return;
          Navigator.of(context).pop();
          showDone(context, context.t('تم حذف البطاقة'));
        } on WriteFailure catch (e) {
          if (mounted) showProblem(context, context.t(e.message));
        }
    }
  }

  Future<void> _payment(CardCredit credit) async {
    final c = _card!;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: context.palette.isDark ? const Color(0xFF12161B) : Colors.white,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (credit.canReverse) SheetButton(icon: LucideIcons.undo2, label: sheet.t('التراجع عن السداد (يبقى في السجل)'), onTap: () => Navigator.of(sheet).pop('reverse')),
            if (!credit.canReverse && credit.reverseBlockedReason != null) Text(sheet.t(credit.reverseBlockedReason!), style: TextStyle(fontSize: 12.5, color: sheet.palette.textMuted)),
            const SizedBox(height: 10),
            SheetButton(icon: LucideIcons.trash2, label: sheet.t('حذف الدفعة نهائياً'), color: sheet.palette.expense, onTap: () => Navigator.of(sheet).pop('delete')),
          ]),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final ok = await confirmAction(
      context,
      title: context.t(choice == 'reverse' ? 'التراجع عن السداد' : 'حذف الدفعة'),
      message: context.t(choice == 'reverse' ? 'يعود المبلغ مستحقاً على البطاقة ويعود إلى المحفظة، ويبقى السداد في السجل كمُلغى.' : 'تُحذف الدفعة ويعود المبلغ إلى المحفظة ومستحقاً على البطاقة.'),
      confirmLabel: context.t(choice == 'reverse' ? 'تراجع' : 'حذف'),
    );
    if (!ok) return;
    await _run(() => choice == 'reverse' ? _repos.cards.reverseRepayment(c.id, credit.sourceId) : _repos.cards.deleteRepayment(c.id, credit.sourceId), choice == 'reverse' ? 'تم التراجع عن السداد' : 'تم حذف الدفعة');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = _card;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        title: Text(c?.name ?? context.t('البطاقة'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
        actions: [
          if (c != null)
            PopupMenuButton<String>(
              tooltip: context.t('خيارات'),
              icon: Icon(LucideIcons.ellipsisVertical, color: p.text),
              onSelected: _menu,
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(context.t('إعدادات البطاقة'))),
                PopupMenuItem(value: 'pause', child: Text(context.t(c.isActive ? 'إيقاف البطاقة' : 'تفعيل البطاقة'))),
                if (c.status != 'archived') PopupMenuItem(value: 'archive', child: Text(context.t('أرشفة'))),
                PopupMenuItem(value: 'delete', child: Text(context.t('حذف'), style: TextStyle(color: p.expense))),
              ],
            ),
        ],
      ),
      body: AmbientBackground(
        child: c == null
            ? Center(child: _error == null ? const CircularProgressIndicator(strokeWidth: 2.6) : Padding(padding: const EdgeInsets.all(20), child: StateMessage(icon: LucideIcons.fileX, tone: StateTone.error, title: context.t(_error!))))
            : RefreshIndicator(
                onRefresh: _load,
                color: p.brandText,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
                  children: [
                    CardTile(card: c, onTap: () {}),
                    if (c.isActive) ...[
                      const SizedBox(height: 14),
                      Row(children: [
                        Expanded(
                          child: SheetButton(
                            icon: LucideIcons.shoppingBag,
                            label: context.t('شراء'),
                            onTap: () async {
                              final m = await openCardPurchase(context, c);
                              if (m != null && context.mounted) showDone(context, context.t(m));
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SheetButton(
                            icon: LucideIcons.banknote,
                            label: context.t('سداد'),
                            color: MallyColors.brand600,
                            onTap: () async {
                              final m = await openCardPayment(context, c);
                              if (m != null && context.mounted) showDone(context, context.t(m));
                            },
                          ),
                        ),
                      ]),
                      const SizedBox(height: 10),
                      SheetButton(
                        icon: LucideIcons.calendarClock,
                        label: context.t('شراء بالتقسيط'),
                        onTap: () async {
                          final m = await openPlanForm(context, c);
                          if (m != null && context.mounted) showDone(context, context.t(m));
                        },
                      ),
                    ],
                    const SizedBox(height: 16),
                    Segmented<String>(options: [('dues', context.t('المستحقات')), ('purchases', context.t('المشتريات')), ('payments', context.t('المدفوعات')), ('statements', context.t('الكشوف'))], value: _tab, onChanged: (v) => setState(() => _tab = v)),
                    const SizedBox(height: 12),
                    switch (_tab) {
                      'purchases' => _purchases(context, c),
                      'payments' => _payments(context, c),
                      'statements' => _statements(context, c),
                      _ => _dues(context, c),
                    },
                  ],
                ),
              ),
      ),
    );
  }

  Widget _list(BuildContext context, List<Widget> rows, String empty) {
    final p = context.palette;
    if (rows.isEmpty) return GlassSurface(child: StateMessage(icon: LucideIcons.inbox, title: context.t(empty)));
    return GlassSurface(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[if (i > 0) Divider(height: 1, thickness: 1, indent: 14, endIndent: 14, color: p.isDark ? const Color(0x0FFFFFFF) : p.divider), rows[i]],
      ]),
    );
  }

  Widget _row(BuildContext context, {required String title, required String subtitle, required Widget trailing, VoidCallback? onTap, Color? subtitleColor}) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.text)),
                Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: subtitleColor ?? p.textMuted)),
              ]),
            ),
            trailing,
          ]),
        ),
      ),
    );
  }

  Widget _dues(BuildContext context, CreditCard c) {
    final p = context.palette;
    return _list(
      context,
      [
        for (final o in c.obligations)
          _row(
            context,
            title: context.t(_obligationKinds[o.kind] ?? 'مشتريات'),
            subtitle: '${context.longDate(o.dueDate)} · ${o.daysUntil < 0 ? context.t('متأخر') : context.t('بعد {0} يوم', [o.daysUntil])}',
            subtitleColor: o.daysUntil < 0 ? p.expense : null,
            trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              MoneyText(o.remaining, currency: c.currency, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
              if (o.paid.isPositive) Row(mainAxisSize: MainAxisSize.min, children: [Text('${context.t('مدفوع')} ', style: TextStyle(fontSize: 10.5, color: p.textMuted)), MoneyText(o.paid, currency: c.currency, style: TextStyle(fontSize: 10.5, color: p.textMuted))]),
            ]),
          ),
      ],
      'لا توجد مستحقات',
    );
  }

  Widget _purchases(BuildContext context, CreditCard c) {
    final p = context.palette;
    return _list(
      context,
      [
        for (final ch in c.charges)
          _row(
            context,
            title: ch.description ?? ch.categoryName ?? context.t('شراء'),
            subtitle: [context.shortDate(ch.date), ?ch.categoryName, if (ch.installmentPlanId != null) context.t('مقسّط')].join(' · '),
            onTap: ch.installmentPlanId == null ? null : () => openPlan(context, ch.installmentPlanId!),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              MoneyText(-ch.amount, signed: true, currency: c.currency, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text)),
              if (ch.isPurchase && !ch.locked)
                IconButton(
                  tooltip: context.t('حذف'),
                  icon: Icon(LucideIcons.trash2, size: 17, color: p.textFaint),
                  onPressed: () async {
                    final ok = await confirmAction(context, title: context.t('حذف الشراء'), message: context.t('يُحذف الشراء ويقل المستحق على البطاقة.'), confirmLabel: context.t('حذف'));
                    if (ok) await _run(() => _repos.cards.deletePurchase(c.id, ch.sourceId), 'تم حذف الشراء');
                  },
                ),
            ]),
          ),
      ],
      'لا توجد مشتريات',
    );
  }

  /// The card's statements, newest first: each opens with its charges and installments.
  Widget _statements(BuildContext context, CreditCard c) {
    final p = context.palette;
    return _list(
      context,
      [
        for (final st in c.statements)
          _row(
            context,
            title: context.t('كشف {0}', [context.shortDate(st.closingDate)]),
            subtitle: '${context.t('يستحق')} ${context.longDate(st.dueDate)}',
            onTap: () => openStatement(context, cardId: c.id, statementId: st.id, currency: c.currency),
            trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              MoneyText(st.total, currency: c.currency, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
              if (st.remaining.isPositive) Row(mainAxisSize: MainAxisSize.min, children: [Text('${context.t('المتبقي')} ', style: TextStyle(fontSize: 10.5, color: p.textMuted)), MoneyText(st.remaining, currency: c.currency, style: TextStyle(fontSize: 10.5, color: p.textMuted))]),
            ]),
          ),
      ],
      'لا توجد كشوف حساب بعد',
    );
  }

  Widget _payments(BuildContext context, CreditCard c) {
    final p = context.palette;
    return _list(
      context,
      [
        for (final cr in c.credits)
          _row(
            context,
            title: cr.fromWalletName == null ? context.t('سداد') : context.t('سداد من «{0}»', [cr.fromWalletName!]),
            subtitle: context.shortDate(cr.date),
            onTap: cr.isRepayment ? () => _payment(cr) : null,
            trailing: MoneyText(cr.amount, signed: true, currency: c.currency, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.income)),
          ),
      ],
      'لا توجد مدفوعات',
    );
  }
}
