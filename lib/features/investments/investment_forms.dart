import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/investments/investments_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/money_field.dart';
import '../payday/payday_forms.dart' show PickDate;
import '../planning/common.dart';
import '../wealth/kit.dart';
import 'market_labels.dart';

/// A new portfolio (with optional starting capital, from a wallet or not), or its name and description.
class PortfolioFormScreen extends StatefulWidget {
  const PortfolioFormScreen({super.key, this.portfolio});

  final PortfolioDetail? portfolio;

  @override
  State<PortfolioFormScreen> createState() => _PortfolioFormScreenState();
}

class _PortfolioFormScreenState extends State<PortfolioFormScreen> with FormStateKit {
  late final _name = TextEditingController(text: widget.portfolio?.name ?? '');
  late final _description = TextEditingController(text: widget.portfolio?.description ?? '');
  final _capital = TextEditingController();
  DateTime _on = today();
  int? _walletId;
  List<Wallet>? _wallets;

  @override
  void initState() {
    super.initState();
    if (widget.portfolio == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final w = await movableWallets(context);
        if (mounted) setState(() => _wallets = w);
      });
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _description, _capital]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final edit = widget.portfolio;
    return FormPage(
      title: context.t(edit == null ? 'محفظة جديدة' : 'تعديل المحفظة'),
      saveLabel: context.t(edit == null ? 'إنشاء' : 'حفظ'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: () {
        final found = {
          if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب',
          if (_capital.text.trim().isNotEmpty && !amountOk(_capital.text)) 'initialCapital': 'أدخل مبلغاً صحيحاً',
          if (_walletId != null && _capital.text.trim().isEmpty) 'initialCapital': 'حدد رأس المال الذي سيُخصم من المحفظة',
        };
        if (invalid(found)) return;
        final repos = Repos.of(context);
        submit(
          () async => edit == null
              ? await repos.investments.createPortfolio({'name': _name.text.trim(), 'description': _description.text.trim(), 'initialCapital': _capital.text.trim().isEmpty ? null : _capital.text.trim(), 'initialDate': isoDay(_on), 'initialWalletId': _walletId})
              : await repos.investments.updatePortfolio(edit.id, {'name': _name.text.trim(), 'description': _description.text.trim()}),
          edit == null ? 'تم إنشاء المحفظة' : 'تم الحفظ',
        );
      },
      children: [
        MallyTextField(label: context.t('اسم المحفظة'), controller: _name, maxLength: 60, hint: context.t('مثال: حسابي في ثاندر'), error: err('name'), onChanged: (_) => touch()),
        FormSection(child: MallyTextField(label: context.t('الوصف (اختياري)'), controller: _description, maxLength: 500, onChanged: (_) => touch())),
        if (edit == null) ...[
          FormSection(child: MoneyField(label: context.t('رأس المال الأولي (اختياري)'), controller: _capital, error: err('initialCapital'), onChanged: (_) => touch())),
          FormSection(child: PickDate(label: context.t('تاريخ الإيداع'), value: _on, onChanged: (d) => setState(() => _on = d))),
          FormSection(child: WalletChoice(label: context.t('يُخصم من محفظة (اختياري)'), wallets: _wallets, value: _walletId, noneLabel: 'تمويل مستقل', onChanged: (v) => setState(() => _walletId = v))),
          FormSection(child: Notice(text: context.t('الإيداع من محفظة تحويل لاستثماراتك وليس مصروفاً: ينقص رصيد المحفظة ويزيد نقدية محفظة الاستثمار بنفس المبلغ.'))),
        ],
      ],
    );
  }
}

/// A buy or a sell: shares × price + fees and taxes; the server works out the cost and the result.
class TradeFormScreen extends StatefulWidget {
  const TradeFormScreen({super.key, required this.portfolio, required this.type, this.assetId});

  final PortfolioDetail portfolio;
  final String type;
  final int? assetId;

  @override
  State<TradeFormScreen> createState() => _TradeFormScreenState();
}

class _TradeFormScreenState extends State<TradeFormScreen> with FormStateKit {
  final _quantity = TextEditingController();
  final _price = TextEditingController();
  final _fees = TextEditingController(text: '0');
  final _taxes = TextEditingController(text: '0');
  final _notes = TextEditingController();
  late int? _assetId = widget.assetId ?? _choices.firstOrNull?.id;
  DateTime _on = today();
  bool _newCapital = false;

  bool get _buy => widget.type == 'buy';

  List<({int id, String name, String? symbol, String? sector, String type, bool auto})> get _choices {
    if (_buy) return widget.portfolio.assets;
    final held = {for (final h in widget.portfolio.holdings) if (h.open) h.assetId};
    return [for (final a in widget.portfolio.assets) if (held.contains(a.id)) a];
  }

  @override
  void dispose() {
    for (final c in [_quantity, _price, _fees, _taxes, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  /// gross = shares × price (exact, rounded to piasters like the server); net = gross ± fees and taxes.
  ({Money gross, Money net})? get _preview {
    if (!decimalOk(_quantity.text) || !decimalOk(_price.text) || !amountOk(_fees.text, allowZero: true) || !amountOk(_taxes.text, allowZero: true)) return null;
    final gross = Money.parse((Money.parse(_quantity.text.trim()).value * Money.parse(_price.text.trim()).value).round(scale: 2).toString());
    final costs = Money.parse(_fees.text.trim()) + Money.parse(_taxes.text.trim());
    return (gross: gross, net: _buy ? gross + costs : gross - costs);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final held = widget.portfolio.holdings.where((h) => h.assetId == _assetId && h.open).firstOrNull;
    final preview = _preview;
    return FormPage(
      title: context.t(_buy ? 'شراء' : 'بيع'),
      saveLabel: context.t(_buy ? 'تسجيل الشراء' : 'تسجيل البيع'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: () {
        final found = {
          if (_assetId == null) 'assetId': 'اختر السهم',
          if (!decimalOk(_quantity.text)) 'quantity': 'عدد الأسهم رقم موجب بحد أقصى 4 منازل عشرية',
          if (!decimalOk(_price.text)) 'unitPrice': 'السعر رقم موجب بحد أقصى 4 منازل عشرية',
          if (!amountOk(_fees.text, allowZero: true)) 'fees': 'أدخل مبلغاً صحيحاً',
          if (!amountOk(_taxes.text, allowZero: true)) 'taxes': 'أدخل مبلغاً صحيحاً',
        };
        if (invalid(found)) return;
        submit(
          () => Repos.of(context).investments.record(widget.portfolio.id, {
            'type': widget.type,
            'tradeDate': isoDay(_on),
            'assetId': _assetId,
            'quantity': _quantity.text.trim(),
            'unitPrice': _price.text.trim(),
            'fees': _fees.text.trim(),
            'taxes': _taxes.text.trim(),
            'notes': _notes.text.trim(),
            if (_buy) 'fundFromNewCapital': _newCapital,
          }),
          _buy ? 'تم تسجيل الشراء' : 'تم تسجيل البيع',
        );
      },
      children: [
        if (_choices.isEmpty)
          Notice(text: context.t(_buy ? 'أضف السهم إلى المحفظة أولاً («سهم»).' : 'لا توجد أسهم محتفظ بها للبيع.'), tone: Tone.warn)
        else
          ChoiceGroup(label: context.t('السهم'), error: err('assetId'), children: [
            for (final a in _choices) ChoicePill(label: a.symbol ?? a.name, selected: _assetId == a.id, onTap: () => setState(() => _assetId = a.id)),
          ]),
        if (held != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t('محتفظ به {0} سهم بمتوسط {1}', [held.quantity, held.averageCost ?? '—']), style: TextStyle(fontSize: 12.5, color: p.textMuted))),
        FormSection(child: MallyTextField(label: context.t('عدد الأسهم'), controller: _quantity, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('quantity'), onChanged: (_) => touch())),
        FormSection(child: MallyTextField(label: context.t('سعر السهم'), controller: _price, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('unitPrice'), onChanged: (_) => touch())),
        FormSection(child: MoneyField(label: context.t('العمولة والرسوم'), controller: _fees, error: err('fees'), onChanged: (_) => touch())),
        FormSection(child: MoneyField(label: context.t('الضرائب'), controller: _taxes, error: err('taxes'), onChanged: (_) => touch())),
        FormSection(child: PickDate(label: context.t('تاريخ التنفيذ'), value: _on, onChanged: (d) => setState(() => _on = d))),
        if (_buy)
          FormSection(
            child: ToggleRow(icon: LucideIcons.wallet, title: context.t('تمويل من رأس مال جديد'), subtitle: context.t('يُسجل إيداع بنفس التكلفة في نفس اليوم (بدون محفظة).'), value: _newCapital, onChanged: (v) => setState(() => _newCapital = v)),
          ),
        FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLength: 500, onChanged: (_) => touch())),
        if (preview != null)
          FormSection(
            child: Notice(
              text: _buy
                  ? context.t('القيمة {0} + الرسوم والضرائب = تكلفة {1} تُخصم من نقدية المحفظة.', [moneyLabel(context, preview.gross), moneyLabel(context, preview.net)])
                  : context.t('القيمة {0} − الرسوم والضرائب = صافي {1}. الربح المحقق يحسبه الخادم بمتوسط التكلفة.', [moneyLabel(context, preview.gross), moneyLabel(context, preview.net)]),
            ),
          ),
      ],
    );
  }
}

/// A dividend received (net of nothing: the gross, fees and taxes as written).
class DividendFormScreen extends StatefulWidget {
  const DividendFormScreen({super.key, required this.portfolio});

  final PortfolioDetail portfolio;

  @override
  State<DividendFormScreen> createState() => _DividendFormScreenState();
}

class _DividendFormScreenState extends State<DividendFormScreen> with FormStateKit {
  final _amount = TextEditingController();
  final _taxes = TextEditingController(text: '0');
  late int? _assetId = widget.portfolio.holdings.where((h) => h.open).firstOrNull?.assetId;
  DateTime _on = today();

  @override
  void dispose() {
    _amount.dispose();
    _taxes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('توزيعات أرباح'),
        saveLabel: context.t('تسجيل'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (!amountOk(_amount.text)) 'amount': 'أدخل مبلغاً صحيحاً', if (!amountOk(_taxes.text, allowZero: true)) 'taxes': 'أدخل مبلغاً صحيحاً'})) return;
          submit(() => Repos.of(context).investments.record(widget.portfolio.id, {'type': 'dividend', 'tradeDate': isoDay(_on), 'assetId': _assetId, 'amount': _amount.text.trim(), 'taxes': _taxes.text.trim()}), 'تم تسجيل التوزيعات');
        },
        children: [
          ChoiceGroup(label: context.t('السهم'), children: [
            ChoicePill(label: context.t('غير محدد'), selected: _assetId == null, onTap: () => setState(() => _assetId = null)),
            for (final a in widget.portfolio.assets) ChoicePill(label: a.symbol ?? a.name, selected: _assetId == a.id, onTap: () => setState(() => _assetId = a.id)),
          ]),
          FormSection(child: MoneyField(label: context.t('المبلغ المستلم'), controller: _amount, error: err('amount'), onChanged: (_) => touch())),
          FormSection(child: MoneyField(label: context.t('الضرائب'), controller: _taxes, error: err('taxes'), onChanged: (_) => touch())),
          FormSection(child: PickDate(label: context.t('تاريخ الصرف'), value: _on, onChanged: (d) => setState(() => _on = d))),
          FormSection(child: Notice(text: context.t('التوزيعات تدخل نقدية المحفظة وتُحسب في عائدها مرة واحدة، ولا تُضاف دخلاً في محافظك حتى تسحبها.'))),
        ],
      );
}

/// Money into or out of the portfolio's cash — from or to a wallet (a transfer, never income or an expense) or standalone.
class CashFormScreen extends StatefulWidget {
  const CashFormScreen({super.key, required this.portfolio, required this.type});

  final PortfolioDetail portfolio;
  final String type;

  @override
  State<CashFormScreen> createState() => _CashFormScreenState();
}

class _CashFormScreenState extends State<CashFormScreen> with FormStateKit {
  final _amount = TextEditingController();
  DateTime _on = today();
  int? _walletId;
  List<Wallet>? _wallets;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final w = await movableWallets(context);
      if (mounted) setState(() => _wallets = w);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final deposit = widget.type == 'deposit';
    return FormPage(
      title: context.t(deposit ? 'إيداع في المحفظة' : 'سحب من المحفظة'),
      saveLabel: context.t('تسجيل'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: () {
        if (invalid({if (!amountOk(_amount.text)) 'amount': 'أدخل مبلغاً صحيحاً'})) return;
        submit(() => Repos.of(context).investments.record(widget.portfolio.id, {'type': widget.type, 'tradeDate': isoDay(_on), 'amount': _amount.text.trim(), 'walletId': _walletId}), 'تم التسجيل');
      },
      children: [
        Text(context.t('النقدية المتاحة {0}', [moneyLabel(context, widget.portfolio.available ?? widget.portfolio.figures.cash)]), style: TextStyle(color: context.palette.textMuted)),
        FormSection(child: MoneyField(label: context.t('المبلغ'), controller: _amount, error: err('amount'), onChanged: (_) => touch())),
        FormSection(child: PickDate(label: context.t('التاريخ'), value: _on, onChanged: (d) => setState(() => _on = d))),
        FormSection(child: WalletChoice(label: context.t(deposit ? 'من محفظة (اختياري)' : 'إلى محفظة (اختياري)'), wallets: _wallets, value: _walletId, noneLabel: 'بدون محفظة', error: err('walletId'), onChanged: (v) => setState(() => _walletId = v))),
        FormSection(child: Notice(text: context.t('مع محفظة: تحويل بين محافظك واستثماراتك (ليس دخلاً ولا مصروفاً). بدون محفظة: رأس مال يدخل أو يخرج من المحفظة الاستثمارية وحدها.'))),
      ],
    );
  }
}

/// A day's price of one stock (a manual price; the licensed provider's prices come from the server when it has one).
class PriceFormScreen extends StatefulWidget {
  const PriceFormScreen({super.key, required this.portfolio, this.assetId});

  final PortfolioDetail portfolio;
  final int? assetId;

  @override
  State<PriceFormScreen> createState() => _PriceFormScreenState();
}

class _PriceFormScreenState extends State<PriceFormScreen> with FormStateKit {
  final _price = TextEditingController();
  /// Listed stocks are priced automatically: only the others take a typed price.
  late final _typed = [for (final a in widget.portfolio.assets) if (!a.auto) a];
  late int? _assetId = widget.assetId ?? _typed.firstOrNull?.id;
  DateTime _on = today();

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('تسجيل سعر'),
        saveLabel: context.t('حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          if (invalid({if (_assetId == null) 'assetId': 'اختر السهم', if (!decimalOk(_price.text)) 'price': 'السعر رقم موجب بحد أقصى 4 منازل عشرية'})) return;
          submit(() => Repos.of(context).investments.setPrice(_assetId!, price: _price.text.trim(), date: _on), 'تم حفظ السعر');
        },
        children: [
          ChoiceGroup(label: context.t('السهم'), error: err('assetId'), children: [
            for (final a in _typed) ChoicePill(label: a.symbol ?? a.name, selected: _assetId == a.id, onTap: () => setState(() => _assetId = a.id)),
          ]),
          FormSection(child: MallyTextField(label: context.t('السعر'), controller: _price, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), error: err('price'), onChanged: (_) => touch())),
          FormSection(child: PickDate(label: context.t('تاريخ السعر'), value: _on, onChanged: (d) => setState(() => _on = d))),
          FormSection(child: Notice(text: context.t('سعر الإغلاق كما تراه في تطبيق السمسرة أو موقع البورصة. يُستخدم لتقييم الأسهم والربح غير المحقق فقط.'))),
          FormSection(child: Notice(text: context.t('أسعار الأسهم المقيدة في البورصة بتيجي تلقائياً — هنا بتسجل أسعار الصناديق والأسهم اللي مش بتيجي تلقائياً.'))),
        ],
      );
}

/// A stock added to the portfolio without buying it (it appears in the watchlist until you hold it).
class AddStockFormScreen extends StatefulWidget {
  const AddStockFormScreen({super.key, required this.portfolioId});

  final int portfolioId;

  @override
  State<AddStockFormScreen> createState() => _AddStockFormScreenState();
}

class _AddStockFormScreenState extends State<AddStockFormScreen> with FormStateKit {
  final _name = TextEditingController();
  final _symbol = TextEditingController();
  final _sector = TextEditingController();
  final _find = TextEditingController();
  String _type = 'stock';
  /// The stock picked from the list of EGX stocks (its symbol is the list's).
  SecurityHit? _picked;
  List<SecurityHit> _hits = const [];
  Timer? _wait;

  @override
  void dispose() {
    _wait?.cancel();
    for (final c in [_name, _symbol, _sector, _find]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Search the list a moment after typing stops; the latest answer only.
  void _search(String text) {
    _wait?.cancel();
    final q = text.trim();
    if (q.isEmpty) return setState(() => _hits = const []);
    _wait = Timer(const Duration(milliseconds: 300), () async {
      final repos = Repos.of(context);
      try {
        final hits = await repos.investments.searchSecurities(q);
        if (mounted && _find.text.trim() == q) setState(() => _hits = hits.take(8).toList());
      } catch (_) {
        // Offline or refused: the name and symbol can still be typed.
      }
    });
  }

  void _pick(SecurityHit h) => setState(() {
        _picked = h;
        _hits = const [];
        _find.clear();
        _name.text = h.name;
        _symbol.text = h.symbol;
        // Your own classification, suggested from the list's industry when you have none yet.
        if (_sector.text.trim().isEmpty) _sector.text = industryLabel(context, h.industry) ?? '';
        touch();
      });

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('إضافة سهم'),
        saveLabel: context.t('إضافة'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: () {
          final symbol = _symbol.text.trim().toUpperCase();
          if (invalid({if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب', if (symbol.isNotEmpty && !RegExp(r'^[A-Z0-9.]{1,20}$').hasMatch(symbol)) 'symbol': 'الرمز من حروف إنجليزية وأرقام فقط (حتى 20)'})) return;
          final picked = _picked;
          submit(
            () => Repos.of(context).investments.addStock(widget.portfolioId, {
              'name': _name.text.trim(),
              if (picked != null) 'securityId': picked.id else 'symbol': symbol,
              'sector': _sector.text.trim(),
              'assetType': _type,
            }),
            'تمت إضافة السهم',
          );
        },
        children: [
          MallyTextField(label: context.t('ابحث في قائمة أسهم البورصة المصرية (EGX)'), controller: _find, hint: context.t('اسم السهم أو رمزه'), icon: LucideIcons.search, onChanged: _search),
          for (final h in _hits)
            ListTile(
              dense: true,
              title: Text(h.name),
              subtitle: h.industry == null ? null : Text(industryLabel(context, h.industry)!),
              trailing: Text(h.symbol, style: const TextStyle(fontWeight: FontWeight.w800)),
              onTap: () => _pick(h),
            ),
          if (_picked case final picked?)
            FormSection(
              child: Row(children: [
                Expanded(child: Text(context.t('سهم من القائمة: {0}', [picked.symbol]), style: TextStyle(fontWeight: FontWeight.w700, color: context.palette.brandText))),
                TextButton(onPressed: () => setState(() => _picked = null), child: Text(context.t('إلغاء الاختيار'))),
              ]),
            ),
          FormSection(child: MallyTextField(label: context.t('اسم الشركة'), controller: _name, maxLength: 120, hint: context.t('مثال: البنك التجاري الدولي'), error: err('name'), onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('الرمز (اختياري)'), controller: _symbol, ltr: true, maxLength: 20, hint: 'COMI', error: err('symbol'), enabled: _picked == null, onChanged: (_) => touch())),
          FormSection(child: MallyTextField(label: context.t('القطاع (اختياري)'), controller: _sector, maxLength: 60, hint: context.t('مثال: بنوك'), onChanged: (_) => touch())),
          FormSection(
            child: ChoiceGroup(label: context.t('النوع'), children: [
              for (final t in assetTypeLabels.keys) ChoicePill(label: context.t(assetTypeLabels[t]!), selected: _type == t, onTap: () => setState(() => _type = t)),
            ]),
          ),
        ],
      );
}

/// The values of a JSON body as the server expects them (kept here for the forms' tests).
Json cleanBody(Json body) => {for (final e in body.entries) if (e.value != null) e.key: e.value};
