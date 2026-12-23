import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../app/repositories.dart' show AppRepositories;
import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/transactions/transaction_models.dart';
import '../../data/transactions/transaction_writes.dart';
import '../../data/wallets/payment_instruments.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';
import 'widgets/foreign_payment.dart';
import 'widgets/tx_row.dart' show tagDot;

enum FormKind {
  expense('مصروف'),
  income('دخل'),
  transfer('تحويل');

  const FormKind(this.label);

  final String label;
}

/// Opens the form; resolves to a confirmation message (Arabic key) once the server saved, or null.
Future<String?> openTxForm(BuildContext context, {FormKind kind = FormKind.expense, TxRecord? record, Transfer? transfer, int? walletId, int? categoryId}) =>
    Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => TxFormScreen(kind: kind, record: record, transfer: transfer, walletId: walletId, categoryId: categoryId)));

/// Recording or changing income, an expense or a transfer (web
/// TransactionFormModal / TransferFormModal), amount first. Nothing changes on
/// the phone until the server confirms; the save carries one requestId for the
/// whole time the form is open, so a retry after a dropped connection can never
/// record it twice. Fees are the server's: the form only says whether to apply them.
class TxFormScreen extends StatefulWidget {
  const TxFormScreen({super.key, this.kind = FormKind.expense, this.record, this.transfer, this.walletId, this.prefill, this.categoryId});

  final FormKind kind;
  final TxRecord? record;
  final Transfer? transfer;

  /// Start with this wallet (opened from a wallet).
  final int? walletId;

  /// A new record started from what something else read (a bank message): every field stays editable.
  final TxPrefill? prefill;

  /// A new expense started on this category (a home-screen widget's button); still editable.
  final int? categoryId;

  @override
  State<TxFormScreen> createState() => _TxFormScreenState();
}

/// What a new record starts with (a bank message's amount, day, wallet and card); the user checks and saves it.
/// The accounts a record's «دفعت من» / «استلمت في» / «من محفظة» offers: the wallets, then — for an expense only —
/// the credit cards (as on the website; the server applies the card's pause and limit). The one already chosen
/// ([keep]) always stays.
List<Wallet> payFromAccounts(List<Wallet> wallets, FormKind kind, {int? keep}) => [
      for (final w in wallets) if (!w.isCreditCard) w,
      for (final w in wallets) if (w.isCreditCard && (kind == FormKind.expense || w.id == keep)) w,
    ];

class TxPrefill {
  const TxPrefill({required this.amount, required this.date, this.walletId, this.instrumentId, this.description, this.toWalletId, this.toInstrumentId, this.currency});

  final String amount;

  /// The currency the amount is in (a bank message's): another than the wallet's opens «الشراء كان بعملة تانية».
  final String? currency;
  final DateTime date;
  final int? walletId;
  final int? instrumentId;
  final String? description;

  /// A transfer's receiving side (a move between two of the user's accounts read from bank messages).
  final int? toWalletId;
  final int? toInstrumentId;
}

class _TxFormScreenState extends State<TxFormScreen> {
  late FormKind _kind = widget.record != null ? (widget.record!.kind == TxKind.income ? FormKind.income : FormKind.expense) : (widget.transfer != null ? FormKind.transfer : widget.kind);
  final _requestId = ApiClient.requestId();
  final _amount = TextEditingController();
  final _description = TextEditingController();
  final _notes = TextEditingController();
  final _rate = TextEditingController();
  final _amountFocus = FocusNode();

  /// «الشراء كان بعملة تانية» (expenses, server 0142): [_amount] then holds what was paid, in [_foreignCurrency];
  /// [_foreignRate] is the bank's rate (quoted as [ratePair]); the wallet loses their conversion.
  bool _foreignOn = false;
  String _foreignCurrency = '';
  final _foreignRate = TextEditingController();

  /// The account's saved rates and the currencies it may use (empty when they can't be loaded).
  List<Json> _savedRates = const [];
  List<String> _currencies = const [];
  late DateTime _date;
  int? _walletId;
  int? _toWalletId;
  int? _refId;

  /// Expenses: a subcategory of [_refId] (optional).
  int? _subId;
  bool _applyFee = true;
  final _tags = <int>{};

  /// The payment instrument (expense, income, or a transfer's source) and a transfer's destination's (P1·S7).
  int? _instrumentId;
  int? _toInstrumentId;

  /// Every instrument of the account (empty when none, or when they can't be loaded: the form still works).
  List<PaymentInstrument> _instruments = const [];

  List<Wallet>? _wallets;
  FilterOptions? _options;
  String? _loadError;
  Map<String, String> _errors = const {};
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;
  bool _dirty = false;

  bool get _editing => widget.record != null || widget.transfer != null;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day);
    final r = widget.record;
    final t = widget.transfer;
    if (r != null) {
      _amount.text = r.amount.formatAbs().replaceAll(',', '');
      _description.text = r.description ?? '';
      _notes.text = r.notes ?? '';
      _date = r.date;
      _walletId = r.walletId;
      _refId = r.refId;
      _subId = r.subcategoryId;
      _applyFee = r.hasFee;
      _tags.addAll(r.tags.map((t) => t.id));
      _instrumentId = r.instrumentId;
      if (r.paidInOtherCurrency) {
        // An edit of a purchase in another currency starts from what was paid.
        _foreignOn = true;
        _foreignCurrency = r.originalCurrency!;
        _foreignRate.text = r.originalRate!;
        _amount.text = r.originalAmount!.formatAbs().replaceAll(',', '');
      }
    } else if (t != null) {
      _amount.text = t.amount.formatAbs().replaceAll(',', '');
      _notes.text = t.notes ?? '';
      _date = t.date;
      _walletId = t.fromWalletId;
      _toWalletId = t.toWalletId;
      _applyFee = t.applyFee;
      _rate.text = t.exchangeRate ?? '';
      _instrumentId = t.fromInstrumentId;
      _toInstrumentId = t.toInstrumentId;
    } else {
      _walletId = widget.walletId;
      _refId = widget.categoryId;
      _applyFee = false;
      final f = widget.prefill;
      if (f != null) {
        _amount.text = f.amount;
        _date = DateTime(f.date.year, f.date.month, f.date.day);
        _walletId = f.walletId ?? _walletId;
        _instrumentId = f.instrumentId;
        _description.text = f.description ?? '';
        _toWalletId = f.toWalletId;
        _toInstrumentId = f.toInstrumentId;
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    for (final c in [_amount, _description, _notes, _rate, _foreignRate]) {
      c.dispose();
    }
    _amountFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    final repos = Repos.of(context);
    try {
      // The saved rates and the currencies load beside the form, never holding it up (see _loadForeign).
      final foreign = _loadForeign(repos);
      final results = await Future.wait([repos.wallets.list(), repos.transactions.fetchFilterOptions(), _loadInstruments(repos)]);
      if (!mounted) return;
      setState(() {
        // The wallets, then the credit cards (an expense can be paid with a card, as on the website; the server
        // applies the card's pause and limit). Income and transfers never offer a card.
        _wallets = [for (final w in results[0] as List<Wallet>) if (w.isActive || w.id == _walletId || w.id == _toWalletId) w];
        _options = results[1] as FilterOptions;
        _instruments = results[2] as List<PaymentInstrument>;
        if (!_editing) _applyFee = _defaultFee();
        // A bank message in another currency than its wallet's: the purchase was in that currency.
        final f = widget.prefill;
        final walletCurrency = _wallet(_walletId)?.currency;
        if (!_editing && _kind == FormKind.expense && f?.currency != null && walletCurrency != null && f!.currency != walletCurrency) {
          _foreignOn = true;
          _foreignCurrency = f.currency!;
          _foreignRate.text = _savedRateFor(f.currency!, walletCurrency);
        }
      });
      if (!_editing) _amountFocus.requestFocus();
      await foreign;
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _loadError = e.message);
    } catch (e) {
      if (mounted) setState(() => _loadError = 'تعذر تحميل البيانات');
    }
  }

  Wallet? _wallet(int? id) => _wallets?.where((w) => w.id == id).firstOrNull;

  /// The saved rates and the currencies a purchase may be in: loaded beside the form (a slow answer never holds it up
  /// or moves the cursor); an empty rate field of a purchase in another currency is then filled with the saved rate.
  Future<void> _loadForeign(AppRepositories repos) async {
    final r = await Future.wait([loadSavedRates(repos), loadPurchaseCurrencies(repos)]);
    if (!mounted) return;
    setState(() {
      _savedRates = r[0] as List<Json>;
      _currencies = r[1] as List<String>;
      final w = _wallet(_walletId);
      if (_foreignOn && w != null && _foreignCurrency.isNotEmpty && _foreignRate.text.trim().isEmpty) _foreignRate.text = _savedRateFor(_foreignCurrency, w.currency);
    });
  }



  /// Another currency, on: the purchase's currency and the wallet's differ.
  bool get _foreignActive {
    final w = _wallet(_walletId);
    return _kind == FormKind.expense && _foreignOn && w != null && _foreignCurrency.isNotEmpty && _foreignCurrency != w.currency;
  }

  /// What the wallet loses for the amount typed in another currency (null while incomplete).
  Money? get _walletAmount {
    final w = _wallet(_walletId);
    return w == null ? null : convertForeign(_amount.text, _foreignCurrency, w.currency, _foreignRate.text);
  }

  List<String> _foreignChoices(String walletCurrency) => foreignChoices(_currencies, walletCurrency, _foreignCurrency);

  String _savedRateFor(String currency, String walletCurrency) => savedRateFor(_savedRates, currency, walletCurrency, _date);

  void _toggleForeign(bool on) {
    final w = _wallet(_walletId);
    if (w == null) return;
    setState(() {
      _foreignOn = on;
      if (on) {
        final choices = _foreignChoices(w.currency);
        if (_foreignCurrency.isEmpty || _foreignCurrency == w.currency) _foreignCurrency = choices.isEmpty ? '' : choices.first;
        if (_foreignRate.text.trim().isEmpty && _foreignCurrency.isNotEmpty) _foreignRate.text = _savedRateFor(_foreignCurrency, w.currency);
      }
      _errors = const {};
    });
  }

  void _chooseForeignCurrency(String code) {
    final w = _wallet(_walletId);
    if (w == null) return;
    setState(() {
      _foreignCurrency = code;
      _foreignRate.text = _savedRateFor(code, w.currency);
    });
  }

  /// The instruments, or none when they can't be loaded (a record is saved without one then).
  static Future<List<PaymentInstrument>> _loadInstruments(AppRepositories repos) async {
    try {
      return await repos.instruments.list();
    } catch (_) {
      return const [];
    }
  }

  /// The record's own instrument stays offered on its own wallet (an edit), even if archived or moved since.
  int? _keep(int? walletId, {bool destination = false}) {
    final r = widget.record;
    final t = widget.transfer;
    if (r != null) return walletId == r.walletId ? r.instrumentId : null;
    if (t != null) return destination ? (walletId == t.toWalletId ? t.toInstrumentId : null) : (walletId == t.fromWalletId ? t.fromInstrumentId : null);
    return null;
  }

  /// A fee rule applies to what is paid: the chosen payment method's own (InstaPay's, server 0136), else the wallet's.
  bool _feeRuleOn() =>
      (_wallet(_walletId)?.fee.enabled ?? false) || (_instrumentId != null && (_instruments.where((i) => i.id == _instrumentId).firstOrNull?.fee.enabled ?? false));

  /// The wallet's own default: a transfer applies the source's fee rule (omitted = true on the server);
  /// an expense applies it only when asked.
  bool _defaultFee() => _kind == FormKind.transfer && _feeRuleOn();

  void _touch() {
    if (!_dirty || _errors.isNotEmpty || _formError != null) {
      setState(() {
        _dirty = true;
        _errors = const {};
        _formError = null;
      });
    }
  }

  void _switchKind(FormKind kind) {
    setState(() {
      _kind = kind;
      // A credit card pays expenses only: income or a transfer chooses a wallet again.
      if (kind != FormKind.expense && (_wallet(_walletId)?.isCreditCard ?? false)) {
        _walletId = null;
        _instrumentId = null;
      }
      _refId = null;
      _subId = null;
      _tags.clear();
      _toInstrumentId = null;
      _errors = const {};
      _applyFee = _defaultFee();
    });
  }

  bool get _conversion {
    final from = _wallet(_walletId);
    final to = _wallet(_toWalletId);
    return _kind == FormKind.transfer && from != null && to != null && from.currency != to.currency;
  }

  Map<String, String> _validate() {
    final errors = <String, String>{'amount': ?amountError(_amount.text)};
    if (_walletId == null) errors['walletId'] = 'اختر المحفظة';
    if (_kind == FormKind.transfer) {
      if (_toWalletId == null) {
        errors['toWalletId'] = 'اختر المحفظة';
      } else if (_toWalletId == _walletId) {
        errors['toWalletId'] = 'لا يمكن التحويل إلى نفس المحفظة';
      }
      if (_conversion) {
        final rate = _rate.text.trim();
        if (rate.isEmpty) {
          errors['exchangeRate'] = 'أدخل سعر الصرف';
        } else if (!RegExp(r'^\d{1,12}(\.\d{1,6})?$').hasMatch(rate) || Money.parse(rate).isZero) {
          errors['exchangeRate'] = 'سعر الصرف يجب أن يكون رقماً أكبر من صفر بحد أقصى 6 منازل عشرية';
        }
      }
    } else if (_refId == null) {
      errors[_kind == FormKind.income ? 'incomeSourceId' : 'categoryId'] = _kind == FormKind.income ? 'اختر مصدر الدخل' : 'اختر التصنيف';
    }
    if (_foreignActive) {
      final rateError = foreignRateError(_foreignRate.text);
      if (rateError != null) {
        errors['foreign.rate'] = rateError;
      } else if (!errors.containsKey('amount') && _walletAmount == null) {
        errors['amount'] = 'المبلغ بعد التحويل أقل من أن يُسجّل';
      }
    }
    return errors;
  }

  Future<void> _save() async {
    if (_phase != ButtonPhase.idle) return; // one save at a time: no double submission
    final errors = _validate();
    if (errors.isNotEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() => _errors = errors);
    }
    FocusScope.of(context).unfocus();
    // Another currency: the rate is confirmed (and can be changed) before every save.
    final w = _wallet(_walletId);
    if (_foreignActive && w != null) {
      final ok = await confirmForeignRate(context, paid: Money.parse(_amount.text.trim()), currency: _foreignCurrency, rate: _foreignRate, amount: _amount, walletCurrency: w.currency, walletName: w.name);
      if (!ok || !mounted) return;
    }
    setState(() {
      _phase = ButtonPhase.loading;
      _formError = null;
    });
    final repos = Repos.of(context);
    final amount = _amount.text.trim();
    try {
      String message;
      if (_kind == FormKind.transfer) {
        final draft = TransferDraft(
          date: _date,
          amount: amount,
          fromWalletId: _walletId!,
          toWalletId: _toWalletId!,
          notes: _notes.text,
          applyFee: _applyFee,
          exchangeRate: _conversion ? _rate.text.trim() : null,
          fromInstrumentId: _instrumentId,
          toInstrumentId: _toInstrumentId,
        );
        if (widget.transfer != null) {
          await repos.writes.updateTransfer(widget.transfer!.id, draft);
          message = 'تم حفظ التعديلات';
        } else {
          await repos.writes.createTransfer(draft, requestId: _requestId);
          message = 'تم تسجيل التحويل';
        }
      } else {
        final kind = _kind == FormKind.income ? TxKind.income : TxKind.expense;
        final hasFeeRule = _feeRuleOn();
        final foreign = _foreignActive;
        final draft = TxDraft(
          kind: kind,
          date: _date,
          // Another currency: the wallet's amount (the server works it out again from what was paid and the rate).
          amount: foreign ? _walletAmount!.toString() : amount,
          foreign: foreign ? ForeignPay(amount: amount, currency: _foreignCurrency, rate: _foreignRate.text.trim()) : null,
          dropForeign: !foreign && (widget.record?.paidInOtherCurrency ?? false),
          walletId: _walletId!,
          refId: _refId!,
          description: _description.text,
          notes: _notes.text,
          applyFee: kind == TxKind.expense && (hasFeeRule || (widget.record?.hasFee ?? false)) ? _applyFee : null,
          tagIds: _tags.toList(),
          instrumentId: _instrumentId,
          subcategoryId: kind == TxKind.expense ? _subId : null,
        );
        if (widget.record != null) {
          await repos.writes.updateTx(widget.record!.id, draft);
          message = 'تم حفظ التعديلات';
        } else {
          await repos.writes.createTx(draft, requestId: _requestId);
          message = kind == TxKind.income ? 'تم تسجيل الدخل' : 'تم تسجيل المصروف';
        }
      }
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      HapticFeedback.lightImpact();
      await Future<void>.delayed(const Duration(milliseconds: 320));
      if (mounted) Navigator.of(context).pop(message);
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
    final title = _editing
        ? context.t(switch (_kind) { FormKind.income => 'تعديل الدخل', FormKind.expense => 'تعديل المصروف', FormKind.transfer => 'تعديل التحويل' })
        : context.t(switch (_kind) { FormKind.income => 'إضافة دخل', FormKind.expense => 'إضافة مصروف', FormKind.transfer => 'تحويل بين المحافظ' });
    return FormPage(
      title: title,
      saveLabel: context.t(_editing ? 'حفظ التعديلات' : 'حفظ'),
      phase: _phase,
      dirty: _dirty,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: _wallets == null ? null : _save,
      header: _editing
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Segmented<FormKind>(options: [for (final k in FormKind.values) (k, context.t(k.label))], value: _kind, onChanged: _switchKind),
            ),
      children: _wallets == null ? [_loading(context)] : _fields(context),
    );
  }

  Widget _loading(BuildContext context) {
    if (_loadError != null) {
      return StateMessage(icon: LucideIcons.cloudOff, tone: StateTone.error, title: context.t('تعذر تحميل البيانات'), description: context.t(_loadError!), actionLabel: context.t('إعادة المحاولة'), onAction: _load);
    }
    return const Shimmer(child: Column(children: [SkeletonBox(height: 90, radius: 18), SizedBox(height: 18), SkeletonBox(height: 88, radius: 18), SizedBox(height: 18), SkeletonBox(height: 60, radius: 18)]));
  }

  List<Widget> _fields(BuildContext context) {
    final p = context.palette;
    final wallets = payFromAccounts(_wallets!, _kind);
    if (wallets.length < (_kind == FormKind.transfer ? 2 : 1)) {
      return [
        StateMessage(
          icon: LucideIcons.wallet,
          tone: StateTone.brand,
          title: context.t(_kind == FormKind.transfer ? 'التحويل يحتاج محفظتين على الأقل' : 'أضف محفظة أولاً'),
          description: context.t('العمليات تُسجّل على محفظة. أضف محفظة من صفحة المحافظ.'),
        ),
      ];
    }
    final from = _wallet(_walletId);
    final currency = _foreignActive ? _foreignCurrency : (from?.currency ?? 'EGP');
    final options = _options!;
    final refs = _kind == FormKind.income ? options.incomeSources : options.categories;
    return [
      MoneyField(label: context.t('المبلغ'), controller: _amount, focusNode: _amountFocus, currency: currency, large: true, error: _err('amount'), onChanged: (_) => _touch()),
      if (_kind != FormKind.transfer)
        FormSection(
          child: ChoiceGroup(
            label: context.t(_kind == FormKind.income ? 'مصدر الدخل' : 'التصنيف'),
            error: _err(_kind == FormKind.income ? 'incomeSourceId' : 'categoryId'),
            children: [
              for (final r in refs)
                ChoicePill(
                  label: r.name,
                  dot: r.color == null ? null : Color(r.color!),
                  selected: _refId == r.id,
                  onTap: () {
                    _touch();
                    setState(() {
                      // Another category: its subcategory goes with the old one.
                      if (_refId != r.id) _subId = null;
                      _refId = r.id;
                    });
                  },
                ),
            ],
          ),
        ),
      if (_kind == FormKind.expense && (refs.where((r) => r.id == _refId).firstOrNull?.subcategories.isNotEmpty ?? false))
        FormSection(
          top: 12,
          child: ChoiceGroup(
            label: context.t('التصنيف الفرعي (اختياري)'),
            error: _err('subcategoryId'),
            children: [
              ChoicePill(label: context.t('بدون'), selected: _subId == null, onTap: () => setState(() => _subId = null)),
              for (final s in refs.firstWhere((r) => r.id == _refId).subcategories)
                ChoicePill(
                  label: s.name,
                  selected: _subId == s.id,
                  onTap: () {
                    _touch();
                    setState(() => _subId = s.id);
                  },
                ),
            ],
          ),
        ),
      // One list: each wallet, then the cards / apps that reach its money (choosing the card chooses its wallet).
      FormSection(
          child: _walletGroup(context,
              label: switch (_kind) { FormKind.transfer => 'من محفظة', FormKind.expense => 'دفعت من', FormKind.income => 'استلمت في' },
              value: _walletId,
              instrumentId: _instrumentId,
              keepId: (w) => _keep(w),
              errorKey: 'walletId',
              instrumentErrorKey: _kind == FormKind.transfer ? 'fromInstrumentId' : 'instrumentId', onChanged: (id, instrument) {
        _touch();
        setState(() {
          _walletId = id;
          _instrumentId = instrument;
          if (_toWalletId == id) {
            _toWalletId = null;
            _toInstrumentId = null;
          }
          _applyFee = _editing ? _applyFee : _defaultFee();
          // Another wallet: a rate saved for its pair (the one typed stays when the currencies stay).
          final w = _wallet(id);
          if (_foreignOn && w != null && _foreignCurrency.isNotEmpty && _foreignCurrency != w.currency && _foreignRate.text.trim().isEmpty) {
            _foreignRate.text = _savedRateFor(_foreignCurrency, w.currency);
          }
        });
      })),
      if (_kind == FormKind.expense && from != null)
        FormSection(
          top: 8,
          child: ForeignPaymentSection(
            on: _foreignOn,
            onToggle: (v) {
              _touch();
              _toggleForeign(v);
            },
            currency: _foreignCurrency,
            onCurrency: (c) {
              _touch();
              _chooseForeignCurrency(c);
            },
            choices: _foreignChoices(from.currency),
            rate: _foreignRate,
            amount: _amount,
            walletCurrency: from.currency,
            walletName: from.name,
            currencyError: _err('foreign.currency'),
            rateError: _err('foreign.rate'),
            onEdited: _touch,
          ),
        ),
      if (_kind == FormKind.transfer) ...[
        Center(
          child: Tooltip(
            message: context.t('تبديل المحفظتين'),
            child: Pressable(
              onTap: () {
                _touch();
                setState(() {
                  final t = _walletId;
                  _walletId = _toWalletId;
                  _toWalletId = t;
                  // Each side's instrument follows its wallet.
                  final i = _instrumentId;
                  _instrumentId = _toInstrumentId;
                  _toInstrumentId = i;
                });
              },
              scale: 0.88,
              haptic: PressHaptic.selection,
              semanticLabel: context.t('تبديل المحفظتين'),
              child: Container(
                margin: const EdgeInsets.only(top: 12),
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: p.brandSoft, shape: BoxShape.circle),
                child: Icon(LucideIcons.arrowUpDown, size: 19, color: p.brandText),
              ),
            ),
          ),
        ),
        FormSection(
            top: 6,
            child: _walletGroup(context,
                label: 'إلى محفظة',
                value: _toWalletId,
                instrumentId: _toInstrumentId,
                keepId: (w) => _keep(w, destination: true),
                errorKey: 'toWalletId',
                instrumentErrorKey: 'toInstrumentId',
                exclude: _walletId, onChanged: (id, instrument) {
          _touch();
          setState(() {
            _toWalletId = id;
            _toInstrumentId = instrument;
          });
        })),
        if (_conversion) ...[
          FormSection(
            child: Builder(builder: (context) {
              final (base, quote) = ratePair(from!.currency, _wallet(_toWalletId)!.currency);
              return MallyTextField(
                label: '${context.t('سعر الصرف')} ($base/$quote)',
                controller: _rate,
                ltr: true,
                hint: '48.50',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: const [AmountInputFormatter(decimals: 6)],
                error: _err('exchangeRate'),
                onChanged: (_) => _touch(),
              );
            }),
          ),
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('يحسب الخادم المبلغ الواصل بالعملة الأخرى بهذا السعر.'), style: TextStyle(fontSize: 12, color: p.textMuted))),
        ],
      ],
      FormSection(
        child: DateChoice(value: _date, error: _err('date'), onChanged: (d) {
          _touch();
          setState(() => _date = d);
        }),
      ),
      if (_kind != FormKind.transfer)
        FormSection(child: MallyTextField(label: context.t('الوصف (اختياري)'), controller: _description, maxLength: 200, hint: context.t(_kind == FormKind.income ? 'مثل: مرتب الشهر' : 'مثل: سوبر ماركت'), error: _err('description'), onChanged: (_) => _touch())),
      FormSection(child: MallyTextField(label: context.t('ملاحظات (اختياري)'), controller: _notes, maxLines: 3, error: _err('notes'), onChanged: (_) => _touch())),
      if (_kind != FormKind.transfer) FormSection(child: _tagsGroup(context)),
      if (_feeToggleShown())
        FormSection(
          child: GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: ToggleRow(
              icon: LucideIcons.receipt,
              title: context.t(_kind == FormKind.transfer ? 'تطبيق رسوم التحويل' : 'تطبيق رسوم العملية'),
              subtitle: context.t('تُحسب الرسوم حسب قاعدة المحفظة وتُسجّل كمصروف منفصل.'),
              value: _applyFee,
              onChanged: (v) {
                _touch();
                setState(() => _applyFee = v);
              },
            ),
          ),
        ),
    ];
  }

  bool _feeToggleShown() {
    final rule = _feeRuleOn();
    if (_kind == FormKind.income) return false;
    return rule || (_editing && _applyFee);
  }

  /// A side's wallets, each followed by its cards / apps (InstaPay, then «InstaPay · البنك الأهلي»): tapping the card
  /// chooses its wallet with it; tapping the wallet chooses no instrument. Without instruments, the wallets as before.
  Widget _walletGroup(
    BuildContext context, {
    required String label,
    required int? value,
    required int? instrumentId,
    required int? Function(int walletId) keepId,
    required String errorKey,
    required String instrumentErrorKey,
    required void Function(int walletId, int? instrumentId) onChanged,
    int? exclude,
  }) {
    final p = context.palette;
    final selected = _wallet(value);
    // Credit cards for an expense only (one already chosen stays shown).
    final choices = payFromChoices([for (final w in payFromAccounts(_wallets!, _kind, keep: value)) if (w.id != exclude) w], _instruments, keepId: keepId);
    final withInstruments = choices.any((c) => c.instrument != null);
    final withCards = choices.any((c) => c.wallet.isCreditCard);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChoiceGroup(
          label: context.t(withInstruments || withCards || _kind == FormKind.transfer ? label : 'المحفظة'),
          error: _err(errorKey) ?? _err(instrumentErrorKey),
          children: [
            for (final c in choices)
              if (c.instrument case final i?)
                ChoicePill(
                  label: '${c.wallet.name} · ${instrumentLabel(i, context.t)}',
                  icon: LucideIcons.creditCard,
                  selected: value == c.wallet.id && instrumentId == i.id,
                  onTap: () => onChanged(c.wallet.id, i.id),
                )
              else if (c.wallet.isCreditCard)
                ChoicePill(
                  label: c.wallet.currency == 'EGP' ? c.wallet.name : '${c.wallet.name} · ${c.wallet.currency}',
                  icon: LucideIcons.creditCard,
                  selected: value == c.wallet.id && instrumentId == null,
                  onTap: () => onChanged(c.wallet.id, null),
                )
              else
                ChoicePill(
                  label: c.wallet.currency == 'EGP' ? c.wallet.name : '${c.wallet.name} · ${c.wallet.currency}',
                  dot: Color(c.wallet.color),
                  selected: value == c.wallet.id && instrumentId == null,
                  onTap: () => onChanged(c.wallet.id, null),
                ),
          ],
        ),
        if (withInstruments)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(context.t('الكارت أو التطبيق يختار محفظته معه — الرصيد يتغير في المحفظة وحدها.'), style: TextStyle(fontSize: 11.5, color: p.textMuted)),
          ),
        if (selected != null && selected.isCreditCard)
          // A card's balance is what is owed on it (negative): shown as the amount due.
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Text('${context.t('المستحق على البطاقة')}: ', style: TextStyle(fontSize: 12, color: p.textMuted)),
                MoneyText(selected.balance.isNegative ? -selected.balance : Money.zero, currency: selected.currency, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.cardDebt)),
              ],
            ),
          )
        else if (selected != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Text('${context.t('الرصيد الحالي')}: ', style: TextStyle(fontSize: 12, color: p.textMuted)),
                MoneyText(selected.balance, currency: selected.currency, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: selected.balance.isNegative ? p.expense : p.text)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _tagsGroup(BuildContext context) {
    final tags = _options!.tags;
    return ChoiceGroup(
      label: context.t('الوسوم (اختياري)'),
      error: _err('tagIds'),
      children: [
        for (final t in tags)
          ChoicePill(
            label: t.name,
            dot: tagDot(t.color),
            selected: _tags.contains(t.id),
            onTap: () {
              _touch();
              setState(() => _tags.contains(t.id) ? _tags.remove(t.id) : _tags.add(t.id));
            },
          ),
        ChoicePill(label: context.t('وسم جديد'), icon: LucideIcons.plus, selected: false, onTap: _newTag),
      ],
    );
  }

  Future<void> _newTag() async {
    final created = await showModalBottomSheet<TagRef>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      backgroundColor: context.palette.isDark ? const Color(0xFF12161B) : Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => const _NewTagSheet(),
    );
    if (created == null || !mounted) return;
    setState(() {
      _options = FilterOptions(wallets: _options!.wallets, categories: _options!.categories, incomeSources: _options!.incomeSources, tags: [..._options!.tags, created]);
      _tags.add(created.id);
      _dirty = true;
    });
  }
}

/// A new tag: its name and one of the nine colours (POST /api/transaction-tags).
class _NewTagSheet extends StatefulWidget {
  const _NewTagSheet();

  @override
  State<_NewTagSheet> createState() => _NewTagSheetState();
}

class _NewTagSheetState extends State<_NewTagSheet> {
  final _name = TextEditingController();
  TagColor _color = TagColor.teal;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_busy) return;
    final name = _name.text.trim();
    if (name.isEmpty) return setState(() => _error = 'هذا الحقل مطلوب');
    if (name.length > 30) return setState(() => _error = 'الاسم طويل جداً');
    setState(() => _busy = true);
    try {
      final repos = Repos.of(context);
      final tag = await repos.writes.createTag(name, _color);
      repos.changed();
      if (mounted) Navigator.of(context).pop(tag);
    } on WriteFailure catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.fields['name'] ?? e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(context.t('وسم جديد'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
          const SizedBox(height: 14),
          MallyTextField(label: context.t('الاسم'), controller: _name, maxLength: 30, error: _error == null ? null : context.t(_error!), onSubmitted: (_) => _create()),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final c in TagColor.values)
                Semantics(
                  selected: c == _color,
                  label: c.name,
                  child: Pressable(
                    onTap: () => setState(() => _color = c),
                    scale: 0.88,
                    haptic: PressHaptic.selection,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(color: tagDot(c), shape: BoxShape.circle, border: Border.all(color: c == _color ? p.textStrong : Colors.transparent, width: 2.5)),
                      child: c == _color ? const Icon(LucideIcons.check, size: 16, color: Colors.white) : null,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          PrimaryButton(label: context.t('إضافة'), phase: _busy ? ButtonPhase.loading : ButtonPhase.idle, onPressed: _create),
        ],
      ),
    );
  }
}
