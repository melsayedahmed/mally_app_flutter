import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/api_client.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/wallets/consolidations.dart';
import '../../data/wallets/payment_instruments.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/surfaces.dart';

/// Merging a wallet into an account on the phone (P1·S9, as the web's features/consolidation): a wallet's merge
/// section (merged into / merged here, with undo; «دمج في حساب» on a wallet that can be merged) and the step-by-step
/// screen — the main account → the preview → what the balance is → confirm. Nothing is written before the last step.

// ---------------------------------------------------------------- a wallet's merges

class WalletConsolidationsSection extends StatefulWidget {
  const WalletConsolidationsSection({super.key, required this.wallet});

  final Wallet wallet;

  @override
  State<WalletConsolidationsSection> createState() => _WalletConsolidationsSectionState();
}

class _WalletConsolidationsSectionState extends State<WalletConsolidationsSection> {
  List<WalletConsolidation>? _list;
  bool _busy = false;
  late final _repos = Repos.of(context);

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
      final list = await _repos.consolidations.list();
      if (mounted) setState(() => _list = list);
    } catch (_) {
      // An older server has no merges: the section shows only what it can.
      if (mounted) setState(() => _list = const []);
    }
  }

  Future<void> _merge() async {
    final done = await Navigator.of(context).push<WalletConsolidation>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => ConsolidationWizardScreen(source: widget.wallet)));
    if (done != null && mounted) showDone(context, context.t('تم دمج «{0}» في «{1}»', [done.sourceWalletName, done.targetWalletName]));
  }

  Future<void> _undo(WalletConsolidation c) async {
    final ok = await confirmAction(context, title: context.t('تراجع عن الدمج'), message: undoMessage(context, c), confirmLabel: context.t('تراجع'));
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final r = await _repos.consolidations.undo(c.id);
      _repos.changed();
      if (!mounted) return;
      showDone(context, context.t('تم التراجع عن دمج «{0}»', [r.consolidation.sourceWalletName]));
      if (r.kept.isNotEmpty) showDone(context, context.t('{0} من الإعدادات اتغيرت بعد الدمج فاتسابت زي ما هي: {1}', [r.kept.length, r.kept.map((k) => settingLine(k, context.t)).join('، ')]));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_shown || _list == null) return const SizedBox.shrink();
    // The demo has no merges: the card says so, with nothing to press (never a merge that only seems to happen).
    final demo = _repos.consolidations is UnavailableConsolidationsRepository;
    return ConsolidationsCard(wallet: widget.wallet, consolidations: _list!, busy: _busy, onMerge: _merge, onUndo: _undo, available: !demo);
  }
}

/// What undo does, said before it happens.
String undoMessage(BuildContext context, WalletConsolidation c) => context.t(
      'هترجع «{0}» زي ما كانت، والتحويل أو التسوية اللي عملهم الدمج هيتشالوا، والإعدادات اللي لسه على «{1}» هترجع لها، ووسيلة الدفع «{2}» هتتأرشف. العمليات اللي اتسجلت بالوسيلة بعد الدمج هتفضل على «{1}».',
      [c.sourceWalletName, c.targetWalletName, c.instrumentName],
    );

/// The section's content (no loading): nothing for a credit card, or for an archived wallet never merged.
class ConsolidationsCard extends StatelessWidget {
  const ConsolidationsCard({super.key, required this.wallet, required this.consolidations, required this.onMerge, required this.onUndo, this.busy = false, this.available = true});

  final Wallet wallet;
  final List<WalletConsolidation> consolidations;
  final VoidCallback onMerge;
  final ValueChanged<WalletConsolidation> onUndo;
  final bool busy;

  /// False in the demo: «غير متاح في وضع التجربة», no merge button.
  final bool available;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final into = mergedInto(consolidations, wallet.id);
    final here = mergedHere(consolidations, wallet.id);
    final mergeable = canMergeFrom(wallet) && into == null;
    if (wallet.isCreditCard || (into == null && here.isEmpty && !mergeable)) return const SizedBox.shrink();
    final muted = TextStyle(fontSize: 12, height: 1.5, color: p.textMuted);
    return GlassSurface(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t('دمج المحافظ'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
                Text(context.t('محفظة كانت طريقة للوصول لفلوس حساب تاني تتحول لوسيلة دفع عليه، وتاريخها يفضل زي ما هو'), style: muted),
              ]),
            ),
            if (mergeable && available) TextButton.icon(onPressed: busy ? null : onMerge, icon: const Icon(LucideIcons.gitMerge, size: 16), label: Text(context.t('دمج في حساب'))),
          ]),
          if (!available) ...[
            const SizedBox(height: 8),
            Text(context.t('دمج المحافظ غير متاح في وضع التجربة'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text)),
          ],
          if (into != null) ...[
            const SizedBox(height: 8),
            Text(context.t('تم دمجها في «{0}» يوم {1} — سجلها كله محفوظ هنا', [into.targetWalletName, context.shortDate(into.date)]), style: TextStyle(fontSize: 13, color: p.text)),
            Align(alignment: AlignmentDirectional.centerStart, child: TextButton.icon(onPressed: busy ? null : () => onUndo(into), icon: const Icon(LucideIcons.undo2, size: 16), label: Text(context.t('تراجع عن الدمج')))),
          ],
          if (here.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(context.t('محافظ مدمجة في «{0}»', [wallet.name]), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textMuted)),
            for (final c in here)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.sourceWalletName, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
                      Text(
                        [context.t('سجل حتى {0}', [context.shortDate(c.date)]), context.t('وسيلة الدفع «{0}»', [c.instrumentName])].join(' · '),
                        style: TextStyle(fontSize: 11.5, color: p.textMuted),
                      ),
                    ]),
                  ),
                  TextButton(onPressed: busy ? null : () => onUndo(c), child: Text(context.t('تراجع'))),
                ]),
              ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- the steps

enum MergeStep {
  target('الحساب الأساسي'),
  preview('المعاينة'),
  balance('معالجة الرصيد'),
  confirm('التأكيد');

  const MergeStep(this.label);

  final String label;
}

/// Merge [source] into an account. Pops with the merge once the server recorded it.
class ConsolidationWizardScreen extends StatefulWidget {
  const ConsolidationWizardScreen({super.key, required this.source, this.today});

  final Wallet source;

  /// The merge day (default: today).
  final DateTime? today;

  @override
  State<ConsolidationWizardScreen> createState() => _ConsolidationWizardScreenState();
}

class _ConsolidationWizardScreenState extends State<ConsolidationWizardScreen> {
  MergeStep _step = MergeStep.target;
  List<Wallet>? _wallets;
  int? _target;
  TreatmentMode _mode = TreatmentMode.transfer;
  final _split = TextEditingController();
  final _bank = TextEditingController();
  final _name = TextEditingController();
  final _lastFour = TextEditingController();
  InstrumentKind _kind = InstrumentKind.debitCard;
  bool _rename = false;
  ConsolidationPreview? _preview;
  bool _loading = false;
  String? _error;
  ButtonPhase _phase = ButtonPhase.idle;
  final _requestId = ApiClient.requestId();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final all = await Repos.of(context).wallets.list();
        if (mounted) setState(() => _wallets = all);
      } on WriteFailure catch (e) {
        if (mounted) setState(() => (_wallets = const [], _error = e.message));
      }
    });
  }

  @override
  void dispose() {
    for (final c in [_split, _bank, _name, _lastFour]) {
      c.dispose();
    }
    super.dispose();
  }

  ConsolidationRequest? get _request {
    final amounts = treatmentAmounts(_mode, widget.source.balance, _split.text);
    if (_target == null || amounts == null) return null;
    return ConsolidationRequest(
      sourceWalletId: widget.source.id,
      targetWalletId: _target!,
      date: widget.today ?? DateTime.now(),
      transferAmount: amounts.$1,
      adjustmentAmount: amounts.$2,
      instrumentKind: _kind.api,
      instrumentName: _name.text,
      lastFour: _lastFour.text,
      renameSource: _rename,
      bankBalance: _bank.text,
    );
  }

  Future<void> _refresh() async {
    final request = _request;
    if (request == null) return setState(() => _preview = null);
    setState(() => (_loading = true, _error = null));
    try {
      final preview = await Repos.of(context).consolidations.preview(request);
      if (mounted) setState(() => _preview = preview);
    } on WriteFailure catch (e) {
      if (mounted) setState(() => (_preview = null, _error = e.message));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _canNext {
    final p = _preview;
    return switch (_step) {
      MergeStep.target => _target != null,
      MergeStep.preview => p != null && !p.blocked,
      MergeStep.balance || MergeStep.confirm => p != null && !p.blocked && p.problem == null && _request != null && !_loading,
    };
  }

  Future<void> _next() async {
    if (!_canNext || _phase != ButtonPhase.idle) return;
    if (_step == MergeStep.confirm) return _confirm();
    setState(() => _step = MergeStep.values[_step.index + 1]);
    await _refresh();
  }

  void _back() {
    if (_step == MergeStep.target) return Navigator.of(context).pop();
    setState(() => _step = MergeStep.values[_step.index - 1]);
  }

  Future<void> _confirm() async {
    final request = _request;
    final preview = _preview;
    if (request == null || preview == null) return;
    setState(() => (_phase = ButtonPhase.loading, _error = null));
    final repos = Repos.of(context);
    try {
      final merged = await repos.consolidations.confirm(request, previewHash: preview.previewHash, requestId: _requestId);
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 320));
      if (mounted) Navigator.of(context).pop(merged);
    } on WriteFailure catch (e) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() => (_phase = ButtonPhase.idle, _error = e.message));
      // The data changed since the preview: show the new one.
      await _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final muted = TextStyle(fontSize: 12.5, height: 1.6, color: p.textMuted);
    final preview = _preview;
    final targets = mergeTargets(_wallets ?? const [], widget.source);
    return FormPage(
      title: context.t('دمج محفظة في حساب'),
      saveLabel: context.t(_step == MergeStep.confirm ? 'تأكيد الدمج' : 'التالي'),
      phase: _phase,
      onSave: _canNext ? _next : null,
      formError: _error == null ? null : context.t(_error!),
      actions: [if (_step != MergeStep.target) TextButton(onPressed: _back, child: Text(context.t('السابق')))],
      header: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Wrap(spacing: 6, runSpacing: 6, children: [
          for (final s in MergeStep.values)
            DotBadge(
              label: '${s.index + 1}. ${context.t(s.label)}',
              background: s == _step ? p.brandSoft : p.neutralSoft,
              foreground: s == _step ? p.brandText : p.textMuted,
              height: 24,
              fontSize: 11.5,
            ),
        ]),
      ),
      children: [
        Text(context.t('المحفظة القديمة تتحول لوسيلة دفع على الحساب الأساسي، وتاريخها كله يفضل عليها. مفيش أي تغيير قبل التأكيد.'), style: muted),
        if (_step == MergeStep.target)
          FormSection(
            child: ChoiceGroup(
              label: context.t('الحساب الأساسي'),
              children: [
                for (final w in targets) ChoicePill(label: w.name, dot: Color(w.color), selected: _target == w.id, onTap: () => setState(() => (_target = w.id, _preview = null))),
              ],
            ),
          ),
        if (_step == MergeStep.target && _wallets != null && targets.isEmpty) Text(context.t('لا يوجد حساب نشط آخر بنفس العملة'), style: muted),
        if (_step != MergeStep.target && preview == null && _loading) Padding(padding: const EdgeInsets.only(top: 12), child: Text(context.t('جاري تجهيز المعاينة…'), style: muted)),
        if (_step == MergeStep.preview && preview != null) ConsolidationPreviewView(preview: preview, currency: widget.source.currency),
        if (_step == MergeStep.balance && preview != null) ..._balanceStep(context, preview),
        if (_step == MergeStep.confirm && preview != null) ...[
          ConsolidationOutcomeView(preview: preview, currency: widget.source.currency),
          const SizedBox(height: 8),
          Text(context.t('وسيلة دفع جديدة «{0}» ({1}) على «{2}»', [preview.instrumentName, context.t(_kind.label), preview.targetName]), style: TextStyle(fontSize: 13, color: p.text)),
          if (preview.settings.isNotEmpty) Text(context.t('{0} من الإعدادات تنتقل إلى «{1}»', [preview.settings.length, preview.targetName]), style: TextStyle(fontSize: 13, color: p.text)),
          Text(preview.renameTo == null ? context.t('«{0}» تتأرشف', [preview.sourceName]) : context.t('«{0}» تتأرشف باسم «{1}»', [preview.sourceName, preview.renameTo!]), style: TextStyle(fontSize: 13, color: p.text)),
          const SizedBox(height: 8),
          Text(context.t('تقدر تتراجع عن الدمج بالكامل بعد كده من صفحة الحساب.'), style: muted),
          if (preview.blocked) _Blockers(preview: preview),
        ],
      ],
    );
  }

  List<Widget> _balanceStep(BuildContext context, ConsolidationPreview preview) {
    final p = context.palette;
    void changed() => _refresh();
    return [
      _BalanceSource(preview: preview, currency: widget.source.currency),
      _Section(title: context.t('الرصيد ده إيه؟'), children: [
        for (final m in TreatmentMode.values)
          _TreatmentOption(
            mode: m,
            selected: _mode == m,
            onTap: () {
              setState(() => _mode = m);
              changed();
            },
          ),
      ]),
      if (_mode == TreatmentMode.split)
        FormSection(
          child: MallyTextField(
            label: context.t('مبلغ التحويل (الجزء الحقيقي)'),
            controller: _split,
            ltr: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            error: treatmentAmounts(_mode, widget.source.balance, _split.text) == null && _split.text.isNotEmpty ? context.t('من صفر لحد رصيد المحفظة القديمة') : null,
            onChanged: (_) => changed(),
          ),
        ),
      FormSection(
        child: MallyTextField(
          label: context.t('رصيد الحساب الفعلي حسب البنك (اختياري)'),
          controller: _bank,
          ltr: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          onChanged: (_) => changed(),
        ),
      ),
      Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('للمقارنة فقط — يساعدك تختار؛ المعاينة لا تختار بدلك'), style: TextStyle(fontSize: 12, color: p.textMuted))),
      if (preview.bankDifference != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(spacing: 4, children: [Text(context.t('الفرق بين رصيد البنك ورصيد الحساب بعد الدمج:'), style: TextStyle(fontSize: 12, color: p.text)), MoneyText(preview.bankDifference!, signed: true, currency: widget.source.currency)]),
        ),
      FormSection(
        child: ChoiceGroup(
          label: context.t('نوع وسيلة الدفع الجديدة'),
          children: [
            for (final k in InstrumentKind.values)
              ChoicePill(
                label: context.t(k.label),
                selected: _kind == k,
                onTap: () {
                  setState(() => _kind = k);
                  changed();
                },
              ),
          ],
        ),
      ),
      FormSection(
        child: MallyTextField(
          label: context.t('اسمها'),
          controller: _name,
          maxLength: 60,
          hint: widget.source.name,
          error: preview.blockers.where((b) => b.field == 'instrument.name').map((b) => context.t(b.message)).firstOrNull,
          onChanged: (_) => changed(),
        ),
      ),
      FormSection(
        child: MallyTextField(
          label: context.t('آخر 4 أرقام'),
          controller: _lastFour,
          ltr: true,
          hint: '1234',
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
          onChanged: (_) => changed(),
        ),
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: _rename,
        onChanged: (v) {
          setState(() => _rename = v ?? false);
          changed();
        },
        title: Text(context.t('غيّر اسم المحفظة القديمة إلى «{0}»', ['${widget.source.name} (${context.t('سجل قديم')})']), style: TextStyle(fontSize: 13, color: p.text)),
      ),
      ConsolidationOutcomeView(preview: preview, currency: widget.source.currency),
      if (preview.blocked) _Blockers(preview: preview),
    ];
  }
}

/// One answer about the balance: its title and what it does (long texts: a full-width tile, never a pill).
class _TreatmentOption extends StatelessWidget {
  const _TreatmentOption({required this.mode, required this.selected, required this.onTap});

  final TreatmentMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? p.brandSoft : Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: selected ? p.brandText : p.neutralSoft)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(selected ? LucideIcons.circleCheck : LucideIcons.circle, size: 18, color: selected ? p.brandText : p.textMuted),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.t(mode.title), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
                  const SizedBox(height: 2),
                  Text(context.t(mode.hint), style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: context.palette.textStrong)),
          const SizedBox(height: 6),
          ...children,
        ]),
      );
}

Widget _line(BuildContext context, String label, Money amount, String currency, {bool signed = false, bool strong = false}) {
  final p = context.palette;
  final style = TextStyle(fontSize: 13, fontWeight: strong ? FontWeight.w800 : FontWeight.w500, color: p.text);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(children: [Expanded(child: Text(label, style: style)), MoneyText(amount, signed: signed, currency: currency, style: style)]),
  );
}

class _BalanceSource extends StatelessWidget {
  const _BalanceSource({required this.preview, required this.currency});

  final ConsolidationPreview preview;
  final String currency;

  @override
  Widget build(BuildContext context) => _Section(title: context.t('رصيد «{0}» جاي منين؟', [preview.sourceName]), children: [
        _line(context, context.t('الرصيد الافتتاحي'), preview.opening, currency),
        _line(context, context.t('صافي التحويلات مع «{0}»', [preview.targetName]), preview.transfersWithTarget, currency, signed: true),
        _line(context, context.t('باقي الحركات'), preview.other, currency, signed: true),
        _line(context, context.t('الرصيد الحالي'), preview.sourceBalance, currency, strong: true),
      ]);
}

class _Blockers extends StatelessWidget {
  const _Blockers({required this.preview});

  final ConsolidationPreview preview;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: p.expenseSoft, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final b in preview.blockers)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(LucideIcons.triangleAlert, size: 16, color: p.expense),
              const SizedBox(width: 6),
              Expanded(child: Text(context.t(b.message), style: TextStyle(fontSize: 12.5, color: p.expense))),
            ]),
          ),
      ]),
    );
  }
}

class _Unchanged extends StatelessWidget {
  const _Unchanged();

  @override
  Widget build(BuildContext context) => _Section(title: context.t('اللي مش هيتغير'), children: [
        for (final line in consolidationUnchanged)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(LucideIcons.check, size: 14, color: context.palette.income),
              const SizedBox(width: 6),
              Expanded(child: Text(context.t(line), style: TextStyle(fontSize: 12, color: context.palette.textMuted))),
            ]),
          ),
      ]);
}

/// Both balances after the merge and the net worth change, from the server's preview.
class ConsolidationOutcomeView extends StatelessWidget {
  const ConsolidationOutcomeView({super.key, required this.preview, required this.currency});

  final ConsolidationPreview preview;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final problem = preview.problem;
    return _Section(title: context.t('النتيجة بعد الدمج'), children: [
      if (problem != null)
        Text(context.t(consolidationTreatmentMessages[problem] ?? problem), style: TextStyle(fontSize: 13, color: p.expense))
      else ...[
        _line(context, context.t('تحويل إلى «{0}»', [preview.targetName]), preview.transferAmount, currency),
        _line(context, context.t('تسوية دمج (تصحيح ازدواج)'), preview.adjustmentAmount, currency),
        _line(context, context.t('رصيد «{0}»', [preview.sourceName]), preview.sourceAfter, currency),
        _line(context, context.t('رصيد «{0}»', [preview.targetName]), preview.targetAfter, currency),
        _line(context, context.t('التغير في صافي الأصول'), preview.netWorthChange, currency, signed: true, strong: true),
      ],
      Text(context.t('الدخل والمصروف وكل الشهور السابقة لن تتغير.'), style: TextStyle(fontSize: 12, color: p.textMuted)),
    ]);
  }
}

/// The preview step: both sides, where the balance came from, possible duplicates, what moves and what doesn't.
class ConsolidationPreviewView extends StatelessWidget {
  const ConsolidationPreviewView({super.key, required this.preview, required this.currency});

  final ConsolidationPreview preview;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final muted = TextStyle(fontSize: 12, height: 1.5, color: p.textMuted);
    final pv = preview;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (pv.blocked) _Blockers(preview: pv),
      _Section(title: context.t('الطرفان'), children: [
        _line(context, context.t('المحفظة القديمة: «{0}»', [pv.sourceName]), pv.sourceBalance, currency),
        _line(context, context.t('الحساب الأساسي: «{0}»', [pv.targetName]), pv.targetBalance, currency),
        Text(
          pv.movements > 0 && pv.firstDate != null && pv.lastDate != null
              ? context.t('{0} حركة على «{1}» من {2} إلى {3} — كلها تفضل عليها', [pv.movements, pv.sourceName, context.shortDate(pv.firstDate!), context.shortDate(pv.lastDate!)])
              : context.t('لا توجد حركات على «{0}»', [pv.sourceName]),
          style: muted,
        ),
      ]),
      _BalanceSource(preview: pv, currency: currency),
      if (pv.duplicates.isNotEmpty)
        _Section(title: context.t('عمليات ممكن تكون متكررة (للعلم فقط)'), children: [
          Text(context.t('نفس المبلغ ونفس النوع خلال يوم بين المحفظتين. مفيش أي إجراء تلقائي عليها.'), style: muted),
          for (final d in pv.duplicates) _line(context, '${context.shortDate(d.date)} · ${context.t(d.kind == 'income' ? 'دخل' : 'مصروف')}${d.description == null ? '' : ' · ${d.description}'}', d.amount, currency),
        ]),
      _Section(title: context.t('اللي هينتقل إلى «{0}» (للمستقبل فقط)', [pv.targetName]), children: [
        if (pv.settings.isEmpty) Text(context.t('لا توجد إعدادات مرتبطة بالمحفظة القديمة'), style: muted),
        for (final s in pv.settings) Text('• ${settingLine(s, context.t)}', style: TextStyle(fontSize: 12.5, color: p.text)),
        if (pv.goalWarning) Text(context.t('تقدّم الأهداف المالية هيتقاس برصيد «{0}» بعد الدمج', [pv.targetName]), style: TextStyle(fontSize: 12, color: p.warning)),
      ]),
      if (pv.notMoving.isNotEmpty)
        _Section(title: context.t('تنبيهات'), children: [
          for (final n in pv.notMoving) Text('• ${context.t(consolidationNotMovingLabels[n] ?? n)}', style: muted),
        ]),
      const _Unchanged(),
    ]);
  }
}
