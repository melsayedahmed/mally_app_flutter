import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/api_client.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/installments/installments_repository.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/motion/pressable.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../../ui/widgets/money_text.dart';
import '../../ui/widgets/states.dart';
import '../../ui/widgets/surfaces.dart';
import 'installments_screen.dart' show planStatusLabels;
import 'line_look.dart';
import 'plan_actions.dart';

const _methods = {'interest_free': 'بدون فوائد', 'fixed_charge': 'تكلفة تمويل ثابتة', 'flat_rate': 'نسبة ثابتة', 'reducing_balance': 'متناقصة'};

/// One installment plan (web InstallmentPlanPage): the purchase, what is paid
/// and left, each installment (its own page: pay, mark unpaid, correct or assign
/// a payment, move its due date, change its number); edit the plan, pay several
/// installments, reschedule, undo the down payment, pay it off early at the
/// bank's quote; cancel or delete it with a reason.
class PlanDetailScreen extends StatefulWidget {
  const PlanDetailScreen({super.key, required this.id});

  final int id;

  @override
  State<PlanDetailScreen> createState() => _PlanDetailScreenState();
}

class _PlanDetailScreenState extends State<PlanDetailScreen> {
  InstallmentPlan? _plan;
  String? _error;
  late final _repos = Repos.of(context);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
      _repos.changes.addListener(_load);
    });
  }

  @override
  void dispose() {
    _repos.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final pl = await _repos.installments.get(widget.id);
      if (mounted) setState(() => _plan = pl);
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e.code == 'NOT_FOUND' ? 'السجل غير موجود — ربما حُذف' : e.message);
    }
  }

  /// One installment's page: pay it, mark it unpaid, correct or assign a payment, move its due date, change its number.
  Future<void> _line(PlanLine line) => openLine(context, widget.id, line.id, payForm: (plan, l) => _PayLineForm(plan: plan, line: l));

  /// Pays the next installment straight away.
  Future<void> _payNext(PlanLine line) async {
    final message = await Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => _PayLineForm(plan: _plan!, line: line)));
    if (message != null && mounted) showDone(context, context.t(message));
  }

  Future<void> _settle() async {
    final message = await Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => _SettleForm(plan: _plan!)));
    if (message != null && mounted) showDone(context, context.t(message));
  }

  Future<void> _cancel() async {
    final reason = await askReason(context, title: context.t('إلغاء الخطة'), message: context.t('تتوقف الأقساط القادمة ويبقى ما سُدد في السجل.'), confirmLabel: context.t('إلغاء الخطة'));
    if (reason == null) return;
    try {
      await _repos.installments.cancel(widget.id, reason);
      _repos.changed();
      if (mounted) showDone(context, context.t('تم إلغاء الخطة'));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    }
  }

  Future<void> _delete() async {
    try {
      final preview = await _repos.installments.deletePreview(widget.id);
      if (!mounted) return;
      if (preview['canDelete'] == false) {
        final blockers = (preview['blockers'] as List? ?? const []).join('\n');
        return showProblem(context, context.t(blockers.isEmpty ? 'لا يمكن حذف هذه الخطة' : blockers));
      }
      final reason = await askReason(context, title: context.t('حذف عملية الشراء نهائياً'), message: context.t('تُعكس كل دفعات الشراء وتُحذف الخطة وأقساطها. اكتب السبب للتأكيد.'), confirmLabel: context.t('حذف'));
      if (reason == null) return;
      await _repos.installments.delete(widget.id, reason);
      _repos.changed();
      if (!mounted) return;
      Navigator.of(context).pop();
      showDone(context, context.t('تم حذف الخطة'));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pl = _plan;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        title: Text(pl?.description ?? context.t('خطة التقسيط'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
        actions: [
          if (pl != null)
            PopupMenuButton<String>(
              tooltip: context.t('خيارات'),
              icon: Icon(LucideIcons.ellipsisVertical, color: p.text),
              onSelected: (v) => switch (v) {
                'edit' => openEditPlan(context, pl),
                'pay' => openPayPlan(context, pl),
                'reschedule' => openReschedule(context, pl),
                'undoDown' => openUndoDownPayment(context, pl),
                'cancel' => _cancel(),
                _ => _delete(),
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(context.t('تعديل بيانات الخطة'))),
                if (pl.isActive && pl.lines.any((l) => !l.superseded && l.remaining.isPositive)) PopupMenuItem(value: 'pay', child: Text(context.t('سداد أقساط'))),
                if (pl.isActive) PopupMenuItem(value: 'reschedule', child: Text(context.t('إعادة جدولة الأقساط القادمة'))),
                if (pl.isActive && pl.downPayment.isPositive) PopupMenuItem(value: 'undoDown', child: Text(context.t('التراجع عن تسجيل المقدم'))),
                if (pl.isActive && pl.canCancel) PopupMenuItem(value: 'cancel', child: Text(context.t('إلغاء الخطة'))),
                PopupMenuItem(value: 'delete', child: Text(context.t('حذف عملية الشراء نهائياً'), style: TextStyle(color: p.expense))),
              ],
            ),
        ],
      ),
      body: AmbientBackground(
        child: pl == null
            ? Center(child: _error == null ? const CircularProgressIndicator(strokeWidth: 2.6) : Padding(padding: const EdgeInsets.all(20), child: StateMessage(icon: LucideIcons.fileX, tone: StateTone.error, title: context.t(_error!))))
            : RefreshIndicator(
                onRefresh: _load,
                color: p.brandText,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
                  children: [
                    HeroSurface(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text('${pl.cardName} · ${context.t(_methods[pl.method] ?? pl.method)}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.textMuted))),
                          if (!pl.isActive) DotBadge(label: context.t(planStatusLabels[pl.status] ?? pl.status), background: p.neutralSoft, foreground: p.textMuted),
                        ]),
                        const SizedBox(height: 6),
                        Text(context.t('المتبقي'), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
                        FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: MoneyText(pl.remaining, currency: pl.currency, style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: p.textStrong))),
                        const SizedBox(height: 10),
                        UsageBar(fraction: pl.totalPayable.isZero ? 0 : pl.paidTotal.shareOf(pl.totalPayable), color: p.brandText, semanticLabel: context.t('ما تم سداده')),
                        const SizedBox(height: 8),
                        Text(context.t('{0} من {1} أقساط', [pl.installmentsPaid, pl.count]), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
                        if (pl.isActive) ...[
                          const SizedBox(height: 14),
                          Row(children: [
                            if (pl.next != null)
                              Expanded(child: SheetButton(icon: LucideIcons.banknote, label: context.t('دفع القسط القادم'), color: MallyColors.brand600, onTap: () => _payNext(pl.lines.firstWhere((l) => !l.isPaid)))),
                            if (pl.next != null) const SizedBox(width: 10),
                            Expanded(child: SheetButton(label: context.t('سداد مبكر'), onTap: _settle)),
                          ]),
                        ],
                      ]),
                    ),
                    const SizedBox(height: 14),
                    GlassSurface(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      child: Column(children: [
                        _fact(context, 'مبلغ الشراء', MoneyText(pl.purchaseAmount, currency: pl.currency)),
                        if (pl.downPayment.isPositive) _fact(context, 'المقدم', MoneyText(pl.downPayment, currency: pl.currency)),
                        _fact(context, 'الفوائد', MoneyText(pl.totalInterest, currency: pl.currency)),
                        _fact(context, 'الرسوم', MoneyText(pl.totalFees, currency: pl.currency)),
                        _fact(context, 'الإجمالي المستحق', MoneyText(pl.totalPayable, currency: pl.currency, style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong))),
                        _fact(context, 'تاريخ الشراء', Text(context.longDate(pl.purchaseDate))),
                      ]),
                    ),
                    const SizedBox(height: 18),
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(context.t('الأقساط'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong))),
                    const SizedBox(height: 8),
                    GlassSurface(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(children: [
                        for (var i = 0; i < pl.lines.length; i++) ...[
                          if (i > 0) Divider(height: 1, thickness: 1, indent: 14, endIndent: 14, color: p.isDark ? const Color(0x0FFFFFFF) : p.divider),
                          _lineRow(context, pl, pl.lines[i]),
                        ],
                      ]),
                    ),
                    if (pl.isActive) Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t('اضغط قسطاً لسداده أو تصحيح سداده أو تغيير موعده ورقمه.'), style: TextStyle(fontSize: 12, color: p.textMuted))),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _fact(BuildContext context, String label, Widget value) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Text(context.t(label), style: TextStyle(fontSize: 13.5, color: p.textMuted)),
        const Spacer(),
        DefaultTextStyle.merge(style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.text), child: value),
      ]),
    );
  }

  Widget _lineRow(BuildContext context, InstallmentPlan pl, PlanLine l) {
    final p = context.palette;
    final (bg, fg, label) = installmentLineLook(context, l.status, l.dueDate);
    return Pressable(
      onTap: () => _line(l),
      scale: 0.985,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(children: [
          Container(width: 30, height: 30, alignment: Alignment.center, decoration: BoxDecoration(color: bg, shape: BoxShape.circle), child: l.status == 'paid' ? Icon(LucideIcons.check, size: 15, color: fg) : Text('${l.number}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: fg))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.longDate(l.dueDate), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
              Text(context.t(label), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            MoneyText(l.amount, currency: pl.currency, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
            if (l.status == 'partial') MoneyText(l.remaining, currency: pl.currency, style: TextStyle(fontSize: 10.5, color: p.textMuted)),
          ]),
        ]),
      ),
    );
  }
}

/// Pays one installment: from a wallet (a card repayment), or recorded without any wallet.
class _PayLineForm extends StatefulWidget {
  const _PayLineForm({required this.plan, required this.line});

  final InstallmentPlan plan;
  final PlanLine line;

  @override
  State<_PayLineForm> createState() => _PayLineFormState();
}

class _PayLineFormState extends State<_PayLineForm> {
  final _requestId = ApiClient.requestId();
  late final _amount = TextEditingController(text: widget.line.remaining.formatAbs().replaceAll(',', ''));
  DateTime _date = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  bool _external = false;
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
        _wallets = [for (final w in list) if (w.isActive && !w.isCreditCard && w.currency == widget.plan.currency) w];
        _walletId = _wallets!.firstOrNull?.id;
      });
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_phase != ButtonPhase.idle) return;
    final errors = <String, String>{'amount': ?amountError(_amount.text), if (!_external && _walletId == null) 'fromWalletId': 'اختر المحفظة التي تسدد منها'};
    if (errors.isNotEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() => _errors = errors);
    }
    setState(() => _phase = ButtonPhase.loading);
    final repos = Repos.of(context);
    try {
      final full = _amount.text.trim() == widget.line.remaining.formatAbs().replaceAll(',', '');
      await repos.installments.payLine(widget.line.id, date: _date, fromWalletId: _external ? null : _walletId, amount: full ? null : _amount.text.trim(), requestId: _requestId);
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted) Navigator.of(context).pop('تم سداد القسط');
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
    return FormPage(
      title: context.t('سداد القسط {0}', [widget.line.number]),
      saveLabel: context.t('حفظ'),
      phase: _phase,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: _wallets == null ? null : _save,
      children: [
        Text('${widget.plan.description} · ${context.longDate(widget.line.dueDate)}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.textMuted)),
        FormSection(child: MoneyField(label: context.t('المبلغ'), controller: _amount, currency: widget.plan.currency, large: true, error: _err('amount'))),
        FormSection(child: DateChoice(value: _date, lastDate: DateTime.now(), onChanged: (d) => setState(() => _date = d))),
        FormSection(
          child: GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: ToggleRow(title: context.t('سداد بدون التأثير على المحفظة'), subtitle: context.t('دُفع من خارج التطبيق: يُسدد القسط ودين البطاقة دون خصم من أي محفظة'), value: _external, onChanged: (v) => setState(() => _external = v)),
          ),
        ),
        if (!_external && _wallets != null)
          FormSection(
            child: ChoiceGroup(label: context.t('من محفظة'), error: _err('fromWalletId'), children: [
              for (final w in _wallets!) ChoicePill(label: w.name, dot: Color(w.color), selected: _walletId == w.id, onTap: () => setState(() => _walletId = w.id)),
            ]),
          ),
      ],
    );
  }
}

/// Pays a plan off early: the bank's quote for the chosen day, from a wallet or left owed on the card.
class _SettleForm extends StatefulWidget {
  const _SettleForm({required this.plan});

  final InstallmentPlan plan;

  @override
  State<_SettleForm> createState() => _SettleFormState();
}

class _SettleFormState extends State<_SettleForm> {
  final _requestId = ApiClient.requestId();
  DateTime _date = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  SettlementQuote? _quote;
  String? _quoteError;
  int? _walletId;
  bool _fromWallet = true;
  List<Wallet>? _wallets;
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _loadQuote();
      final list = await Repos.of(context).wallets.list();
      if (!mounted) return;
      setState(() {
        _wallets = [for (final w in list) if (w.isActive && !w.isCreditCard && w.currency == widget.plan.currency) w];
        _walletId = _wallets!.firstOrNull?.id;
      });
    });
  }

  Future<void> _loadQuote() async {
    setState(() {
      _quote = null;
      _quoteError = null;
    });
    try {
      final q = await Repos.of(context).installments.settlementQuote(widget.plan.id, _date);
      if (mounted) setState(() => _quote = q);
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _quoteError = e.message);
    }
  }

  Future<void> _save() async {
    if (_phase != ButtonPhase.idle || _quote == null) return;
    setState(() => _phase = ButtonPhase.loading);
    final repos = Repos.of(context);
    try {
      await repos.installments.settle(widget.plan.id, date: _date, fromWalletId: _fromWallet ? _walletId : null, requestId: _requestId);
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted) Navigator.of(context).pop('تم سداد الخطة');
    } on WriteFailure catch (e) {
      if (mounted) {
        setState(() {
          _phase = ButtonPhase.idle;
          _formError = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final q = _quote;
    final c = widget.plan.currency;
    Widget row(String label, Widget v) => Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [Text(context.t(label), style: TextStyle(fontSize: 13.5, color: p.textMuted)), const Spacer(), v]));
    return FormPage(
      title: context.t('سداد مبكر للخطة'),
      saveLabel: context.t('سداد الخطة'),
      phase: _phase,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: q == null ? null : _save,
      children: [
        DateChoice(value: _date, lastDate: DateTime.now(), onChanged: (d) {
          setState(() => _date = d);
          _loadQuote();
        }),
        FormSection(
          child: GlassSurface(
            padding: const EdgeInsets.all(14),
            child: q == null
                ? (_quoteError == null ? const Shimmer(child: SkeletonBox(height: 110)) : Text(context.t(_quoteError!), style: TextStyle(color: p.expense)))
                : Column(children: [
                    row('الأصل المتبقي', MoneyText(q.remainingPrincipal, currency: c)),
                    row('فوائد مستحقة', MoneyText(q.interestKept, currency: c)),
                    if (q.interestWaived.isPositive) row('فوائد مُعفاة', MoneyText(q.interestWaived, currency: c, style: TextStyle(color: p.income))),
                    row('رسوم', MoneyText(q.feesKept, currency: c)),
                    const Divider(),
                    row('الإجمالي', MoneyText(q.total, currency: c, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong))),
                  ]),
          ),
        ),
        FormSection(
          child: GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: ToggleRow(title: context.t('ادفعه الآن من محفظة'), subtitle: context.t('وإلا يبقى مستحقاً على البطاقة'), value: _fromWallet, onChanged: (v) => setState(() => _fromWallet = v)),
          ),
        ),
        if (_fromWallet && _wallets != null)
          FormSection(
            child: ChoiceGroup(label: context.t('من محفظة'), children: [
              for (final w in _wallets!) ChoicePill(label: w.name, dot: Color(w.color), selected: _walletId == w.id, onTap: () => setState(() => _walletId = w.id)),
            ]),
          ),
      ],
    );
  }
}

