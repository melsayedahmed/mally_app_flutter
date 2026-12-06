import 'dart:async';

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/api_client.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/cards/cards_repository.dart';
import '../../data/installments/installments_repository.dart';
import '../../data/transactions/transaction_models.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../../ui/widgets/money_text.dart';

Future<String?> openPlanForm(BuildContext context, CreditCard card) => Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => PlanFormScreen(card: card)));

/// A purchase in installments on a card (web InstallmentPlanForm): what was
/// bought, for how much, the down payment, the number of installments and the
/// first due date, and the bank's terms (interest-free, a fixed finance charge,
/// or a flat / reducing rate). The server previews the schedule as you type.
class PlanFormScreen extends StatefulWidget {
  const PlanFormScreen({super.key, required this.card});

  final CreditCard card;

  @override
  State<PlanFormScreen> createState() => _PlanFormScreenState();
}

class _PlanFormScreenState extends State<PlanFormScreen> {
  final _requestId = ApiClient.requestId();
  final _description = TextEditingController();
  final _amount = TextEditingController();
  final _down = TextEditingController();
  final _fees = TextEditingController();
  final _count = TextEditingController(text: '12');
  final _rate = TextEditingController();
  final _charge = TextEditingController();
  DateTime _date = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  DateTime _firstDue = DateTime(DateTime.now().year, DateTime.now().month + 1, DateTime.now().day);
  String _method = 'interest_free';
  String _rateBasis = 'monthly';
  String _limitImpact = 'full';
  int? _category;
  List<RefOption>? _categories;
  PlanPreview? _preview;
  String? _previewError;
  Timer? _timer;
  Map<String, String> _errors = const {};
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final options = await Repos.of(context).transactions.fetchFilterOptions();
      if (mounted) setState(() => _categories = options.categories);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in [_description, _amount, _down, _fees, _count, _rate, _charge]) {
      c.dispose();
    }
    super.dispose();
  }

  PlanDraft? _draft() {
    final count = int.tryParse(_count.text.trim());
    if (_category == null || count == null || amountError(_amount.text) != null) return null;
    return PlanDraft(
      description: _description.text.trim().isEmpty ? '—' : _description.text,
      amount: _amount.text.trim(),
      date: _date,
      categoryId: _category!,
      count: count,
      firstDueDate: _firstDue,
      method: _method,
      rate: _rate.text.trim().isEmpty ? null : _rate.text.trim(),
      rateBasis: _rateBasis,
      financeCharge: _charge.text.trim().isEmpty ? null : _charge.text.trim(),
      downPayment: _down.text.trim().isEmpty ? '0.00' : _down.text.trim(),
      fees: _fees.text.trim().isEmpty ? '0.00' : _fees.text.trim(),
      limitImpact: _limitImpact,
    );
  }

  void _touch() {
    setState(() {
      _dirty = true;
      _errors = const {};
      _formError = null;
    });
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 500), () async {
      final d = _draft();
      if (d == null) return;
      try {
        final preview = await Repos.of(context).installments.preview(widget.card.id, d);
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
      if (_description.text.trim().isEmpty) 'description': 'هذا الحقل مطلوب',
      'amount': ?amountError(_amount.text),
      if (_category == null) 'categoryId': 'اختر التصنيف',
      if (int.tryParse(_count.text.trim()) == null) 'count': 'عدد الأقساط مطلوب',
    };
    if (errors.isNotEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() => _errors = errors);
    }
    setState(() => _phase = ButtonPhase.loading);
    final repos = Repos.of(context);
    try {
      await repos.installments.create(widget.card.id, _draft()!, requestId: _requestId);
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted) Navigator.of(context).pop('تمت إضافة خطة التقسيط');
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
    final c = widget.card.currency;
    return FormPage(
      title: context.t('شراء بالتقسيط'),
      saveLabel: context.t('حفظ'),
      phase: _phase,
      dirty: _dirty,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: _categories == null ? null : _save,
      children: [
        Text(widget.card.name, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.textMuted)),
        FormSection(top: 10, child: MallyTextField(label: context.t('ماذا اشتريت؟'), controller: _description, maxLength: 200, icon: LucideIcons.shoppingBag, error: _err('description'), onChanged: (_) => _touch())),
        FormSection(child: MoneyField(label: context.t('مبلغ الشراء'), controller: _amount, currency: c, large: true, error: _err('amount'), onChanged: (_) => _touch())),
        if (_categories != null)
          FormSection(
            child: ChoiceGroup(label: context.t('التصنيف'), error: _err('categoryId'), children: [
              for (final cat in _categories!) ChoicePill(label: cat.name, dot: cat.color == null ? null : Color(cat.color!), selected: _category == cat.id, onTap: () {
                setState(() => _category = cat.id);
                _touch();
              }),
            ]),
          ),
        FormSection(child: DateChoice(label: context.t('تاريخ الشراء'), value: _date, lastDate: DateTime.now(), onChanged: (d) {
          setState(() => _date = d);
          _touch();
        })),
        FormSection(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: MallyTextField(label: context.t('عدد الأقساط'), controller: _count, ltr: true, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 3, error: _err('count'), onChanged: (_) => _touch())),
            const SizedBox(width: 10),
            Expanded(child: MoneyField(label: context.t('المقدم (اختياري)'), controller: _down, currency: c, error: _err('downPayment'), onChanged: (_) => _touch())),
          ]),
        ),
        FormSection(child: DateChoice(label: context.t('موعد أول قسط'), value: _firstDue, firstDate: _date, error: _err('firstDueDate'), onChanged: (d) {
          setState(() => _firstDue = d);
          _touch();
        })),
        FormSection(
          child: ChoiceGroup(label: context.t('شروط البنك'), children: [
            for (final (v, l) in const [('interest_free', 'بدون فوائد'), ('fixed_charge', 'تكلفة تمويل ثابتة'), ('flat_rate', 'نسبة ثابتة'), ('reducing_balance', 'متناقصة')])
              ChoicePill(label: context.t(l), selected: _method == v, onTap: () {
                setState(() => _method = v);
                _touch();
              }),
          ]),
        ),
        if (_method == 'fixed_charge') FormSection(child: MoneyField(label: context.t('إجمالي تكلفة التمويل'), controller: _charge, currency: c, error: _err('financeCharge'), onChanged: (_) => _touch())),
        if (_method == 'flat_rate' || _method == 'reducing_balance') ...[
          FormSection(
            child: MallyTextField(label: context.t('نسبة الفائدة %'), controller: _rate, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: const [AmountInputFormatter(decimals: 4, maxWhole: 3)], error: _err('rate'), onChanged: (_) => _touch()),
          ),
          FormSection(
            top: 10,
            child: Segmented<String>(options: [('monthly', context.t('شهرية')), ('annual_nominal', context.t('سنوية'))], value: _rateBasis, onChanged: (v) {
              setState(() => _rateBasis = v);
              _touch();
            }),
          ),
        ],
        FormSection(child: MoneyField(label: context.t('رسوم إدارية (اختياري)'), controller: _fees, currency: c, error: _err('fees'), onChanged: (_) => _touch())),
        FormSection(
          child: ChoiceGroup(label: context.t('أثر الشراء على الحد'), children: [
            ChoicePill(label: context.t('المبلغ كله'), selected: _limitImpact == 'full', onTap: () => setState(() => _limitImpact = 'full')),
            ChoicePill(label: context.t('الأقساط المفوترة فقط'), selected: _limitImpact == 'billed', onTap: () => setState(() => _limitImpact = 'billed')),
          ]),
        ),
        FormSection(
          child: GlassSurface(
            padding: const EdgeInsets.all(14),
            child: _preview == null
                ? Text(context.t(_previewError ?? 'اكتب المبلغ والتصنيف وعدد الأقساط لترى الجدول.'), style: TextStyle(fontSize: 12.5, color: _previewError == null ? p.textMuted : p.expense))
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [Text(context.t('القسط'), style: TextStyle(fontSize: 13, color: p.textMuted)), const Spacer(), if (_preview!.regularAmount != null) MoneyText(_preview!.regularAmount!, currency: c, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong))]),
                    const SizedBox(height: 6),
                    Row(children: [Text(context.t('الفوائد'), style: TextStyle(fontSize: 12.5, color: p.textMuted)), const Spacer(), MoneyText(_preview!.totalInterest, currency: c, style: TextStyle(fontSize: 12.5, color: p.text))]),
                    Row(children: [Text(context.t('الرسوم'), style: TextStyle(fontSize: 12.5, color: p.textMuted)), const Spacer(), MoneyText(_preview!.totalFees, currency: c, style: TextStyle(fontSize: 12.5, color: p.text))]),
                    Row(children: [Text(context.t('الإجمالي المستحق'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.text)), const Spacer(), MoneyText(_preview!.totalPayable, currency: c, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.textStrong))]),
                  ]),
          ),
        ),
      ],
    );
  }
}
