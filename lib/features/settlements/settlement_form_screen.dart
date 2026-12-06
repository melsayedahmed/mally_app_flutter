import 'dart:async';

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/api_client.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/settlements/settlements_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../../ui/widgets/money_text.dart';

/// Opens the loan / debt form; resolves to a confirmation message (Arabic key).
Future<String?> openSettlementForm(BuildContext context, {required SettlementKind kind, Settlement? settlement}) =>
    Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => SettlementFormScreen(kind: kind, settlement: settlement)));

const _frequencies = [('monthly', 'شهري'), ('weekly', 'أسبوعي'), ('biweekly', 'كل أسبوعين'), ('quarterly', 'ربع سنوي'), ('semiannually', 'نصف سنوي'), ('annually', 'سنوي')];
const _interest = [('none', 'بدون فائدة'), ('fixed_amount', 'مبلغ ثابت'), ('flat_rate', 'نسبة ثابتة'), ('reducing_balance', 'متناقصة')];

/// A loan I gave or a debt I owe (web SettlementForm): who, how much, from or
/// into which wallet (or none), when it is due — and for a debt, optionally an
/// installment loan with its terms, whose schedule the server previews.
class SettlementFormScreen extends StatefulWidget {
  const SettlementFormScreen({super.key, required this.kind, this.settlement});

  final SettlementKind kind;
  final Settlement? settlement;

  @override
  State<SettlementFormScreen> createState() => _SettlementFormScreenState();
}

class _SettlementFormScreenState extends State<SettlementFormScreen> {
  late final Settlement? _s = widget.settlement;
  final _requestId = ApiClient.requestId();
  late final _person = TextEditingController(text: _s?.personName ?? '');
  late final _principal = TextEditingController(text: _s == null ? '' : _s.principal.formatAbs().replaceAll(',', ''));
  late final _notes = TextEditingController(text: _s?.notes ?? '');
  late DateTime _date = _s?.date ?? _today();
  late DateTime? _due = _s?.dueDate;
  late bool _affects = _s?.affectsWallet ?? true;
  late int? _walletId = _s?.walletId;
  late DebtType _type = _s?.debtType ?? DebtType.simple;

  // Installment loan terms.
  DateTime _firstDue = DateTime(DateTime.now().year, DateTime.now().month + 1, DateTime.now().day);
  String _frequency = 'monthly';
  final _count = TextEditingController(text: '12');
  String _interestMethod = 'none';
  final _rate = TextEditingController();
  final _interestAmount = TextEditingController();
  final _fees = TextEditingController();
  int? _repaymentWalletId;
  SchedulePreview? _preview;
  String? _previewError;
  Timer? _previewTimer;

  List<Wallet>? _wallets;
  Map<String, String> _errors = const {};
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;
  bool _dirty = false;

  bool get _loan => widget.kind == SettlementKind.loan;
  bool get _installment => !_loan && _type == DebtType.installment;

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final list = await Repos.of(context).wallets.list();
        if (!mounted) return;
        setState(() {
          _wallets = [for (final w in list) if ((w.isActive && !w.isCreditCard) || w.id == _walletId) w];
          _walletId ??= _wallets!.firstOrNull?.id;
          _repaymentWalletId ??= _walletId;
        });
      } on WriteFailure catch (e) {
        if (mounted) setState(() => _formError = e.message);
      }
    });
  }

  @override
  void dispose() {
    _previewTimer?.cancel();
    for (final c in [_person, _principal, _notes, _count, _rate, _interestAmount, _fees]) {
      c.dispose();
    }
    super.dispose();
  }

  void _touch() {
    setState(() {
      _dirty = true;
      _errors = const {};
      _formError = null;
    });
    if (_installment) _schedulePreview();
  }

  LoanTermsDraft _terms() => LoanTermsDraft(
        firstDueDate: _firstDue,
        frequency: _frequency,
        count: int.tryParse(_count.text.trim()),
        interestMethod: _interestMethod,
        rate: _rate.text.trim().isEmpty ? null : _rate.text.trim(),
        rateBasis: 'annual_nominal',
        interestAmount: _interestAmount.text.trim().isEmpty ? null : _interestAmount.text.trim(),
        fees: _fees.text.trim().isEmpty ? null : _fees.text.trim(),
      );

  /// The schedule, from the server, a moment after the terms stop changing.
  void _schedulePreview() {
    _previewTimer?.cancel();
    _previewTimer = Timer(const Duration(milliseconds: 500), () async {
      if (amountError(_principal.text) != null) return;
      try {
        final preview = await Repos.of(context).settlements.previewSchedule(principal: _principal.text.trim(), date: _date, terms: _terms());
        if (mounted) {
          setState(() {
            _preview = preview;
            _previewError = null;
          });
        }
      } on WriteFailure catch (e) {
        if (mounted) {
          setState(() {
            _preview = null;
            _previewError = e.fields.values.firstOrNull ?? e.message;
          });
        }
      }
    });
  }

  Future<void> _save() async {
    if (_phase != ButtonPhase.idle) return;
    final errors = <String, String>{
      if (_person.text.trim().isEmpty) 'person': 'هذا الحقل مطلوب',
      'principal': ?amountError(_principal.text),
      if (_affects && _walletId == null) 'walletId': 'اختر المحفظة',
      if (!_installment && _due != null && _due!.isBefore(_date)) 'dueDate': 'تاريخ الاستحقاق يجب أن يكون بعد التاريخ',
      if (_installment && (int.tryParse(_count.text.trim()) ?? 0) < 1) 'count': 'أدخل عدد الأقساط',
    };
    if (errors.isNotEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() => _errors = errors);
    }
    FocusScope.of(context).unfocus();
    setState(() => _phase = ButtonPhase.loading);
    final repos = Repos.of(context);
    final draft = SettlementDraft(
      date: _date,
      personName: _person.text,
      principal: _principal.text.trim(),
      affectsWallet: _affects,
      walletId: _walletId,
      dueDate: _installment ? null : _due,
      notes: _notes.text,
      debtType: _type,
      terms: _installment ? _terms() : null,
      repaymentWalletId: _installment ? _repaymentWalletId : null,
    );
    try {
      if (_s == null) {
        await repos.settlements.create(widget.kind, draft, requestId: _requestId);
      } else {
        await repos.settlements.update(widget.kind, _s.id, draft);
      }
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted) Navigator.of(context).pop(_s != null ? 'تم حفظ التعديلات' : (_loan ? 'تم تسجيل السلفة' : 'تم تسجيل الدين'));
    } on WriteFailure catch (e) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _phase = ButtonPhase.idle;
        _errors = {for (final f in e.fields.entries) (f.key == 'borrowerName' || f.key == 'lenderName' ? 'person' : f.key): f.value};
        _formError = e.fields.isEmpty ? e.message : null;
      });
    }
  }

  String? _err(String key) => _errors[key] == null ? null : context.t(_errors[key]!);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final wallets = _wallets;
    return FormPage(
      title: context.t(_s != null ? (_loan ? 'تعديل السلفة' : 'تعديل الدين') : (_loan ? 'إضافة سلفة' : 'إضافة دين')),
      saveLabel: context.t(_s == null ? 'حفظ' : 'حفظ التعديلات'),
      phase: _phase,
      dirty: _dirty,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: wallets == null ? null : _save,
      children: [
        if (!_loan && _s == null) ...[
          Segmented<DebtType>(options: [(DebtType.simple, context.t('دين عادي')), (DebtType.installment, context.t('قرض بالتقسيط'))], value: _type, onChanged: (t) {
            setState(() => _type = t);
            _touch();
          }),
          const SizedBox(height: 16),
        ],
        MallyTextField(label: context.t(_loan ? 'اسم المقترض' : 'اسم الدائن'), controller: _person, icon: LucideIcons.userRound, maxLength: 80, error: _err('person'), onChanged: (_) => _touch()),
        FormSection(child: MoneyField(label: context.t(_loan ? 'مبلغ السلفة' : 'مبلغ الدين'), controller: _principal, large: true, error: _err('principal'), onChanged: (_) => _touch())),
        FormSection(child: DateChoice(value: _date, error: _err('date'), onChanged: (d) {
          setState(() => _date = d);
          _touch();
        })),
        FormSection(
          child: GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: ToggleRow(
              icon: LucideIcons.wallet,
              title: context.t(_loan ? 'خرج المبلغ من محفظة' : 'دخل المبلغ إلى محفظة'),
              subtitle: context.t('أوقفه لتسجيل سلفة أو دين قديم بدون تغيير الأرصدة'),
              value: _affects,
              onChanged: (v) {
                setState(() => _affects = v);
                _touch();
              },
            ),
          ),
        ),
        if (_affects && wallets != null)
          FormSection(
            child: ChoiceGroup(label: context.t('المحفظة'), error: _err('walletId'), children: [
              for (final w in wallets) ChoicePill(label: w.name, dot: Color(w.color), selected: _walletId == w.id, onTap: () {
                setState(() => _walletId = w.id);
                _touch();
              }),
            ]),
          ),
        if (!_installment)
          FormSection(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ToggleRow(title: context.t('له تاريخ استحقاق'), value: _due != null, onChanged: (v) {
                setState(() => _due = v ? DateTime(_date.year, _date.month + 1, _date.day) : null);
                _touch();
              }),
              if (_due != null) DateChoice(label: context.t('تاريخ الاستحقاق'), value: _due!, error: _err('dueDate'), firstDate: _date, onChanged: (d) {
                setState(() => _due = d);
                _touch();
              }),
            ]),
          ),
        if (_installment && _s == null) ..._termFields(context, wallets),
        if (_installment && _s != null) FormSection(child: Text(context.t('شروط القرض لا تتغير بعد تسجيله؛ عدّل الأقساط من صفحته على الويب.'), style: TextStyle(fontSize: 12.5, color: p.textMuted))),
        FormSection(child: MallyTextField(label: context.t('ملاحظات (اختياري)'), controller: _notes, maxLines: 3, error: _err('notes'), onChanged: (_) => _touch())),
      ],
    );
  }

  List<Widget> _termFields(BuildContext context, List<Wallet>? wallets) {
    final p = context.palette;
    return [
      FormSection(child: DateChoice(label: context.t('تاريخ أول قسط'), value: _firstDue, firstDate: _date, onChanged: (d) {
        setState(() => _firstDue = d);
        _touch();
      })),
      FormSection(child: ChoiceGroup(label: context.t('الدورية'), children: [
        for (final (v, l) in _frequencies) ChoicePill(label: context.t(l), selected: _frequency == v, onTap: () {
          setState(() => _frequency = v);
          _touch();
        }),
      ])),
      FormSection(
        child: MallyTextField(label: context.t('عدد الأقساط'), controller: _count, ltr: true, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 3, error: _err('count') ?? _err('loan.count'), onChanged: (_) => _touch()),
      ),
      FormSection(child: ChoiceGroup(label: context.t('الفائدة'), children: [
        for (final (v, l) in _interest) ChoicePill(label: context.t(l), selected: _interestMethod == v, onTap: () {
          setState(() => _interestMethod = v);
          _touch();
        }),
      ])),
      if (_interestMethod == 'flat_rate' || _interestMethod == 'reducing_balance')
        FormSection(
          child: MallyTextField(
            label: context.t('النسبة السنوية %'),
            controller: _rate,
            ltr: true,
            hint: '12',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: const [AmountInputFormatter(decimals: 4, maxWhole: 3)],
            error: _err('loan.rate'),
            onChanged: (_) => _touch(),
          ),
        ),
      if (_interestMethod == 'fixed_amount') FormSection(child: MoneyField(label: context.t('إجمالي الفائدة'), controller: _interestAmount, error: _err('loan.interestAmount'), onChanged: (_) => _touch())),
      FormSection(child: MoneyField(label: context.t('رسوم (اختياري)'), controller: _fees, error: _err('loan.fees'), onChanged: (_) => _touch())),
      if (wallets != null)
        FormSection(
          child: ChoiceGroup(label: context.t('محفظة السداد'), children: [
            for (final w in wallets) ChoicePill(label: w.name, dot: Color(w.color), selected: _repaymentWalletId == w.id, onTap: () => setState(() => _repaymentWalletId = w.id)),
          ]),
        ),
      FormSection(
        child: GlassSurface(
          padding: const EdgeInsets.all(14),
          child: _preview == null
              ? Text(context.t(_previewError ?? 'اكتب المبلغ والشروط لترى جدول الأقساط.'), style: TextStyle(fontSize: 12.5, color: _previewError == null ? p.textMuted : p.expense))
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(context.t('جدول الأقساط المتوقع'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.text)),
                  const SizedBox(height: 8),
                  for (final line in _preview!.lines.take(4))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(children: [
                        Text('${line.number}. ${context.shortDate(line.dueDate)}', style: TextStyle(fontSize: 12.5, color: p.textMuted)),
                        const Spacer(),
                        MoneyText(line.amount, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text)),
                      ]),
                    ),
                  if (_preview!.lines.length > 4) Text('…', style: TextStyle(color: p.textMuted)),
                  const Divider(),
                  Row(children: [Text(context.t('الفوائد'), style: TextStyle(fontSize: 12.5, color: p.textMuted)), const Spacer(), MoneyText(_preview!.totalInterest, style: TextStyle(fontSize: 12.5, color: p.text))]),
                  Row(children: [Text(context.t('الإجمالي'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.text)), const Spacer(), MoneyText(_preview!.total, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.textStrong))]),
                ]),
        ),
      ),
    ];
  }
}
