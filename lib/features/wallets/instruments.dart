import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/wallets/payment_instruments.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/states.dart';
import '../../ui/widgets/surfaces.dart';
import 'fee_rule_editor.dart';
import 'wallet_settings.dart' show walletFeeSummary;

/// Payment instruments on the phone (P1·S7, as the web's features/instruments): the picker in the expense, income
/// and transfer forms, a record's instrument beside its wallet, a wallet's instruments section, and the form that
/// adds or edits one. An instrument says how the wallet's money was reached and holds no balance: no amount is ever
/// shown for one. Records made without an instrument (every older record) show nothing extra.

/// «عبر {name}» beside a record's wallet; null for a record made without one.
String? instrumentLine(BuildContext context, String? name) => name == null || name.isEmpty ? null : context.t('عبر {0}', [name]);

/// The instrument a record was made with, on its wallet. Shown only when the wallet has one to offer (or the record
/// already names one, or the server refused it): a credit card, an archived wallet or a wallet without instruments
/// shows no picker at all.
class InstrumentPicker extends StatelessWidget {
  const InstrumentPicker({super.key, required this.instruments, required this.wallet, required this.value, required this.onChanged, this.keepId, this.label = 'وسيلة الدفع', this.labelArgs = const [], this.error});

  final List<PaymentInstrument> instruments;
  final Wallet? wallet;
  final int? value;

  /// The record's own instrument (an edit, on its own wallet): kept selectable even if archived or moved since.
  final int? keepId;
  final ValueChanged<int?> onChanged;

  /// Arabic key (and its arguments) for the group's label.
  final String label;
  final List<Object> labelArgs;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final choices = instrumentChoices(instruments, wallet, keepId: keepId);
    if (choices.isEmpty && error == null) return const SizedBox.shrink();
    final chosen = choices.where((i) => i.id == value).firstOrNull;
    final hint = chosen != null && chosen.walletId != wallet?.id
        ? 'هذه الوسيلة نُقلت إلى محفظة أخرى بعد تسجيل العملية؛ تبقى عليها ما لم تغيّرها.'
        : 'اختياري — يوضّح كيف دُفع المبلغ. الرصيد يتغير في المحفظة وحدها.';
    return FormSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ChoiceGroup(
            label: context.t(label, labelArgs),
            error: error,
            children: [
              ChoicePill(label: context.t('بدون وسيلة دفع'), selected: value == null, onTap: () => onChanged(null)),
              for (final i in choices) ChoicePill(label: instrumentLabel(i, context.t), icon: LucideIcons.creditCard, selected: value == i.id, onTap: () => onChanged(i.id)),
            ],
          ),
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t(hint), style: TextStyle(fontSize: 12, color: context.palette.textMuted))),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- a wallet's instruments

/// The section on a wallet's screen: loads the account's instruments and keeps them current. Not shown for a credit
/// card (a liability of its own takes no instruments).
class WalletInstrumentsSection extends StatefulWidget {
  const WalletInstrumentsSection({super.key, required this.wallet});

  final Wallet wallet;

  @override
  State<WalletInstrumentsSection> createState() => _WalletInstrumentsSectionState();
}

class _WalletInstrumentsSectionState extends State<WalletInstrumentsSection> {
  List<PaymentInstrument>? _list;
  bool _failed = false;
  bool _busy = false;
  late final _repos = Repos.of(context);

  /// A credit card takes no instruments: nothing is loaded for one.
  bool get _shown => !widget.wallet.isCreditCard;

  @override
  void initState() {
    super.initState();
    if (!_shown) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
      _repos.changes.addListener(_load);
    });
  }

  @override
  void dispose() {
    if (_shown) _repos.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await _repos.instruments.list();
      if (mounted) setState(() => (_list = list, _failed = false));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _form([PaymentInstrument? instrument]) async {
    final message = await openInstrumentForm(context, wallet: widget.wallet, instrument: instrument);
    if (message != null && mounted) showDone(context, context.t(message));
  }

  Future<void> _archive(PaymentInstrument i) async {
    setState(() => _busy = true);
    try {
      await _repos.instruments.archive(i.id);
      _repos.changed();
      if (mounted) showDone(context, context.t('أُرشفت «{0}»', [i.name]));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(PaymentInstrument i) async {
    final (message, args) = removalMessage(i);
    final archiving = i.usageCount > 0;
    final ok = await confirmAction(
      context,
      title: context.t(archiving ? 'أرشفة وسيلة الدفع' : 'حذف وسيلة الدفع'),
      message: context.t(message, args),
      confirmLabel: context.t(archiving ? 'أرشفة' : 'حذف'),
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final r = await _repos.instruments.remove(i.id);
      _repos.changed();
      if (mounted) showDone(context, context.t(r.deleted ? 'حُذفت «{0}»' : '«{0}» مستخدمة في عمليات، فأُرشفت بدلاً من حذفها', [i.name]));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_shown) return const SizedBox.shrink();
    return WalletInstrumentsCard(
      wallet: widget.wallet,
      instruments: _list == null ? null : instrumentsOf(_list!, widget.wallet.id),
      failed: _failed,
      busy: _busy,
      onAdd: () => _form(),
      onEdit: _form,
      onArchive: _archive,
      onRemove: _remove,
    );
  }
}

/// The section's content, from the wallet's instruments (null while loading). No amount is shown for any.
class WalletInstrumentsCard extends StatefulWidget {
  const WalletInstrumentsCard({super.key, required this.wallet, required this.instruments, required this.onAdd, required this.onEdit, required this.onArchive, required this.onRemove, this.failed = false, this.busy = false});

  final Wallet wallet;
  final List<PaymentInstrument>? instruments;
  final bool failed;
  final bool busy;
  final VoidCallback onAdd;
  final ValueChanged<PaymentInstrument> onEdit;
  final ValueChanged<PaymentInstrument> onArchive;
  final ValueChanged<PaymentInstrument> onRemove;

  @override
  State<WalletInstrumentsCard> createState() => _WalletInstrumentsCardState();
}

class _WalletInstrumentsCardState extends State<WalletInstrumentsCard> {
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final canAdd = takesInstruments(widget.wallet);
    final all = widget.instruments;
    final archived = [for (final i in all ?? const <PaymentInstrument>[]) if (i.status == 'archived') i];
    final shown = [for (final i in all ?? const <PaymentInstrument>[]) if (_showArchived || i.status != 'archived') i];
    final muted = TextStyle(fontSize: 12, height: 1.5, color: p.textMuted);
    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t('وسائل الدفع'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
                Text(context.t('الكروت والتطبيقات التي تصل لأموال «{0}» — بدون رصيد خاص بها', [widget.wallet.name]), style: muted),
              ]),
            ),
            if (canAdd) TextButton.icon(onPressed: widget.busy ? null : widget.onAdd, icon: const Icon(LucideIcons.plus, size: 16), label: Text(context.t('إضافة'))),
          ]),
          const SizedBox(height: 8),
          if (!canAdd) Padding(padding: const EdgeInsetsDirectional.only(end: 8, bottom: 6), child: Text(context.t('المحفظة مؤرشفة — لا تُضاف لها وسائل دفع جديدة.'), style: muted)),
          if (widget.failed)
            Text(context.t('تعذر تحميل وسائل الدفع'), style: TextStyle(fontSize: 12, color: p.expense))
          else if (all == null)
            const Shimmer(child: SkeletonBox(height: 44, radius: 12))
          else if (all.isEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Text(context.t(canAdd ? 'لا توجد وسائل دفع بعد. أضف كارت الخصم أو إنستاباي أو تطبيق البنك لتختارها عند تسجيل العمليات.' : 'لا توجد وسائل دفع.'), style: muted),
            )
          else
            for (final i in shown) _InstrumentRow(instrument: i, busy: widget.busy, onEdit: () => widget.onEdit(i), onArchive: () => widget.onArchive(i), onRemove: () => widget.onRemove(i)),
          if (archived.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(onPressed: () => setState(() => _showArchived = !_showArchived), child: Text(context.t(_showArchived ? 'إخفاء المؤرشفة' : 'عرض المؤرشفة ({0})', [archived.length]))),
            ),
        ],
      ),
    );
  }
}

class _InstrumentRow extends StatelessWidget {
  const _InstrumentRow({required this.instrument, required this.busy, required this.onEdit, required this.onArchive, required this.onRemove});

  final PaymentInstrument instrument;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onArchive;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final i = instrument;
    final details = [context.t(i.kind.label), ?i.provider, i.usageCount > 0 ? context.t('{0} عملية', [context.count(i.usageCount)]) : context.t('غير مستخدمة')];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        IconTile(icon: LucideIcons.creditCard, background: p.brandSoft, foreground: p.brandText, size: 34, iconSize: 16, radius: 10),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(i.lastFour == null ? i.name : '${i.name} •••• ${i.lastFour}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
              if (!i.isActive) DotBadge(label: context.t(instrumentStatusLabels[i.status] ?? i.status), background: p.neutralSoft, foreground: p.textMuted, height: 20, fontSize: 10.5),
            ]),
            Text(details.join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: p.textMuted)),
            if (i.fee.enabled) Text(context.t('رسوم: {0}', [walletFeeSummary(context, i.fee, 'EGP') ?? '']), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: p.warning)),
          ]),
        ),
        IconButton(tooltip: context.t('تعديل {0}', [i.name]), onPressed: busy ? null : onEdit, icon: Icon(LucideIcons.pencil, size: 18, color: p.text)),
        if (i.status != 'archived') IconButton(tooltip: context.t('أرشفة {0}', [i.name]), onPressed: busy ? null : onArchive, icon: Icon(LucideIcons.archive, size: 18, color: p.text)),
        IconButton(tooltip: context.t('حذف {0}', [i.name]), onPressed: busy ? null : onRemove, icon: Icon(LucideIcons.trash2, size: 18, color: p.text)),
      ]),
    );
  }
}

// ---------------------------------------------------------------- the form

/// Opens the form; resolves to a confirmation message (Arabic key) once the server saved, or null.
Future<String?> openInstrumentForm(BuildContext context, {required Wallet wallet, PaymentInstrument? instrument}) =>
    Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => InstrumentFormScreen(wallet: wallet, instrument: instrument)));

/// Add or edit an instrument. Editing can relink it to another of the account's wallets (not a credit card, not
/// archived): records already made keep their own wallet. Only a card's last four digits are kept.
class InstrumentFormScreen extends StatefulWidget {
  const InstrumentFormScreen({super.key, required this.wallet, this.instrument});

  final Wallet wallet;
  final PaymentInstrument? instrument;

  @override
  State<InstrumentFormScreen> createState() => _InstrumentFormScreenState();
}

class _InstrumentFormScreenState extends State<InstrumentFormScreen> {
  final _name = TextEditingController();
  final _provider = TextEditingController();
  final _lastFour = TextEditingController();
  final _notes = TextEditingController();
  late InstrumentKind _kind = widget.instrument?.kind ?? InstrumentKind.debitCard;
  late String _status = widget.instrument?.status ?? 'active';
  late int _walletId = widget.instrument?.walletId ?? widget.wallet.id;
  // Its own fee (InstaPay's), in place of the wallet's on what is paid with it.
  late final _fee = FeeRuleController(widget.instrument?.fee ?? const WalletFeeRule());
  List<Wallet>? _wallets;
  Map<String, String> _errors = const {};
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;
  bool _dirty = false;

  bool get _editing => widget.instrument != null;

  @override
  void initState() {
    super.initState();
    final i = widget.instrument;
    if (i != null) {
      _name.text = i.name;
      _provider.text = i.provider ?? '';
      _lastFour.text = i.lastFour ?? '';
      _notes.text = i.notes ?? '';
    }
    if (_editing) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          final all = await Repos.of(context).wallets.list();
          if (mounted) setState(() => _wallets = all);
        } on WriteFailure {
          if (mounted) setState(() => _wallets = [widget.wallet]);
        }
      });
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _provider, _lastFour, _notes]) {
      c.dispose();
    }
    _fee.dispose();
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

  Map<String, String> _validate() => {
        if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب',
        if (_name.text.trim().length > 60) 'name': 'الاسم طويل جداً',
        if (!validLastFour(_lastFour.text)) 'lastFour': 'اكتب آخر 4 أرقام فقط',
        ..._fee.problems(),
      };

  Future<void> _save() async {
    if (_phase != ButtonPhase.idle) return;
    final errors = _validate();
    if (errors.isNotEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() => _errors = errors);
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _phase = ButtonPhase.loading;
      _formError = null;
    });
    final repos = Repos.of(context);
    // The fee fields go only when used (a server before 0136 refuses them): turned on now, or turned off from on.
    final sendFee = _fee.enabled || (widget.instrument?.fee.enabled ?? false);
    final input = InstrumentInput(walletId: _walletId, kind: _kind, name: _name.text, provider: _provider.text, lastFour: _lastFour.text, status: _status, notes: _notes.text, fee: sendFee ? _fee.rule : null);
    try {
      if (_editing) {
        await repos.instruments.update(widget.instrument!.id, input);
      } else {
        await repos.instruments.create(input);
      }
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 320));
      if (mounted) Navigator.of(context).pop(_editing ? 'تم حفظ وسيلة الدفع' : 'تمت إضافة وسيلة الدفع');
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
    // Where it can be (re)linked: the account's wallets that take instruments, and the one it is on now.
    final targets = [for (final w in _wallets ?? [widget.wallet]) if (takesInstruments(w) || w.id == widget.instrument?.walletId) w];
    final relinked = _editing && _walletId != widget.instrument!.walletId;
    return FormPage(
      title: context.t(_editing ? 'تعديل وسيلة الدفع' : 'إضافة وسيلة دفع'),
      saveLabel: context.t(_editing ? 'حفظ التعديلات' : 'إضافة'),
      phase: _phase,
      dirty: _dirty,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: _save,
      children: [
        Text(context.t('وسيلة الدفع توضّح كيف تصل لأموال المحفظة، وليس لها رصيد خاص بها: كل عملية بها تغيّر رصيد المحفظة وحدها.'), style: TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted)),
        FormSection(
          child: ChoiceGroup(
            label: context.t('النوع'),
            error: _err('kind'),
            children: [
              for (final k in InstrumentKind.values)
                ChoicePill(
                  label: context.t(k.label),
                  selected: _kind == k,
                  onTap: () {
                    _touch();
                    setState(() => _kind = k);
                  },
                ),
            ],
          ),
        ),
        FormSection(child: MallyTextField(label: context.t('الاسم'), controller: _name, maxLength: 60, hint: context.t('مثال: كارت الأهلي'), error: _err('name'), onChanged: (_) => _touch())),
        FormSection(child: MallyTextField(label: context.t('الجهة'), controller: _provider, maxLength: 60, hint: context.t('مثال: البنك الأهلي'), error: _err('provider'), onChanged: (_) => _touch())),
        FormSection(
          child: MallyTextField(
            label: context.t('آخر 4 أرقام'),
            controller: _lastFour,
            ltr: true,
            hint: '1234',
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
            error: _err('lastFour'),
            onChanged: (_) => _touch(),
          ),
        ),
        Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('اختياري — لا تكتب رقم الكارت كاملاً أو الرقم السري أبداً'), style: TextStyle(fontSize: 12, color: p.textMuted))),
        if (_editing) ...[
          FormSection(
            child: ChoiceGroup(
              label: context.t('المحفظة'),
              error: _err('walletId'),
              children: [
                for (final w in targets)
                  ChoicePill(
                    label: w.name,
                    dot: Color(w.color),
                    selected: _walletId == w.id,
                    onTap: () {
                      _touch();
                      setState(() => _walletId = w.id);
                    },
                  ),
              ],
            ),
          ),
          if (relinked) Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('العمليات المسجلة بها تبقى على محفظتها كما هي؛ النقل يخص العمليات الجديدة فقط.'), style: TextStyle(fontSize: 12, color: p.warning))),
          FormSection(
            child: ChoiceGroup(
              label: context.t('الحالة'),
              error: _err('status'),
              children: [
                for (final s in instrumentStatusLabels.entries)
                  ChoicePill(
                    label: context.t(s.value),
                    selected: _status == s.key,
                    onTap: () {
                      _touch();
                      setState(() => _status = s.key);
                    },
                  ),
              ],
            ),
          ),
        ],
        FormSection(child: FeeRuleEditor(controller: _fee, errors: _errors, currency: widget.wallet.currency, onChanged: _touch)),
        FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLines: 3, error: _err('notes'), onChanged: (_) => _touch())),
      ],
    );
  }
}
