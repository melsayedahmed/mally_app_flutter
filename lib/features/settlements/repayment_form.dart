import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/api_client.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/settlements/settlements_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../../ui/widgets/money_text.dart';

/// Records a repayment: a loan coming back to me, or me paying a debt (an
/// installment loan's next installment by default). Resolves to a confirmation message.
Future<String?> showRepaymentForm(BuildContext context, Settlement settlement, {LoanInstallment? installment}) =>
    Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => _RepaymentForm(settlement: settlement, installment: installment)));

/// Corrects a payment already recorded (web «تعديل الدفعة»): its date, amount, wallet and notes.
Future<String?> showEditRepaymentForm(BuildContext context, Settlement settlement, Repayment repayment) =>
    Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => _RepaymentForm(settlement: settlement, editing: repayment)));

/// Pays an installment loan off early (`POST /api/debts/:id/settle`): the server works out what is owed.
Future<String?> showSettleLoanForm(BuildContext context, Settlement settlement) =>
    Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => _RepaymentForm(settlement: settlement, settle: true)));

class _RepaymentForm extends StatefulWidget {
  const _RepaymentForm({required this.settlement, this.installment, this.settle = false, this.editing});

  final Settlement settlement;

  /// A payment being corrected (null: a new one).
  final Repayment? editing;
  final LoanInstallment? installment;
  final bool settle;

  @override
  State<_RepaymentForm> createState() => _RepaymentFormState();
}

class _RepaymentFormState extends State<_RepaymentForm> {
  late final Settlement _s = widget.settlement;
  final _requestId = ApiClient.requestId();
  late final _amount = TextEditingController(text: (widget.editing?.amount ?? widget.installment?.remaining ?? _s.remaining).formatAbs().replaceAll(',', ''));
  late final _notes = TextEditingController(text: widget.editing?.notes ?? '');
  late DateTime _date = widget.editing?.date ?? DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  late int? _walletId = widget.editing != null ? widget.editing!.walletId : (_s.repaymentWalletId ?? _s.walletId);
  late bool _affects = widget.editing == null || widget.editing!.walletId != null;
  bool _waive = false;
  List<Wallet>? _wallets;
  Map<String, String> _errors = const {};
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;

  bool get _loan => _s.kind == SettlementKind.loan;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final list = await Repos.of(context).wallets.list();
      if (!mounted) return;
      setState(() {
        _wallets = [for (final w in list) if (w.isActive && !w.isCreditCard) w];
        if (!_wallets!.any((w) => w.id == _walletId)) _walletId = widget.editing?.walletId ?? _wallets!.firstOrNull?.id;
      });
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
    final errors = <String, String>{
      if (!widget.settle) 'amount': ?amountError(_amount.text),
      if ((_affects || widget.settle) && _walletId == null) 'walletId': 'اختر المحفظة',
    };
    if (errors.isEmpty && !widget.settle && widget.installment == null && widget.editing == null && Money.parse(_amount.text.trim()) > _s.remaining) errors['amount'] = 'المبلغ أكبر من المتبقي';
    if (errors.isNotEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() => _errors = errors);
    }
    FocusScope.of(context).unfocus();
    setState(() => _phase = ButtonPhase.loading);
    final repos = Repos.of(context);
    try {
      if (widget.settle) {
        await repos.settlements.settleLoan(_s.id, date: _date, walletId: _walletId!, waiveFutureInterest: _waive);
      } else if (widget.editing != null) {
        await repos.settlements.updateRepayment(_s.kind, _s.id, widget.editing!.id, RepaymentDraft(date: _date, amount: _amount.text.trim(), walletId: _walletId, affectsWallet: _affects, notes: _notes.text));
      } else {
        await repos.settlements.addRepayment(
          _s.kind,
          _s.id,
          RepaymentDraft(date: _date, amount: _amount.text.trim(), walletId: _walletId, affectsWallet: _affects, notes: _notes.text, installmentId: widget.installment?.id),
          requestId: _requestId,
        );
      }
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted) Navigator.of(context).pop(widget.settle ? 'تم سداد القرض' : widget.editing != null ? 'تم تعديل الدفعة' : (_loan ? 'تم تسجيل الاسترداد' : 'تم تسجيل السداد'));
    } on WriteFailure catch (e) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _phase = ButtonPhase.idle;
        _errors = e.fields;
        _formError = e.fields.isEmpty ? e.message : null;
      });
    }
  }

  String? _err(String key) => _errors[key] == null ? null : context.t(_errors[key]!);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final inst = widget.installment;
    return FormPage(
      title: context.t(widget.settle ? 'سداد مبكر للقرض' : widget.editing != null ? 'تعديل الدفعة' : (_loan ? 'تسجيل استرداد' : 'تسجيل سداد')),
      saveLabel: context.t(widget.settle ? 'سداد القرض' : 'حفظ'),
      phase: _phase,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: _wallets == null ? null : _save,
      children: [
        GlassSurface(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Expanded(child: Text(_s.personName, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong))),
            Text('${context.t('المتبقي')} ', style: TextStyle(fontSize: 12.5, color: p.textMuted)),
            MoneyText(_s.remaining, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text)),
          ]),
        ),
        if (inst != null && !widget.settle) Padding(padding: const EdgeInsets.only(top: 10), child: Text(context.t('القسط {0} · {1}', [inst.number, context.longDate(inst.dueDate)]), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.brandText))),
        if (widget.settle)
          FormSection(child: Text(context.t('يحسب الخادم المتبقي من الأصل والفوائد والرسوم ويسجّل السداد من المحفظة المختارة.'), style: TextStyle(fontSize: 13, height: 1.6, color: p.textMuted)))
        else
          FormSection(child: MoneyField(label: context.t('المبلغ'), controller: _amount, large: true, error: _err('amount'))),
        FormSection(child: DateChoice(value: _date, error: _err('date'), lastDate: DateTime.now(), onChanged: (d) => setState(() => _date = d))),
        if (!_loan && !widget.settle)
          FormSection(
            child: GlassSurface(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: ToggleRow(icon: LucideIcons.wallet, title: context.t('دُفع من محفظة'), subtitle: context.t('أوقفه لتسجيل دفعة قديمة بدون تغيير الأرصدة'), value: _affects, onChanged: (v) => setState(() => _affects = v)),
            ),
          ),
        if ((_affects || _loan || widget.settle) && _wallets != null)
          FormSection(
            child: ChoiceGroup(label: context.t(_loan ? 'إلى محفظة' : 'من محفظة'), error: _err('walletId'), children: [
              for (final w in _wallets!) ChoicePill(label: w.name, dot: Color(w.color), selected: _walletId == w.id, onTap: () => setState(() => _walletId = w.id)),
            ]),
          ),
        if (widget.settle)
          FormSection(
            child: GlassSurface(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: ToggleRow(title: context.t('إسقاط الفوائد المستقبلية'), subtitle: context.t('إن كان العقد يسمح بإعفاء الفوائد عند السداد المبكر'), value: _waive, onChanged: (v) => setState(() => _waive = v)),
            ),
          ),
        if (!widget.settle) FormSection(child: MallyTextField(label: context.t('ملاحظات (اختياري)'), controller: _notes, maxLines: 2)),
      ],
    );
  }
}
