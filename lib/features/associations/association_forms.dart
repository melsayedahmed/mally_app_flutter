import 'package:decimal/decimal.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/api_client.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/associations/associations_repository.dart';
import '../../data/wallets/payment_instruments.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../../ui/widgets/money_text.dart';

Future<String?> openAssociationForm(BuildContext context, {Association? association}) =>
    Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => _AssociationForm(association: association)));

Future<String?> openAssociationPay(BuildContext context, Association association) =>
    Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => _MoneyForm(association: association)));

/// Corrects a payment already recorded (web «تعديل الدفعة»).
Future<String?> openAssociationPaymentEdit(BuildContext context, Association association, AssociationPayment payment) =>
    Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => _MoneyForm(association: association, editing: payment)));

Future<String?> openAssociationCollect(BuildContext context, Association association, AssociationTurn turn) =>
    Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => _MoneyForm(association: association, turn: turn)));

const _shareChoices = ['0.5', '1', '1.5', '2', '2.5', '3'];

/// An association (web AssociationForm): its name, how often it pays, how many
/// shares you hold (half shares too — a half share has a half turn), the
/// contribution per share, the number of periods, when it started, how many
/// installments were already paid before tracking, and the period of each of
/// your turns. Every amount is the server's: the form only sends the terms.
class _AssociationForm extends StatefulWidget {
  const _AssociationForm({this.association});

  final Association? association;

  @override
  State<_AssociationForm> createState() => _AssociationFormState();
}

class _AssociationFormState extends State<_AssociationForm> {
  late final Association? _a = widget.association;
  late final _name = TextEditingController(text: _a?.name ?? '');
  late final _organizer = TextEditingController(text: _a?.organizerName ?? '');
  late final _shareAmount = TextEditingController(text: _a == null ? '' : _a.shareAmount.formatAbs().replaceAll(',', ''));
  late final _count = TextEditingController(text: '${_a?.installmentsCount ?? 10}');
  final _prior = TextEditingController(text: '0');
  late final _notes = TextEditingController(text: _a?.notes ?? '');
  late String _frequency = _a?.frequency ?? 'monthly';
  late String _shares = _a == null ? '1' : Decimal.parse(_a.shares).toString();
  late DateTime _start = _a?.startDate ?? DateTime(DateTime.now().year, DateTime.now().month, 1);
  late final List<int?> _turns = [for (final t in _a?.turns ?? const <AssociationTurn>[]) t.periodNumber];
  late int? _walletId = _a?.defaultWalletId;
  late final _day1 = TextEditingController(text: '${_a?.monthDay1 ?? 1}');
  late final _day2 = TextEditingController(text: '${_a?.monthDay2 ?? 15}');
  List<Wallet>? _wallets;
  Map<String, String> _errors = const {};
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _fitTurns();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final list = await Repos.of(context).wallets.list();
      if (!mounted) return;
      setState(() {
        _wallets = [for (final w in list) if (w.isActive && !w.isCreditCard) w];
        _walletId ??= _wallets!.firstOrNull?.id;
      });
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _organizer, _shareAmount, _count, _prior, _notes, _day1, _day2]) {
      c.dispose();
    }
    super.dispose();
  }

  /// One period per turn: as many turns as the shares give.
  void _fitTurns() {
    final n = turnsFor(_shares);
    while (_turns.length < n) {
      _turns.add(null);
    }
    while (_turns.length > n) {
      _turns.removeLast();
    }
  }

  void _touch() => setState(() {
        _dirty = true;
        _errors = const {};
        _formError = null;
      });

  Future<void> _save() async {
    if (_phase != ButtonPhase.idle) return;
    final count = int.tryParse(_count.text.trim());
    final errors = <String, String>{
      if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب',
      'shareAmount': ?amountError(_shareAmount.text),
      if (count == null || count < 2) 'installmentsCount': 'عدد الأقساط يجب أن يكون 2 على الأقل',
      if (_turns.any((t) => t != null && count != null && t > count)) 'collectionTurns': 'الدور خارج عدد الفترات',
    };
    if (errors.isNotEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() => _errors = errors);
    }
    setState(() => _phase = ButtonPhase.loading);
    final draft = AssociationDraft(
      name: _name.text,
      frequency: _frequency,
      shares: _shares,
      shareAmount: _shareAmount.text.trim(),
      installmentsCount: count!,
      startDate: _start,
      collectionTurns: [for (final t in _turns) ?t],
      currentInstallment: int.tryParse(_prior.text.trim()) ?? 0,
      organizerName: _organizer.text,
      defaultWalletId: _walletId,
      notes: _notes.text,
      monthDay1: int.tryParse(_day1.text.trim()),
      monthDay2: int.tryParse(_day2.text.trim()),
    );
    final repos = Repos.of(context);
    try {
      if (_a == null) {
        await repos.associations.create(draft);
      } else {
        await repos.associations.update(_a.id, draft);
      }
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted) Navigator.of(context).pop(_a == null ? 'تمت إضافة الجمعية' : 'تم حفظ التعديلات');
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

  String? _err(String k) => _errors[k] == null ? null : context.t(_errors[k]!);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final count = int.tryParse(_count.text.trim()) ?? 0;
    return FormPage(
      title: context.t(_a == null ? 'إضافة جمعية' : 'تعديل الجمعية'),
      saveLabel: context.t(_a == null ? 'إضافة' : 'حفظ التعديلات'),
      phase: _phase,
      dirty: _dirty,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: _wallets == null ? null : _save,
      children: [
        MallyTextField(label: context.t('اسم الجمعية'), controller: _name, maxLength: 80, icon: LucideIcons.users, error: _err('name'), onChanged: (_) => _touch()),
        FormSection(child: MallyTextField(label: context.t('المنظّم (اختياري)'), controller: _organizer, maxLength: 80, error: _err('organizerName'), onChanged: (_) => _touch())),
        FormSection(
          child: ChoiceGroup(label: context.t('نظام الجمعية'), error: _err('frequency'), children: [
            for (final (v, l) in const [('monthly', 'شهري'), ('semimonthly', 'مرتين شهرياً'), ('biweekly', 'كل أسبوعين'), ('weekly', 'أسبوعي')]) ChoicePill(label: context.t(l), selected: _frequency == v, onTap: () {
              setState(() => _frequency = v);
              _touch();
            }),
          ]),
        ),
        if (_frequency == 'semimonthly')
          FormSection(
            child: Row(children: [
              Expanded(child: MallyTextField(label: context.t('يوم الدفع الأول'), controller: _day1, ltr: true, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 2, error: _err('monthDay1'))),
              const SizedBox(width: 10),
              Expanded(child: MallyTextField(label: context.t('يوم الدفع الثاني'), controller: _day2, ltr: true, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 2, error: _err('monthDay2'))),
            ]),
          ),
        FormSection(
          child: ChoiceGroup(label: context.t('عدد الحصص (نصف حصة = نص فرد)'), error: _err('shares'), children: [
            for (final s in _shareChoices) ChoicePill(label: s, selected: _shares == s, onTap: () {
              setState(() {
                _shares = s;
                _fitTurns();
              });
              _touch();
            }),
          ]),
        ),
        FormSection(child: MoneyField(label: context.t('قيمة الحصة في كل فترة'), controller: _shareAmount, error: _err('shareAmount') ?? _err('installmentAmount'), onChanged: (_) => _touch())),
        FormSection(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: MallyTextField(label: context.t('عدد الفترات'), controller: _count, ltr: true, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 3, error: _err('installmentsCount'), onChanged: (_) => _touch())),
            if (_a == null) ...[
              const SizedBox(width: 10),
              Expanded(child: MallyTextField(label: context.t('أقساط دُفعت قبل التسجيل'), controller: _prior, ltr: true, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 3, error: _err('currentInstallment'), onChanged: (_) => _touch())),
            ],
          ]),
        ),
        FormSection(child: DateChoice(label: context.t('تاريخ البداية'), value: _start, error: _err('startDate'), onChanged: (d) {
          setState(() => _start = d);
          _touch();
        })),
        FormSection(
          label: context.t('أدوارك في القبض'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < _turns.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassSurface(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(
                      context.t(i == _turns.length - 1 && _shares.endsWith('.5') || _shares == '0.5' ? 'دور نص فرد (نصف القبض)' : 'دور حصة كاملة'),
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          ChoicePill(label: context.t('لم يُحدد'), selected: _turns[i] == null, onTap: () => setState(() => _turns[i] = null)),
                          for (var n = 1; n <= count.clamp(0, 120); n++) ...[
                            const SizedBox(width: 6),
                            ChoicePill(label: '$n', selected: _turns[i] == n, onTap: () {
                              setState(() => _turns[i] = n);
                              _touch();
                            }),
                          ],
                        ],
                      ),
                    ),
                  ]),
                ),
              ),
            if (_err('collectionTurns') != null) Text(_err('collectionTurns')!, style: TextStyle(fontSize: 12, color: p.expense)),
          ]),
        ),
        if (_wallets != null)
          FormSection(
            child: ChoiceGroup(label: context.t('المحفظة الافتراضية للدفع'), children: [
              for (final w in _wallets!) ChoicePill(label: w.name, dot: Color(w.color), selected: _walletId == w.id, onTap: () => setState(() => _walletId = w.id)),
            ]),
          ),
        FormSection(child: MallyTextField(label: context.t('ملاحظات (اختياري)'), controller: _notes, maxLines: 2, onChanged: (_) => _touch())),
      ],
    );
  }
}

/// Paying the next installment, or collecting a turn: the amount is the server's; date and wallet are chosen.
class _MoneyForm extends StatefulWidget {
  const _MoneyForm({required this.association, this.turn, this.editing});

  final Association association;

  /// A payment being corrected (its date, wallet, method, fee, notes).
  final AssociationPayment? editing;

  /// Collecting this turn; null: paying the next installment.
  final AssociationTurn? turn;

  @override
  State<_MoneyForm> createState() => _MoneyFormState();
}

class _MoneyFormState extends State<_MoneyForm> {
  final _requestId = ApiClient.requestId();
  late final _amount = TextEditingController(text: widget.turn?.remaining.formatAbs().replaceAll(',', '') ?? '');
  late DateTime _date = widget.editing?.date ?? DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  late int? _walletId = widget.editing?.walletId ?? widget.association.defaultWalletId;
  late bool _applyFee = widget.editing?.applyFee ?? true;
  late final _notes = TextEditingController(text: widget.editing?.notes ?? '');
  List<Wallet>? _wallets;
  // How it was paid (InstaPay, a card… of the wallet): its own fee replaces the wallet's (server 0136).
  List<PaymentInstrument> _instruments = const [];
  int? _instrumentId;
  Map<String, String> _errors = const {};
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;

  bool get _collect => widget.turn != null;
  bool get _editing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final repos = Repos.of(context);
      final list = await repos.wallets.list();
      List<PaymentInstrument> instruments = const [];
      try {
        instruments = await repos.instruments.list();
      } catch (_) {
        // Without them the payment is made from the wallet, as before.
      }
      if (!mounted) return;
      setState(() {
        _wallets = [for (final w in list) if (w.isActive && !w.isCreditCard) w];
        _instruments = [for (final i in instruments) if (i.isActive) i];
        if (!_wallets!.any((w) => w.id == _walletId)) _walletId = _wallets!.firstOrNull?.id;
        _instrumentId = widget.editing?.instrumentId;
      });
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Wallet? get _wallet => _wallets?.where((w) => w.id == _walletId).firstOrNull;
  List<PaymentInstrument> get _methods => [for (final i in _instruments) if (i.walletId == _walletId) i];
  PaymentInstrument? get _instrument => _methods.where((i) => i.id == _instrumentId).firstOrNull;
  bool get _feeOn => (_wallet?.fee.enabled ?? false) || (_instrument?.fee.enabled ?? false);

  Future<void> _save() async {
    if (_phase != ButtonPhase.idle) return;
    final errors = <String, String>{if (_walletId == null) 'walletId': 'اختر المحفظة', if (_collect) 'amount': ?amountError(_amount.text)};
    if (errors.isNotEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() => _errors = errors);
    }
    setState(() => _phase = ButtonPhase.loading);
    final repos = Repos.of(context);
    final a = widget.association;
    try {
      if (_editing) {
        await repos.associations.updatePayment(a.id, widget.editing!.id, date: _date, walletId: _walletId!, applyFee: _applyFee, instrumentId: _instrument?.id, notes: _notes.text);
      } else if (_collect) {
        final full = _amount.text.trim() == widget.turn!.remaining.formatAbs().replaceAll(',', '');
        await repos.associations.collect(a.id, widget.turn!.id, date: _date, walletId: _walletId!, amount: full ? null : _amount.text.trim(), requestId: _requestId);
      } else {
        await repos.associations.pay(a.id, date: _date, walletId: _walletId!, applyFee: _applyFee, instrumentId: _instrument?.id, requestId: _requestId);
      }
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted) Navigator.of(context).pop(_editing ? 'تم حفظ القسط' : _collect ? 'تم تسجيل القبض' : 'تم دفع القسط');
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

  String? _err(String k) => _errors[k] == null ? null : context.t(_errors[k]!);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final a = widget.association;
    return FormPage(
      title: _editing ? context.t('تعديل دفعة القسط {0}', [widget.editing!.installmentNumber]) : context.t(_collect ? 'قبض الدور' : 'دفع القسط {0}', [a.next?.number ?? '']),
      saveLabel: context.t('حفظ'),
      phase: _phase,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: _wallets == null ? null : _save,
      children: [
        GlassSurface(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Expanded(child: Text(_collect ? '${a.name} · ${context.t(widget.turn!.label)}' : a.name, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.textStrong))),
            MoneyText(_editing ? widget.editing!.amount : _collect ? widget.turn!.remaining : (a.next?.remaining ?? a.installmentAmount), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _collect ? p.income : p.textStrong)),
          ]),
        ),
        if (_collect) FormSection(child: MoneyField(label: context.t('المبلغ المقبوض'), controller: _amount, error: _err('amount'))),
        FormSection(child: DateChoice(value: _date, lastDate: DateTime.now(), onChanged: (d) => setState(() => _date = d))),
        if (_wallets != null)
          FormSection(
            child: ChoiceGroup(label: context.t(_collect ? 'إلى محفظة' : 'من محفظة'), error: _err('walletId'), children: [
              for (final w in _wallets!)
                ChoicePill(
                  label: w.name,
                  dot: Color(w.color),
                  selected: _walletId == w.id,
                  onTap: () => setState(() {
                    _walletId = w.id;
                    _instrumentId = null;
                  }),
                ),
            ]),
          ),
        if (!_collect && _methods.isNotEmpty)
          FormSection(
            child: ChoiceGroup(label: context.t('وسيلة الدفع'), children: [
              ChoicePill(label: context.t('بدون'), selected: _instrumentId == null, onTap: () => setState(() => _instrumentId = null)),
              for (final i in _methods) ChoicePill(label: i.lastFour == null ? i.name : '${i.name} •••• ${i.lastFour}', icon: i.fee.enabled ? LucideIcons.receipt : null, selected: _instrumentId == i.id, onTap: () => setState(() => _instrumentId = i.id)),
            ]),
          ),
        if (!_collect && _feeOn)
          FormSection(
            child: GlassSurface(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: ToggleRow(
                icon: LucideIcons.receipt,
                title: context.t('تطبيق رسوم العملية'),
                subtitle: (_instrument?.fee.enabled ?? false)
                    ? context.t('تُحسب رسوم «{0}» على هذه الدفعة وتُسجّل كمصروف منفصل.', [_instrument!.name])
                    : context.t('تُحسب الرسوم حسب قاعدة المحفظة وتُسجّل كمصروف منفصل.'),
                value: _applyFee,
                onChanged: (v) => setState(() => _applyFee = v),
              ),
            ),
          ),
        if (_editing) FormSection(child: MallyTextField(label: context.t('ملاحظات (اختياري)'), controller: _notes, maxLines: 2)),
        if (_collect) Padding(padding: const EdgeInsets.only(top: 10), child: Text(context.t('القبض ليس دخلاً: هو استرداد لما دفعته في الجمعية.'), style: TextStyle(fontSize: 12, color: p.textMuted))),
      ],
    );
  }
}
