import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/api_client.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/cards/cards_repository.dart';
import '../../data/transactions/transaction_models.dart';
import '../../core/api/json.dart';
import '../../data/transactions/transaction_writes.dart' show convertForeign, ratePair;
import '../transactions/widgets/foreign_payment.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../../ui/widgets/money_text.dart';
import 'card_face.dart';

Future<String?> openCardForm(BuildContext context, {CreditCard? card}) => Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => _CardForm(card: card)));

Future<String?> openCardPurchase(BuildContext context, CreditCard card) => Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => _PurchaseForm(card: card)));

Future<String?> openCardPayment(BuildContext context, CreditCard card) => Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => _PaymentForm(card: card)));

int? _int(String s) => int.tryParse(s.trim());

/// A card's settings (web CreditCardForm): name, issuer, the last four digits
/// only (never the full number), the limit, how repayment works (a monthly
/// statement, or N days after each purchase), the minimum payment and what
/// happens past the limit. A new card also takes when tracking starts and what
/// was already owed.
class _CardForm extends StatefulWidget {
  const _CardForm({this.card});

  final CreditCard? card;

  @override
  State<_CardForm> createState() => _CardFormState();
}

class _CardFormState extends State<_CardForm> {
  late final CreditCard? _c = widget.card;
  late final _name = TextEditingController(text: _c?.name ?? '');
  late final _issuer = TextEditingController(text: _c?.issuer ?? '');
  late final _lastFour = TextEditingController(text: _c?.lastFour ?? '');
  late final _limit = TextEditingController(text: _c == null ? '' : _c.creditLimit.formatAbs().replaceAll(',', ''));
  late String _mode = _c?.repaymentMode ?? 'statement';
  late final _closingDay = TextEditingController(text: '${_c?.statementClosingDay ?? ''}');
  late String _dueRule = _c?.dueRule ?? 'days_after_close';
  late final _dueDays = TextEditingController(text: '${_c?.paymentDueDays ?? ''}');
  late final _dueDay = TextEditingController(text: '${_c?.paymentDueDay ?? ''}');
  late final _repaymentDays = TextEditingController(text: '${_c?.repaymentDays ?? ''}');
  late String _minType = _c?.minPaymentType ?? 'none';
  late final _minValue = TextEditingController(text: _c?.minPaymentValue ?? '');
  late String _overLimit = _c?.overLimitPolicy ?? 'block';
  late final _notes = TextEditingController(text: _c?.notes ?? '');
  final _initial = TextEditingController();
  // The look (web «مظهر البطاقة»): '' color = the default look.
  late final _nickname = TextEditingController(text: _c?.nickname ?? '');
  late String? _network = _c?.network;
  late String _color = _c?.color ?? '';
  late String _accent = _c?.accentColor ?? '';
  late String _numberDisplay = _c?.numberDisplay ?? 'last_four';
  late final _customColor = TextEditingController(text: _c?.color != null && !cardColorPresets.containsKey(_c!.color) ? _c.color! : '');
  DateTime _opening = DateTime(DateTime.now().year, DateTime.now().month, 1);
  Map<String, String> _errors = const {};
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;
  bool _dirty = false;

  @override
  void dispose() {
    for (final c in [_name, _issuer, _lastFour, _limit, _closingDay, _dueDays, _dueDay, _repaymentDays, _minValue, _notes, _initial, _nickname, _customColor]) {
      c.dispose();
    }
    super.dispose();
  }

  void _touch() => setState(() {
        _dirty = true;
        _errors = const {};
        _formError = null;
      });

  Future<void> _save() async {
    if (_phase != ButtonPhase.idle) return;
    final errors = <String, String>{
      if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب',
      'creditLimit': ?amountError(_limit.text),
      if (_lastFour.text.trim().isNotEmpty && !RegExp(r'^\d{4}$').hasMatch(_lastFour.text.trim())) 'lastFour': 'آخر 4 أرقام فقط',
      if (_mode == 'statement' && _int(_closingDay.text) == null) 'statementClosingDay': 'حدد يوم إغلاق الكشف',
      if (_mode == 'statement' && _dueRule == 'days_after_close' && _int(_dueDays.text) == null) 'paymentDueDays': 'حدد عدد الأيام حتى موعد السداد',
      if (_mode == 'statement' && _dueRule == 'fixed_day' && _int(_dueDay.text) == null) 'paymentDueDay': 'حدد يوم السداد',
      if (_mode == 'purchase_days' && _int(_repaymentDays.text) == null) 'repaymentDays': 'حدد عدد أيام السداد',
      if (_minType != 'none' && _minValue.text.trim().isEmpty) 'minPaymentValue': 'حدد الحد الأدنى للسداد',
      if (_c == null) 'initialBalance': ?amountError(_initial.text, required: false, allowZero: true),
      if (_color.startsWith('#') && !RegExp(r'^#[0-9a-f]{6}$').hasMatch(_color)) 'color': 'اكتب اللون بصيغة #RRGGBB',
    };
    if (errors.isNotEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() => _errors = errors);
    }
    FocusScope.of(context).unfocus();
    setState(() => _phase = ButtonPhase.loading);
    final draft = CardDraft(
      name: _name.text,
      issuer: _issuer.text,
      lastFour: _lastFour.text,
      creditLimit: _limit.text.trim(),
      repaymentMode: _mode,
      statementClosingDay: _int(_closingDay.text),
      dueRule: _dueRule,
      paymentDueDays: _int(_dueDays.text),
      paymentDueDay: _int(_dueDay.text),
      repaymentDays: _int(_repaymentDays.text),
      minPaymentType: _minType,
      minPaymentValue: _minValue.text.trim().isEmpty ? null : _minValue.text.trim(),
      overLimitPolicy: _overLimit,
      notes: _notes.text,
      openingDate: _opening,
      initialBalance: _initial.text.trim().isEmpty ? '0.00' : _initial.text.trim(),
      look: {
        'nickname': _nickname.text.trim().isEmpty ? null : _nickname.text.trim(),
        'network': _network,
        'color': _color.isEmpty ? null : _color,
        'accentColor': _accent.isEmpty ? null : _accent,
        'numberDisplay': _numberDisplay,
      },
    );
    final repos = Repos.of(context);
    try {
      if (_c == null) {
        await repos.cards.create(draft);
      } else {
        await repos.cards.update(_c.id, draft, keep: _c.raw);
      }
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted) Navigator.of(context).pop(_c == null ? 'تمت إضافة البطاقة' : 'تم حفظ التعديلات');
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

  Widget _day(String label, TextEditingController c, String key, {int max = 31}) => MallyTextField(
        label: context.t(label),
        controller: c,
        ltr: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        maxLength: max > 99 ? 3 : 2,
        error: _err(key),
        onChanged: (_) => _touch(),
      );

  static const _accents = ['#fbbf24', '#e5e7eb', '#f472b6', '#38bdf8', '#34d399'];

  /// «مظهر البطاقة» (web CardAppearanceFields): a live preview, the curated colours,
  /// a colour of your own, a chip accent, a nickname, the network and how the number shows.
  Widget _appearance(BuildContext context) {
    final p = context.palette;
    final current = _color.isEmpty ? defaultCardColor : _color;
    final custom = !cardColorPresets.containsKey(current);
    final isDefault = _color.isEmpty && _accent.isEmpty && _numberDisplay == 'last_four';
    void set(VoidCallback f) => setState(() {
          f();
          _dirty = true;
          _errors = const {};
        });
    Widget swatch({required List<Color> colors, required bool selected, required bool round, required VoidCallback onTap, required String label, Widget? child}) => Semantics(
          label: label,
          selected: selected,
          button: true,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors.length == 1 ? [colors[0], colors[0]] : colors),
                shape: round ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: round ? null : BorderRadius.circular(9),
                border: Border.all(color: selected ? p.textStrong : p.cardBorder, width: selected ? 2.4 : 1),
              ),
              child: child ?? (selected ? Icon(LucideIcons.check, size: 16, color: CardLook.of(current).ink) : null),
            ),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(context.t('معاينة'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textMuted)),
      const SizedBox(height: 6),
      CardFace(
        card: CardFaceData(
          name: _name.text.trim(),
          nickname: _nickname.text.trim(),
          issuer: _issuer.text.trim(),
          network: _network,
          lastFour: _lastFour.text.trim().isEmpty ? null : _lastFour.text.trim(),
          color: _color.isEmpty ? null : _color,
          accentColor: _accent.isEmpty ? null : _accent,
          numberDisplay: _numberDisplay,
          status: _c?.status ?? 'active',
        ),
      ),
      const SizedBox(height: 14),
      Text(context.t('لون البطاقة'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final e in cardColorPresets.entries)
          swatch(
            colors: [for (final s in e.value.$2) colorOf(s)],
            selected: current == e.key,
            round: !e.value.$3,
            label: e.key == defaultCardColor ? context.t('{0} (الافتراضي)', [context.t(e.value.$1)]) : context.t(e.value.$1),
            onTap: () => set(() {
              _color = e.key == defaultCardColor ? '' : e.key;
              _customColor.clear();
            }),
          ),
      ]),
      const SizedBox(height: 6),
      Text(custom ? context.t('لون مخصص — يُضبط لون النص تلقائياً ليبقى مقروءاً.') : context.t(cardColorPresets[current]!.$1), style: TextStyle(fontSize: 12, color: p.textMuted)),
      const SizedBox(height: 10),
      MallyTextField(
        label: context.t('لون مخصص'),
        controller: _customColor,
        ltr: true,
        hint: '#1E40AF',
        maxLength: 7,
        error: _err('color'),
        onChanged: (v) => set(() {
          final t = v.trim().toLowerCase();
          _color = t.isEmpty ? '' : (t.startsWith('#') ? t : '#$t');
        }),
      ),
      const SizedBox(height: 4),
      ToggleRow(title: context.t('لون مميز للشريحة'), value: _accent.isNotEmpty, onChanged: (v) => set(() => _accent = v ? _accents.first : '')),
      if (_accent.isNotEmpty)
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final a in _accents) swatch(colors: [colorOf(a)], selected: _accent == a, round: true, label: a, onTap: () => set(() => _accent = a)),
        ]),
      const SizedBox(height: 10),
      MallyTextField(label: context.t('اسم مختصر (اختياري)'), controller: _nickname, maxLength: 40, hint: context.t('مثال: بطاقة السفر'), error: _err('nickname'), onChanged: (_) => set(() {})),
      const SizedBox(height: 10),
      ChoiceGroup(label: context.t('شبكة البطاقة'), error: _err('network'), children: [
        ChoicePill(label: context.t('غير محددة'), selected: _network == null, onTap: () => set(() => _network = null)),
        for (final n in cardNetworkLabels.entries) ChoicePill(label: context.t(n.value), selected: _network == n.key, onTap: () => set(() => _network = n.key)),
      ]),
      const SizedBox(height: 10),
      ChoiceGroup(label: context.t('عرض رقم البطاقة'), children: [
        for (final d in cardNumberDisplayLabels.entries) ChoicePill(label: context.t(d.value), selected: _numberDisplay == d.key, onTap: () => set(() => _numberDisplay = d.key)),
      ]),
      const SizedBox(height: 6),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: isDefault
              ? null
              : () => set(() {
                    _color = '';
                    _accent = '';
                    _numberDisplay = 'last_four';
                    _customColor.clear();
                  }),
          icon: const Icon(LucideIcons.rotateCcw, size: 16),
          label: Text(context.t('المظهر الافتراضي')),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return FormPage(
      title: context.t(_c == null ? 'إضافة بطاقة' : 'إعدادات البطاقة'),
      saveLabel: context.t(_c == null ? 'إضافة' : 'حفظ التعديلات'),
      phase: _phase,
      dirty: _dirty,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: _save,
      children: [
        MallyTextField(label: context.t('اسم البطاقة'), controller: _name, maxLength: 60, icon: LucideIcons.creditCard, error: _err('name'), onChanged: (_) => _touch()),
        FormSection(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 3, child: MallyTextField(label: context.t('البنك (اختياري)'), controller: _issuer, maxLength: 60, error: _err('issuer'), onChanged: (_) => _touch())),
            const SizedBox(width: 10),
            Expanded(flex: 2, child: MallyTextField(label: context.t('آخر 4 أرقام'), controller: _lastFour, ltr: true, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 4, error: _err('lastFour'), onChanged: (_) => _touch())),
          ]),
        ),
        Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('لا تكتب رقم البطاقة كاملاً أو الرقم السري أبداً.'), style: TextStyle(fontSize: 12, color: p.textMuted))),
        FormSection(label: context.t('مظهر البطاقة'), child: _appearance(context)),
        FormSection(child: MoneyField(label: context.t('الحد الائتماني'), controller: _limit, error: _err('creditLimit'), onChanged: (_) => _touch())),
        FormSection(
          label: context.t('طريقة السداد'),
          child: Segmented<String>(options: [('statement', context.t('كشف شهري')), ('purchase_days', context.t('أيام بعد الشراء'))], value: _mode, onChanged: (v) {
            setState(() => _mode = v);
            _touch();
          }),
        ),
        if (_mode == 'statement') ...[
          FormSection(child: _day('يوم إغلاق الكشف', _closingDay, 'statementClosingDay')),
          FormSection(
            child: ChoiceGroup(label: context.t('موعد السداد'), children: [
              ChoicePill(label: context.t('بعد الإغلاق بأيام'), selected: _dueRule == 'days_after_close', onTap: () => setState(() => _dueRule = 'days_after_close')),
              ChoicePill(label: context.t('يوم ثابت في الشهر'), selected: _dueRule == 'fixed_day', onTap: () => setState(() => _dueRule = 'fixed_day')),
            ]),
          ),
          FormSection(child: _dueRule == 'days_after_close' ? _day('عدد الأيام بعد الإغلاق', _dueDays, 'paymentDueDays') : _day('يوم السداد', _dueDay, 'paymentDueDay')),
        ] else
          FormSection(child: _day('عدد أيام السداد بعد كل شراء', _repaymentDays, 'repaymentDays', max: 120)),
        FormSection(
          child: ChoiceGroup(label: context.t('الحد الأدنى للسداد'), children: [
            for (final (v, l) in const [('none', 'بدون'), ('fixed', 'مبلغ ثابت'), ('percent', 'نسبة من المستحق')]) ChoicePill(label: context.t(l), selected: _minType == v, onTap: () => setState(() => _minType = v)),
          ]),
        ),
        if (_minType == 'fixed') FormSection(top: 10, child: MoneyField(label: context.t('المبلغ'), controller: _minValue, error: _err('minPaymentValue'), onChanged: (_) => _touch())),
        if (_minType == 'percent')
          FormSection(
            top: 10,
            child: MallyTextField(label: context.t('النسبة %'), controller: _minValue, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: const [AmountInputFormatter(maxWhole: 3)], error: _err('minPaymentValue'), onChanged: (_) => _touch()),
          ),
        FormSection(
          child: ChoiceGroup(label: context.t('عند تجاوز الحد'), children: [
            ChoicePill(label: context.t('رفض الشراء'), selected: _overLimit == 'block', onTap: () => setState(() => _overLimit = 'block')),
            ChoicePill(label: context.t('تنبيه فقط'), selected: _overLimit == 'warn', onTap: () => setState(() => _overLimit = 'warn')),
          ]),
        ),
        if (_c == null) ...[
          FormSection(child: DateChoice(label: context.t('بداية المتابعة'), value: _opening, lastDate: DateTime.now(), onChanged: (d) => setState(() => _opening = d))),
          FormSection(child: MoneyField(label: context.t('مستحق سابق على البطاقة (اختياري)'), controller: _initial, error: _err('initialBalance'), onChanged: (_) => _touch())),
        ],
        FormSection(child: MallyTextField(label: context.t('ملاحظات (اختياري)'), controller: _notes, maxLines: 2, onChanged: (_) => _touch())),
      ],
    );
  }
}

/// A purchase on the card (POST /credit-cards/:id/purchases): an expense of the card's own ledger.
class _PurchaseForm extends StatefulWidget {
  const _PurchaseForm({required this.card});

  final CreditCard card;

  @override
  State<_PurchaseForm> createState() => _PurchaseFormState();
}

class _PurchaseFormState extends State<_PurchaseForm> {
  final _requestId = ApiClient.requestId();
  final _amount = TextEditingController();
  final _description = TextEditingController();
  DateTime _date = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  int? _category;
  List<RefOption>? _categories;
  Map<String, String> _errors = const {};
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;

  /// «الشراء كان بعملة تانية» (server 0142): [_amount] then holds what was paid, in [_foreignCurrency].
  bool _foreignOn = false;
  String _foreignCurrency = '';
  final _foreignRate = TextEditingController();
  List<Json> _savedRates = const [];
  List<String> _currencies = const [];

  String get _cardCurrency => widget.card.currency;
  bool get _foreignActive => _foreignOn && _foreignCurrency.isNotEmpty && _foreignCurrency != _cardCurrency;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final repos = Repos.of(context);
      // The categories show as soon as they arrive; the saved rates and the currencies whenever they do.
      final rates = loadSavedRates(repos), currencies = loadPurchaseCurrencies(repos);
      final options = await repos.transactions.fetchFilterOptions();
      if (mounted) setState(() => _categories = options.categories);
      final r = await rates, c = await currencies;
      if (mounted) {
        setState(() {
          _savedRates = r;
          _currencies = c;
          if (_foreignActive && _foreignRate.text.trim().isEmpty) _foreignRate.text = savedRateFor(r, _foreignCurrency, _cardCurrency, _date);
        });
      }
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    _foreignRate.dispose();
    super.dispose();
  }

  void _toggleForeign(bool on) => setState(() {
        _foreignOn = on;
        _errors = const {};
        if (!on) return;
        final choices = foreignChoices(_currencies, _cardCurrency, _foreignCurrency);
        if (_foreignCurrency.isEmpty || _foreignCurrency == _cardCurrency) _foreignCurrency = choices.isEmpty ? '' : choices.first;
        if (_foreignRate.text.trim().isEmpty && _foreignCurrency.isNotEmpty) _foreignRate.text = savedRateFor(_savedRates, _foreignCurrency, _cardCurrency, _date);
      });

  Future<void> _save() async {
    if (_phase != ButtonPhase.idle) return;
    final errors = <String, String>{'amount': ?amountError(_amount.text), if (_category == null) 'categoryId': 'اختر التصنيف'};
    var charged = _foreignActive ? convertForeign(_amount.text, _foreignCurrency, _cardCurrency, _foreignRate.text) : null;
    if (_foreignActive) {
      final rateError = foreignRateError(_foreignRate.text);
      if (rateError != null) {
        errors['foreign.rate'] = rateError;
      } else if (!errors.containsKey('amount') && charged == null) {
        errors['amount'] = 'المبلغ بعد التحويل أقل من أن يُسجّل';
      }
    }
    if (errors.isNotEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() => _errors = errors);
    }
    // Another currency: the rate is confirmed (and can be changed) before every save.
    if (charged != null) {
      FocusScope.of(context).unfocus();
      final ok = await confirmForeignRate(context, paid: Money.parse(_amount.text.trim()), currency: _foreignCurrency, rate: _foreignRate, amount: _amount, walletCurrency: _cardCurrency, walletName: widget.card.name);
      if (!ok || !mounted) return;
      charged = convertForeign(_amount.text, _foreignCurrency, _cardCurrency, _foreignRate.text);
      if (charged == null) return;
    }
    setState(() => _phase = ButtonPhase.loading);
    final repos = Repos.of(context);
    try {
      await repos.cards.addPurchase(
        widget.card.id,
        date: _date,
        // Another currency: the card's amount (the server works it out again from what was paid and the rate).
        amount: charged?.toString() ?? _amount.text.trim(),
        categoryId: _category!,
        description: _description.text,
        requestId: _requestId,
        foreign: charged == null ? null : {'amount': _amount.text.trim(), 'currency': _foreignCurrency, 'rate': _foreignRate.text.trim()},
      );
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted) Navigator.of(context).pop('تم تسجيل الشراء');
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
    final f = widget.card.figures;
    return FormPage(
      title: context.t('شراء بالبطاقة'),
      saveLabel: context.t('حفظ'),
      phase: _phase,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: _categories == null ? null : _save,
      children: [
        Row(children: [Text('${context.t('المتاح')}: ', style: TextStyle(fontSize: 12.5, color: p.textMuted)), MoneyText(f.available, currency: widget.card.currency, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.text))]),
        const SizedBox(height: 10),
        MoneyField(label: context.t('المبلغ'), controller: _amount, currency: _foreignActive ? _foreignCurrency : widget.card.currency, large: true, error: _err('amount'), onChanged: (_) => setState(() => _errors = const {})),
        FormSection(
          top: 8,
          child: ForeignPaymentSection(
            on: _foreignOn,
            onToggle: _toggleForeign,
            currency: _foreignCurrency,
            onCurrency: (c) => setState(() {
              _foreignCurrency = c;
              _foreignRate.text = savedRateFor(_savedRates, c, _cardCurrency, _date);
            }),
            choices: foreignChoices(_currencies, _cardCurrency, _foreignCurrency),
            rate: _foreignRate,
            amount: _amount,
            walletCurrency: _cardCurrency,
            walletName: widget.card.name,
            currencyError: _err('foreign.currency'),
            rateError: _err('foreign.rate'),
            onEdited: () => setState(() => _errors = const {}),
          ),
        ),
        if (_categories != null)
          FormSection(
            child: ChoiceGroup(label: context.t('التصنيف'), error: _err('categoryId'), children: [
              for (final c in _categories!) ChoicePill(label: c.name, dot: c.color == null ? null : Color(c.color!), selected: _category == c.id, onTap: () => setState(() => _category = c.id)),
            ]),
          ),
        FormSection(child: DateChoice(value: _date, onChanged: (d) => setState(() => _date = d))),
        FormSection(child: MallyTextField(label: context.t('الوصف (اختياري)'), controller: _description, maxLength: 200)),
      ],
    );
  }
}

/// A payment to the card from a wallet (POST /credit-cards/:id/repayments).
class _PaymentForm extends StatefulWidget {
  const _PaymentForm({required this.card});

  final CreditCard card;

  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  final _requestId = ApiClient.requestId();
  late final _amount = TextEditingController(text: (widget.card.figures.nextDue?.amount ?? widget.card.figures.outstanding).formatAbs().replaceAll(',', ''));
  final _rate = TextEditingController();
  DateTime _date = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  int? _walletId;
  List<Wallet>? _wallets;
  Map<String, String> _errors = const {};
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final list = await Repos.of(context).wallets.list();
      if (!mounted) return;
      setState(() {
        _wallets = [for (final w in list) if (w.isActive && !w.isCreditCard) w];
        _walletId = _wallets!.where((w) => w.currency == widget.card.currency).firstOrNull?.id ?? _wallets!.firstOrNull?.id;
      });
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _rate.dispose();
    super.dispose();
  }

  Wallet? get _wallet => _wallets?.where((w) => w.id == _walletId).firstOrNull;
  bool get _conversion => _wallet != null && _wallet!.currency != widget.card.currency;

  Future<void> _save() async {
    if (_phase != ButtonPhase.idle) return;
    final errors = <String, String>{'amount': ?amountError(_amount.text), if (_walletId == null) 'fromWalletId': 'اختر المحفظة', if (_conversion && _rate.text.trim().isEmpty) 'exchangeRate': 'أدخل سعر الصرف'};
    if (errors.isNotEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() => _errors = errors);
    }
    setState(() => _phase = ButtonPhase.loading);
    final repos = Repos.of(context);
    try {
      await repos.cards.addRepayment(widget.card.id, fromWalletId: _walletId!, date: _date, amount: _amount.text.trim(), exchangeRate: _conversion ? _rate.text.trim() : null, requestId: _requestId);
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted) Navigator.of(context).pop('تم تسجيل السداد');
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
    final f = widget.card.figures;
    return FormPage(
      title: context.t('سداد البطاقة'),
      saveLabel: context.t('حفظ'),
      phase: _phase,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: _wallets == null ? null : _save,
      children: [
        GlassSurface(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Expanded(child: Text(widget.card.name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong))),
            Text('${context.t('المستحق')} ', style: TextStyle(fontSize: 12.5, color: p.textMuted)),
            MoneyText(f.outstanding, currency: widget.card.currency, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.cardDebt)),
          ]),
        ),
        FormSection(child: MoneyField(label: context.t('المبلغ'), controller: _amount, currency: widget.card.currency, large: true, error: _err('amount'))),
        if (_wallets != null)
          FormSection(
            child: ChoiceGroup(label: context.t('من محفظة'), error: _err('fromWalletId'), children: [
              for (final w in _wallets!) ChoicePill(label: w.currency == 'EGP' ? w.name : '${w.name} · ${w.currency}', dot: Color(w.color), selected: _walletId == w.id, onTap: () => setState(() => _walletId = w.id)),
            ]),
          ),
        if (_conversion)
          FormSection(
            child: Builder(builder: (context) {
              final (base, quote) = ratePair(_wallet!.currency, widget.card.currency);
              return MallyTextField(label: '${context.t('سعر الصرف')} ($base/$quote)', controller: _rate, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: const [AmountInputFormatter(decimals: 6)], error: _err('exchangeRate'));
            }),
          ),
        FormSection(child: DateChoice(value: _date, lastDate: DateTime.now(), onChanged: (d) => setState(() => _date = d))),
      ],
    );
  }
}
