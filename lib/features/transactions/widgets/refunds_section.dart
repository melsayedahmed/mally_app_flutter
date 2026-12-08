import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/mally_app.dart';
import '../../../core/api/api_client.dart';
import '../../../core/i18n/strings.dart';
import '../../../core/money/money.dart';
import '../../../core/theme/palette.dart';
import '../../../data/transactions/refunds.dart';
import '../../../data/transactions/transaction_models.dart';
import '../../../data/wallets/wallets_repository.dart';
import '../../../ui/widgets/choices.dart';
import '../../../ui/widgets/feedback.dart';
import '../../../ui/widgets/form_controls.dart';
import '../../../ui/widgets/form_page.dart';
import '../../../ui/widgets/money_field.dart';
import '../../../ui/widgets/money_text.dart';

/// An expense's refunds (P1·S11, as the web's refunds in the expense details): what was given back, what is left,
/// «تسجيل استرداد», and removing one. A refund is never income: spending falls by it in the month the money came.

class ExpenseRefundsSection extends StatefulWidget {
  const ExpenseRefundsSection({super.key, required this.record});

  final TxRecord record;

  @override
  State<ExpenseRefundsSection> createState() => _ExpenseRefundsSectionState();
}

class _ExpenseRefundsSectionState extends State<ExpenseRefundsSection> {
  ExpenseRefunds? _data;
  bool _busy = false;
  late final _repos = Repos.of(context);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  /// The demo has no refunds: the section says so, with nothing to press.
  late final bool _demo = _repos.refunds is UnavailableRefundsRepository;

  Future<void> _load() async {
    if (_demo) return;
    try {
      final data = await _repos.refunds.list(widget.record.id);
      if (mounted) setState(() => _data = data);
    } catch (_) {
      // An older server (or the demo) has no refunds: nothing is shown.
    }
  }

  Future<void> _add() async {
    final data = _data;
    if (data == null) return;
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => RefundFormScreen(record: widget.record, refunds: data)));
    if (saved == true && mounted) {
      showDone(context, context.t('تم تسجيل الاسترداد'));
      await _load();
    }
  }

  Future<void> _remove(ExpenseRefund r) async {
    final ok = await confirmAction(
      context,
      title: context.t('حذف الاسترداد'),
      message: context.t('سيُخصم {0} من رصيد «{1}» ويرجع إنفاق الشهر كما كان.', ['${r.amount.formatAbs()} ${r.currency == 'EGP' ? context.t('ج.م') : r.currency}', r.walletName]),
      confirmLabel: context.t('حذف'),
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await _repos.refunds.remove(r.id);
      _repos.changed();
      if (mounted) showDone(context, context.t('تم حذف الاسترداد'));
      await _load();
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_demo) return const RefundsUnavailableCard();
    final data = _data;
    if (data == null) return const SizedBox.shrink();
    return RefundsCard(data: data, currency: widget.record.currency, busy: _busy, onAdd: _add, onRemove: _remove);
  }
}

/// The section's content (no loading).
class RefundsCard extends StatelessWidget {
  const RefundsCard({super.key, required this.data, required this.currency, required this.onAdd, required this.onRemove, this.busy = false});

  final ExpenseRefunds data;
  final String currency;
  final VoidCallback onAdd;
  final ValueChanged<ExpenseRefund> onRemove;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final muted = TextStyle(fontSize: 12, height: 1.5, color: p.textMuted);
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: p.divider)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(context.t('الاستردادات'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong))),
          if (data.canRefund) TextButton.icon(onPressed: busy ? null : onAdd, icon: const Icon(LucideIcons.undo2, size: 16), label: Text(context.t('تسجيل استرداد'))),
        ]),
        if (data.notRefundable != null)
          Text(context.t(data.notRefundable!), style: muted)
        else if (data.refunds.isEmpty)
          Text(context.t('لو رجعت لك فلوس من المصروف ده (مرتجع أو إلغاء)، سجّلها كاسترداد: بتقلل مصروف الشهر اللي رجعت فيه، ومش بتتحسب دخل.'), style: muted)
        else ...[
          Wrap(spacing: 6, children: [
            Text(context.t('المسترد:'), style: muted),
            MoneyText(data.refunded, currency: currency, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.income)),
            Text('· ${context.t('المتبقي:')}', style: muted),
            MoneyText(data.remaining, currency: currency, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.text)),
          ]),
          for (final r in data.refunds)
            Row(children: [
              Expanded(
                child: Text([context.shortDate(r.date), r.walletName, ?r.instrumentName].join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: p.text)),
              ),
              MoneyText(r.amount, currency: r.currency, signed: true, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.income)),
              IconButton(tooltip: context.t('حذف الاسترداد'), onPressed: busy ? null : () => onRemove(r), icon: Icon(LucideIcons.trash2, size: 16, color: p.textMuted)),
            ]),
        ],
      ]),
    );
  }
}

/// The demo's refunds section: «الاسترداد غير متاح في وضع التجربة», nothing to press.
class RefundsUnavailableCard extends StatelessWidget {
  const RefundsUnavailableCard({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: p.divider)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(context.t('الاستردادات'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
        const SizedBox(height: 4),
        Text(context.t('الاسترداد غير متاح في وضع التجربة'), style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted)),
      ]),
    );
  }
}

/// Record a refund of [record]: the wallet the money came into (the expense's own by default), the day, the amount.
class RefundFormScreen extends StatefulWidget {
  const RefundFormScreen({super.key, required this.record, required this.refunds});

  final TxRecord record;
  final ExpenseRefunds refunds;

  @override
  State<RefundFormScreen> createState() => _RefundFormScreenState();
}

class _RefundFormScreenState extends State<RefundFormScreen> {
  late final _amount = TextEditingController(text: widget.refunds.remaining.value.toStringAsFixed(2));
  final _notes = TextEditingController();
  late DateTime _date = _today();
  late int _walletId = widget.record.walletId;
  List<Wallet>? _wallets;
  Map<String, String> _errors = const {};
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;
  final _requestId = ApiClient.requestId();

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    if (_date.isBefore(widget.record.date)) _date = widget.record.date;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final all = refundWallets(await Repos.of(context).wallets.list(), widget.record.currency);
        if (!mounted) return;
        setState(() {
          _wallets = all;
          if (!all.any((w) => w.id == _walletId) && all.isNotEmpty) _walletId = all.first.id;
        });
      } on WriteFailure catch (e) {
        if (mounted) setState(() => (_wallets = const [], _formError = e.message));
      }
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_phase != ButtonPhase.idle) return;
    final amountProblem = amountError(_amount.text);
    final problem = amountProblem ?? refundProblem(remaining: widget.refunds.remaining, expenseDate: widget.record.date, amount: Money.parse(_amount.text.replaceAll(',', '')), date: _date);
    if (problem != null) {
      HapticFeedback.mediumImpact();
      return setState(() => _errors = {problem.contains('تاريخ') ? 'date' : 'amount': problem});
    }
    FocusScope.of(context).unfocus();
    setState(() => (_phase = ButtonPhase.loading, _formError = null));
    final repos = Repos.of(context);
    try {
      await repos.refunds.create(widget.record.id, RefundInput(walletId: _walletId, date: _date, amount: _amount.text.replaceAll(',', ''), notes: _notes.text), requestId: _requestId);
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 320));
      if (mounted) Navigator.of(context).pop(true);
    } on WriteFailure catch (e) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() => (_phase = ButtonPhase.idle, _errors = e.fields, _formError = e.fields.isEmpty ? e.message : null));
    }
  }

  String? _err(String key) => _errors[key] == null ? null : context.t(_errors[key]!);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = widget.record;
    return FormPage(
      title: context.t('تسجيل استرداد'),
      saveLabel: context.t('حفظ'),
      phase: _phase,
      dirty: true,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: _wallets == null ? null : _save,
      children: [
        Text(context.t('استرداد من «{0}» — المتبقي منه {1}', [r.refName, '${widget.refunds.remaining.formatAbs()} ${r.currency == 'EGP' ? context.t('ج.م') : r.currency}']), style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted)),
        const SizedBox(height: 10),
        MoneyField(label: context.t('المبلغ'), controller: _amount, currency: r.currency, large: true, error: _err('amount'), onChanged: (_) => setState(() => _errors = const {})),
        FormSection(child: DateChoice(value: _date, firstDate: r.date, error: _err('date'), onChanged: (d) => setState(() => (_date = d, _errors = const {})))),
        if (_wallets != null)
          FormSection(
            child: ChoiceGroup(label: context.t('رجعت في محفظة'), error: _err('walletId'), children: [
              for (final w in _wallets!) ChoicePill(label: w.name, dot: Color(w.color), selected: _walletId == w.id, onTap: () => setState(() => _walletId = w.id)),
            ]),
          ),
        FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLines: 2, error: _err('notes'))),
        Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('بيقلل مصروف «{0}» في شهر الاسترداد، ومش بيتحسب دخل.', [r.refName]), style: TextStyle(fontSize: 12, color: p.textMuted))),
      ],
    );
  }
}
