import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/wallets/payment_instruments.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';

/// Opens the wallet form; resolves to a confirmation message (Arabic key) once saved.
Future<String?> openWalletForm(BuildContext context, {Wallet? wallet}) =>
    Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => WalletFormScreen(wallet: wallet)));

/// The card's last 4 digits from «آخر 4 أرقام» or the whole number (spaces, dashes and Arabic digits allowed);
/// '' when empty, null when it is neither.
String? cardLastFour(String raw) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  final digits = raw.split('').map((c) => arabic.contains(c) ? '${arabic.indexOf(c)}' : c).join().replaceAll(RegExp(r'[\s-]'), '');
  if (digits.isEmpty) return '';
  if (!RegExp(r'^\d+$').hasMatch(digits) || !(digits.length == 4 || (digits.length >= 12 && digits.length <= 19))) return null;
  return digits.substring(digits.length - 4);
}

const _palette = [0xFF0F766E, 0xFF2563EB, 0xFF7C3AED, 0xFFDB2777, 0xFFEA580C, 0xFFCA8A04, 0xFF16A34A, 0xFF0891B2, 0xFF475569];

/// Adding or changing a wallet (web WalletForm): name, type, currency (only
/// while it has no record), opening balance and date, colour, savings, notes,
/// and its transfer fee rule (the server checks the rule and works fees out).
class WalletFormScreen extends StatefulWidget {
  const WalletFormScreen({super.key, this.wallet});

  final Wallet? wallet;

  @override
  State<WalletFormScreen> createState() => _WalletFormScreenState();
}

class _WalletFormScreenState extends State<WalletFormScreen> {
  late final Wallet? _w = widget.wallet;
  late final _name = TextEditingController(text: _w?.name ?? '');
  late final _opening = TextEditingController(text: _w == null ? '' : _w.openingBalance.abs().formatAbs().replaceAll(',', ''));
  late final _notes = TextEditingController(text: _w?.notes ?? '');
  late bool _negative = _w?.openingBalance.isNegative ?? false;
  late WalletType _type = _w?.type ?? WalletType.cash;
  late String _currency = _w?.currency ?? 'EGP';

  /// The currencies a wallet or card may be kept in (the server's list; these seven until it answers).
  List<String> _currencies = const ['EGP', 'USD', 'EUR', 'GBP', 'SAR', 'AED', 'QAR'];

  Future<void> _loadCurrencies() async {
    try {
      final j = await Repos.of(context).parity.extras.currencies();
      final list = [for (final c in (j['available'] as List? ?? const [])) c as String];
      if (mounted && list.isNotEmpty) setState(() => _currencies = {...list, _currency}.toList());
    } catch (_) {
      // Offline or the demo: the usual list stays.
    }
  }
  late DateTime _openingDate = _w?.openingDate ?? DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  late int _color = _w?.color ?? _palette.first;
  late bool _savings = _w?.isSavings ?? false;
  late String _status = _w?.status ?? 'active';

  // A new bank account: its bank and card (a debit card among its payment methods). Only the last 4 digits ever leave
  // the phone; a full card number typed here is read for them and never sent or kept.
  final _bank = TextEditingController();
  final _card = TextEditingController();
  bool get _offersCard => _w == null && _type == WalletType.bank;

  // The transfer fee rule.
  late bool _fee = _w?.fee.enabled ?? false;
  late String _method = _w?.fee.method ?? 'fixed';
  late final _fixed = TextEditingController(text: _w?.fee.fixed ?? '');
  late final _percent = TextEditingController(text: _w?.fee.percent ?? '');
  late final _perUnit = TextEditingController(text: _w?.fee.perUnit ?? '');
  late final _unit = TextEditingController(text: _w?.fee.unitAmount ?? '');
  late final _min = TextEditingController(text: _w?.fee.min ?? '');
  late final _max = TextEditingController(text: _w?.fee.max ?? '');
  late String _payer = _w?.fee.payer ?? 'source';
  late String _rounding = _w?.fee.unitRounding ?? 'proportional';

  Map<String, String> _errors = const {};
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCurrencies());
  }

  @override
  void dispose() {
    for (final c in [_name, _opening, _notes, _fixed, _percent, _perUnit, _unit, _min, _max, _bank, _card]) {
      c.dispose();
    }
    super.dispose();
  }

  void _touch() {
    if (!_dirty || _errors.isNotEmpty || _formError != null) {
      setState(() {
        _dirty = true;
        _errors = const {};
        _formError = null;
      });
    }
  }

  String? _opt(String text) => text.trim().isEmpty ? null : text.trim();

  /// The opening balance as it is sent (the sign from the switch, only where the switch is offered).
  String _openingValue() {
    final opening = _opening.text.trim().isEmpty ? '0.00' : _opening.text.trim();
    return _negative && offersNegativeOpening(_w) && opening != '0.00' && opening != '0' ? '-$opening' : opening;
  }

  Map<String, String> _validate() {
    final amount = amountError(_opening.text, required: false, allowZero: true);
    // The server's opening-balance rule, checked before sending (a valid amount only).
    final problem = amount != null
        ? null
        : openingBalanceProblem(openingBalance: Money.parse(_openingValue()), type: _type, isCreditCard: _w?.isCreditCard ?? false, previous: _w?.openingBalance);
    return {
        if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب',
        if (_offersCard && cardLastFour(_card.text) == null) 'card': 'اكتب آخر 4 أرقام من الكارت أو رقمه كله',
        'openingBalance': ?(amount ?? (problem == 'negative' ? openingBalanceNegativeMessage : null)),
        if (problem == 'type_change') 'type': openingBalanceTypeMessage,
        if (_fee && _method == 'fixed' && _fixed.text.trim().isEmpty) 'transferFeeFixed': 'هذا الحقل مطلوب',
        if (_fee && _method == 'percentage' && _percent.text.trim().isEmpty) 'transferFeePercent': 'هذا الحقل مطلوب',
        if (_fee && _method == 'per_unit' && _perUnit.text.trim().isEmpty) 'transferFeePerUnit': 'هذا الحقل مطلوب',
        if (_fee && _method == 'per_unit' && _unit.text.trim().isEmpty) 'transferFeeUnitAmount': 'هذا الحقل مطلوب',
      };
  }

  Future<void> _save() async {
    if (_phase != ButtonPhase.idle) return;
    final errors = _validate();
    if (errors.isNotEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() => _errors = errors);
    }
    FocusScope.of(context).unfocus();
    setState(() => _phase = ButtonPhase.loading);
    final input = WalletInput(
      name: _name.text,
      type: _type,
      openingBalance: _openingValue(),
      openingDate: _openingDate,
      color: _color,
      // A wallet with records keeps its currency (the server refuses a change).
      currency: _w == null || _w.usageCount == 0 ? _currency : null,
      notes: _notes.text,
      isSavings: _savings,
      status: _status,
      fee: WalletFeeRule(
        enabled: _fee,
        method: _method,
        fixed: _opt(_fixed.text),
        percent: _method == 'percentage' ? _opt(_percent.text) : null,
        perUnit: _method == 'per_unit' ? _opt(_perUnit.text) : null,
        unitAmount: _method == 'per_unit' ? _opt(_unit.text) : null,
        min: _method == 'fixed' ? null : _opt(_min.text),
        max: _method == 'fixed' ? null : _opt(_max.text),
        unitRounding: _rounding,
        payer: _payer,
      ),
    );
    final repos = Repos.of(context);
    try {
      String? cardProblem;
      if (_w == null) {
        final created = await repos.wallets.create(input);
        final four = cardLastFour(_card.text) ?? '';
        final bank = _bank.text.trim();
        if (_offersCard && (four.isNotEmpty || bank.isNotEmpty)) {
          try {
            final name = bank.isEmpty ? 'كارت الحساب' : 'كارت $bank';
            await repos.instruments.create(InstrumentInput(walletId: created.id, kind: InstrumentKind.debitCard, name: name.length > 60 ? name.substring(0, 60) : name, provider: bank, lastFour: four));
          } on WriteFailure {
            cardProblem = 'تمت إضافة المحفظة، بس الكارت ما اتضافش — ضيفه من صفحة المحفظة ← وسائل الدفع';
          }
        }
        _card.clear();
      } else {
        await repos.wallets.update(_w.id, input);
      }
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted) Navigator.of(context).pop(cardProblem ?? (_w == null ? 'تمت إضافة المحفظة' : 'تم حفظ التعديلات'));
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
    final canChangeCurrency = _w == null || _w.usageCount == 0;
    return FormPage(
      title: context.t(_w == null ? 'إضافة محفظة' : 'تعديل المحفظة'),
      saveLabel: context.t(_w == null ? 'إضافة' : 'حفظ التعديلات'),
      phase: _phase,
      dirty: _dirty,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: _save,
      children: [
        MallyTextField(label: context.t('اسم المحفظة'), controller: _name, maxLength: 60, hint: context.t('مثل: كاش البيت'), error: _err('name'), onChanged: (_) => _touch()),
        FormSection(
          child: ChoiceGroup(label: context.t('النوع'), error: _err('type'), children: [
            for (final t in walletTypeChoices(_w)) ChoicePill(label: context.t(t.label), selected: _type == t, onTap: () => setState(() {
              _type = t;
              _dirty = true;
            })),
          ]),
        ),
        if (_offersCard) ...[
          FormSection(child: MallyTextField(label: context.t('اسم البنك (اختياري)'), controller: _bank, maxLength: 60, hint: context.t('مثل: البنك الأهلي'), error: _err('provider'), onChanged: (_) => _touch())),
          FormSection(
            child: MallyTextField(
              label: context.t('رقم الكارت (اختياري)'),
              controller: _card,
              ltr: true,
              maxLength: 23,
              keyboardType: TextInputType.number,
              hint: context.t('آخر 4 أرقام أو الرقم كله'),
              error: _err('card') ?? _err('lastFour'),
              onChanged: (_) => _touch(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(context.t('بنحفظ آخر 4 أرقام بس عشان نعرف الكارت في العمليات ورسائل البنك — رقم الكارت كله مش بيتبعت ولا بيتحفظ.'), style: TextStyle(fontSize: 11.5, height: 1.5, color: p.textMuted)),
          ),
        ],
        if (canChangeCurrency)
          FormSection(
            child: ChoiceGroup(label: context.t('العملة'), error: _err('currency'), children: [
              for (final c in _currencies) ChoicePill(label: c, selected: _currency == c, onTap: () => setState(() {
                _currency = c;
                _dirty = true;
              })),
            ]),
          ),
        FormSection(child: MoneyField(label: context.t('الرصيد الافتتاحي'), controller: _opening, currency: _currency, hint: '0.00', error: _err('openingBalance'), onChanged: (_) => _touch())),
        // Below zero only for a credit card's ledger, or a wallet that already starts below zero (keep it or clear it).
        if (offersNegativeOpening(_w))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: ToggleRow(
                title: context.t('رصيد بالسالب'),
                subtitle: context.t(_w!.isCreditCard ? 'مثل حساب مكشوف يبدأ بمديونية' : 'الرصيد الافتتاحي السالب الحالي يبقى كما هو، ويمكن تغييره إلى صفر أو أكثر فقط'),
                value: _negative,
                onChanged: (v) => setState(() {
                      _negative = v;
                      _dirty = true;
                    })),
          ),
        FormSection(top: 6, child: DateChoice(label: context.t('تاريخ الرصيد الافتتاحي'), value: _openingDate, error: _err('openingDate'), lastDate: DateTime.now(), onChanged: (d) => setState(() {
          _openingDate = d;
          _dirty = true;
        }))),
        FormSection(
          label: context.t('اللون'),
          child: Wrap(spacing: 10, runSpacing: 10, children: [
            for (final c in _palette)
              Semantics(
                selected: c == _color,
                button: true,
                child: Pressable(
                  onTap: () => setState(() {
                    _color = c;
                    _dirty = true;
                  }),
                  scale: 0.88,
                  haptic: PressHaptic.selection,
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle, border: Border.all(color: c == _color ? p.textStrong : Colors.transparent, width: 2.5)),
                    child: c == _color ? const Icon(LucideIcons.check, size: 17, color: Colors.white) : null,
                  ),
                ),
              ),
          ]),
        ),
        FormSection(
          child: GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(children: [
              ToggleRow(icon: LucideIcons.piggyBank, title: context.t('محفظة ادخار'), subtitle: context.t('ما يُضاف إليها يُحسب في تحديات الادخار'), value: _savings, onChanged: (v) => setState(() {
                _savings = v;
                _dirty = true;
              })),
              if (_w != null)
                ToggleRow(icon: LucideIcons.power, title: context.t('نشطة'), subtitle: context.t('غير النشطة لا تظهر في اختيارات العمليات الجديدة'), value: _status == 'active', onChanged: _status == 'archived' ? null : (v) => setState(() {
                  _status = v ? 'active' : 'inactive';
                  _dirty = true;
                })),
            ]),
          ),
        ),
        FormSection(child: _feeSection(context)),
        FormSection(child: MallyTextField(label: context.t('ملاحظات (اختياري)'), controller: _notes, maxLines: 3, error: _err('notes'), onChanged: (_) => _touch())),
      ],
    );
  }

  Widget _feeSection(BuildContext context) {
    final p = context.palette;
    Widget money(String label, TextEditingController c, String key, {String hint = '0.00'}) => MoneyField(label: context.t(label), controller: c, currency: _currency, hint: hint, error: _err(key), onChanged: (_) => _touch());
    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ToggleRow(icon: LucideIcons.receipt, title: context.t('رسوم التحويل'), subtitle: context.t('رسوم تُخصم عند التحويل من هذه المحفظة'), value: _fee, onChanged: (v) => setState(() {
            _fee = v;
            _dirty = true;
          })),
          if (_fee) ...[
            const SizedBox(height: 8),
            Segmented<String>(
              options: [('fixed', context.t('مبلغ ثابت')), ('percentage', context.t('نسبة')), ('per_unit', context.t('لكل شريحة'))],
              value: _method,
              onChanged: (m) => setState(() {
                _method = m;
                _dirty = true;
              }),
            ),
            const SizedBox(height: 14),
            if (_method == 'fixed') money('قيمة الرسوم', _fixed, 'transferFeeFixed'),
            if (_method == 'percentage') ...[
              MallyTextField(
                label: context.t('النسبة %'),
                controller: _percent,
                ltr: true,
                hint: '1.5',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: const [AmountInputFormatter(decimals: 4, maxWhole: 3)],
                error: _err('transferFeePercent'),
                onChanged: (_) => _touch(),
              ),
              const SizedBox(height: 12),
              money('مبلغ ثابت يُضاف (اختياري)', _fixed, 'transferFeeFixed'),
            ],
            if (_method == 'per_unit') ...[
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: money('الرسوم لكل شريحة', _perUnit, 'transferFeePerUnit')),
                const SizedBox(width: 10),
                Expanded(child: money('حجم الشريحة', _unit, 'transferFeeUnitAmount', hint: '1000')),
              ]),
              const SizedBox(height: 12),
              ChoiceGroup(label: context.t('عدّ الشرائح'), children: [
                for (final (v, l) in const [('proportional', 'بالتناسب'), ('ceiling', 'تقريب لأعلى'), ('floor', 'تقريب لأسفل')])
                  ChoicePill(label: context.t(l), selected: _rounding == v, onTap: () => setState(() {
                    _rounding = v;
                    _dirty = true;
                  })),
              ]),
            ],
            if (_method != 'fixed') ...[
              const SizedBox(height: 12),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: money('حد أدنى (اختياري)', _min, 'transferFeeMin')),
                const SizedBox(width: 10),
                Expanded(child: money('حد أقصى (اختياري)', _max, 'transferFeeMax')),
              ]),
            ],
            const SizedBox(height: 14),
            ChoiceGroup(label: context.t('من يدفع الرسوم'), children: [
              ChoicePill(label: context.t('المحفظة المرسلة'), selected: _payer == 'source', onTap: () => setState(() => _payer = 'source')),
              ChoicePill(label: context.t('المحفظة المستلمة'), selected: _payer == 'destination', onTap: () => setState(() => _payer = 'destination')),
            ]),
            const SizedBox(height: 8),
            Text(context.t('يحسب الخادم الرسوم عند كل تحويل وتُسجّل كمصروف منفصل.'), style: TextStyle(fontSize: 12, color: p.textMuted)),
          ],
        ],
      ),
    );
  }
}
