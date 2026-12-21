import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/installments/installments_repository.dart';
import '../../data/transactions/transaction_models.dart';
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

// The installment plan's actions beyond paying and cancelling, as on the web:
// one installment's page (pay, mark unpaid, correct a payment, assign a card
// payment, move its due date, change its number), editing the plan, paying
// several installments, rescheduling, and undoing the down payment.

String _plain(Money m) => m.formatAbs().replaceAll(',', '');

DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

Future<List<Wallet>> _payingWallets(BuildContext context, String currency) async {
  final list = await Repos.of(context).wallets.list();
  return [for (final w in list) if (w.isActive && !w.isCreditCard && w.currency == currency) w];
}

/// Runs a write from a form: the server's field errors land on the form, anything else above it.
mixin _Saving<T extends StatefulWidget> on State<T> {
  Map<String, String> errors = const {};
  String? formError;
  ButtonPhase phase = ButtonPhase.idle;

  String? err(String k) => errors[k] == null ? null : context.t(errors[k]!);

  Future<void> saving(Future<void> Function() write, String done) async {
    if (phase != ButtonPhase.idle) return;
    setState(() => phase = ButtonPhase.loading);
    final repos = Repos.of(context);
    try {
      await write();
      repos.changed();
      if (!mounted) return;
      setState(() => phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted) Navigator.of(context).pop(done);
    } on WriteFailure catch (e) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        phase = ButtonPhase.idle;
        errors = e.fields;
        formError = e.fields.isEmpty ? e.message : null;
      });
    }
  }

  void refuse(Map<String, String> found) {
    HapticFeedback.mediumImpact();
    setState(() => errors = found);
  }
}

Future<void> _openForm(BuildContext context, Widget form) async {
  final message = await Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => form));
  if (message != null && context.mounted) showDone(context, context.t(message));
}

Future<void> openEditPlan(BuildContext context, InstallmentPlan plan) => _openForm(context, _EditPlanForm(plan: plan));

Future<void> openReschedule(BuildContext context, InstallmentPlan plan) => _openForm(context, _RescheduleForm(plan: plan));

Future<void> openPayPlan(BuildContext context, InstallmentPlan plan) => _openForm(context, _PayPlanForm(plan: plan));

Future<void> openUndoDownPayment(BuildContext context, InstallmentPlan plan) => _openForm(context, _UndoDownPaymentForm(plan: plan));

Future<void> openLine(BuildContext context, int planId, int lineId, {required Widget Function(InstallmentPlan plan, PlanLine line) payForm}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LineScreen(planId: planId, lineId: lineId, payForm: payForm)));

String lineTitle(BuildContext context, PlanLine l, int count) => switch (l.kind) {
      'down_payment' => context.t('المقدم'),
      'settlement' => context.t('سداد مبكر'),
      _ => context.t('القسط {0} من {1}', [l.number, count]),
    };

// ---------------------------------------------------------------- one installment

/// One installment (web InstallmentLineModal): its figures and payments, and every action on it.
class LineScreen extends StatefulWidget {
  const LineScreen({super.key, required this.planId, required this.lineId, required this.payForm});

  final int planId;
  final int lineId;
  final Widget Function(InstallmentPlan plan, PlanLine line) payForm;

  @override
  State<LineScreen> createState() => _LineScreenState();
}

class _LineScreenState extends State<LineScreen> {
  InstallmentPlan? _plan;
  String? _error;
  bool _busy = false;
  DateTime? _due;
  final _number = TextEditingController();
  int? _assign;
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
    _number.dispose();
    super.dispose();
  }

  PlanLine? get _line => _plan?.lines.where((l) => l.id == widget.lineId).firstOrNull;

  Future<void> _load() async {
    try {
      final pl = await _repos.installments.get(widget.planId);
      if (!mounted) return;
      setState(() {
        _plan = pl;
        final l = _line;
        if (l != null) {
          _due = l.dueDate;
          _number.text = '${l.number}';
        }
        _assign = null;
      });
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _run(Future<void> Function() write, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await write();
      _repos.changed();
      if (mounted) showDone(context, context.t(done));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.fields.values.firstOrNull ?? e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _unpay(PlanLine l) async {
    final reason = await askReason(context, title: context.t('تعليم كغير مدفوع'), message: context.t('تُعكس دفعات هذا القسط وتبقى في السجل بالسبب الذي تكتبه.'), confirmLabel: context.t('تعليم كغير مدفوع'));
    if (reason == null) return;
    await _run(() => _repos.installments.unpayLine(l.id, reason), 'أصبح القسط غير مدفوع');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final pl = _plan;
    final l = _line;
    return Scaffold(
      appBar: AppBar(backgroundColor: p.background, surfaceTintColor: Colors.transparent, title: Text(pl == null || l == null ? context.t('القسط') : lineTitle(context, l, pl.count), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong))),
      body: AmbientBackground(
        child: pl == null || l == null
            ? Center(child: _error == null && pl == null ? const CircularProgressIndicator(strokeWidth: 2.6) : Padding(padding: const EdgeInsets.all(20), child: StateMessage(icon: LucideIcons.fileX, tone: StateTone.error, title: context.t(_error ?? 'السجل غير موجود — ربما حُذف'))))
            : ListView(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
                children: _body(context, pl, l),
              ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, InstallmentPlan pl, PlanLine l) {
    final p = context.palette;
    final c = pl.currency;
    final active = pl.status != 'cancelled' && !l.superseded;
    final assignable = [for (final x in pl.payments) if (x.method == 'wallet' && x.transferId != null && !x.reversed && x.lineId != l.id) x];
    Widget fact(String label, Widget v) => Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [Text(context.t(label), style: TextStyle(fontSize: 13.5, color: p.textMuted)), const Spacer(), DefaultTextStyle.merge(style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.text), child: v)]));
    Widget heading(IconData icon, String text) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
          child: Row(children: [Icon(icon, size: 17, color: p.brandText), const SizedBox(width: 8), Text(context.t(text), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong))]),
        );
    Widget hint(String text) => Padding(padding: const EdgeInsets.only(top: 8), child: Text(text, style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted)));
    return [
      GlassSurface(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(children: [
          fact('موعد الاستحقاق', Text(context.longDate(l.dueDate))),
          fact('القسط', MoneyText(l.amount, currency: c)),
          if (l.interest.isPositive) fact('الفوائد', MoneyText(l.interest, currency: c)),
          if (l.fees.isPositive) fact('الرسوم', MoneyText(l.fees, currency: c)),
          fact('المدفوع', MoneyText(l.paid, currency: c)),
          fact('المتبقي', MoneyText(l.remaining, currency: c, style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong))),
        ]),
      ),
      if (active && (l.remaining.isPositive || (l.paid.isPositive && !l.locked))) ...[
        const SizedBox(height: 14),
        Row(children: [
          if (l.remaining.isPositive)
            Expanded(
              child: SheetButton(
                icon: LucideIcons.banknote,
                label: context.t('سداد'),
                color: MallyColors.brand600,
                onTap: () => _openForm(context, widget.payForm(pl, l)),
              ),
            ),
          if (l.remaining.isPositive && l.paid.isPositive && !l.locked) const SizedBox(width: 10),
          if (l.paid.isPositive && !l.locked) Expanded(child: SheetButton(icon: LucideIcons.undo2, label: context.t('تعليم كغير مدفوع'), busy: _busy, onTap: () => _unpay(l))),
        ]),
      ],
      if (l.payments.isNotEmpty) ...[
        heading(LucideIcons.receipt, 'المدفوعات'),
        GlassSurface(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(children: [
            for (final pay in l.payments)
              Pressable(
                onTap: active ? () => _openForm(context, _CorrectPaymentForm(plan: pl, line: l, payment: pay)) : null,
                scale: 0.985,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(context.longDate(pay.date), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
                        Text(pay.isExternal ? context.t('بدون محفظة') : context.t('من {0}', [pay.fromWalletName ?? context.t('محفظة')]), style: TextStyle(fontSize: 12, color: p.textMuted)),
                      ]),
                    ),
                    MoneyText(pay.amount, currency: c, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.textStrong)),
                    if (active) ...[const SizedBox(width: 8), Icon(LucideIcons.pencil, size: 15, color: p.textFaint)],
                  ]),
                ),
              ),
          ]),
        ),
        if (active) hint(context.t('اضغط سداداً لتصحيحه.')),
      ],
      if (active && l.paid.isPositive && l.payments.isEmpty) hint(context.t('هذا القسط مسدد ضمن سداد عام للبطاقة (يُوزَّع على الأقدم استحقاقاً). لتعليمه كغير مدفوع أو تصحيح سداده، اربط ذلك السداد بهذا القسط أولاً من الأسفل.')),
      if (active && assignable.isNotEmpty) ...[
        heading(LucideIcons.link2, 'ربط سداد موجود'),
        GlassSurface(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(context.t('لا تتحرك أي أموال: يُحسب السداد لهذا القسط أولاً بدلاً من الأقدم استحقاقاً.'), style: TextStyle(fontSize: 12, height: 1.5, color: p.textMuted)),
            const SizedBox(height: 10),
            ChoiceGroup(label: context.t('السداد'), children: [
              for (final x in assignable)
                ChoicePill(
                  label: '${context.shortDate(x.date)} · ${x.amount.formatAbs()} · ${x.fromWalletName ?? context.t('محفظة')}${x.lineId != null ? ' · ${context.t('مربوط بقسط آخر')}' : ''}',
                  selected: _assign == x.transferId,
                  onTap: () => setState(() => _assign = x.transferId),
                ),
            ]),
            const SizedBox(height: 12),
            SheetButton(label: context.t('ربط'), busy: _busy, onTap: () {
              if (_assign == null) return;
              _run(() => _repos.installments.assignLinePayment(l.id, _assign!), 'تم ربط السداد بهذا القسط');
            }),
          ]),
        ),
      ],
      if (active && l.kind == 'installment') ...[
        heading(LucideIcons.calendarClock, 'موعد الاستحقاق'),
        GlassSurface(
          padding: const EdgeInsets.all(14),
          child: l.dueDateEditable
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  DateChoice(label: context.t('الموعد الجديد'), value: _due ?? l.dueDate, firstDate: _today(), onChanged: (d) => setState(() => _due = d)),
                  const SizedBox(height: 12),
                  SheetButton(label: context.t('حفظ الموعد'), busy: _busy, onTap: () {
                    final d = _due;
                    if (d == null || d == l.dueDate) return;
                    _run(() => _repos.installments.moveLineDueDate(l.id, d), 'تم نقل موعد القسط');
                  }),
                  hint(context.t('يتغير موعد هذا القسط وحده؛ المبلغ والأقساط الأخرى والمدفوعات لا تتغير. في بطاقة الكشف يُضبط الموعد على تاريخ استحقاق الكشف الذي يُفوتر فيه.')),
                ])
              : Text(
                  context.t(l.paid.isPositive || l.payments.isNotEmpty ? 'لا يتغير موعد قسط عليه سداد — تراجع عن السداد أولاً.' : 'هذا القسط مُفوتر أو حل موعد فوترته — يبقى موعده كما هو.'),
                  style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textMuted),
                ),
        ),
        heading(LucideIcons.hash, 'رقم القسط'),
        GlassSurface(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            MallyTextField(label: context.t('الرقم'), controller: _number, ltr: true, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 3),
            const SizedBox(height: 4),
            SheetButton(label: context.t('حفظ الرقم'), busy: _busy, onTap: () {
              final n = int.tryParse(_number.text.trim());
              if (n == null || n == l.number) return;
              _run(() => _repos.installments.renumberLine(l.id, n), 'تم تغيير رقم القسط');
            }),
            hint(context.t('من 1 إلى {0}. إن كان الرقم لقسط آخر يُبدَّل الرقمان. الاستحقاق والمبلغ والمدفوعات لا تتغير؛ ترتيب السداد العام يتبع تاريخ الاستحقاق.', [pl.count])),
          ]),
        ),
      ],
    ];
  }
}

// ---------------------------------------------------------------- correct a payment

class _CorrectPaymentForm extends StatefulWidget {
  const _CorrectPaymentForm({required this.plan, required this.line, required this.payment});

  final InstallmentPlan plan;
  final PlanLine line;
  final LinePayment payment;

  @override
  State<_CorrectPaymentForm> createState() => _CorrectPaymentFormState();
}

class _CorrectPaymentFormState extends State<_CorrectPaymentForm> with _Saving {
  final _requestId = ApiClient.requestId();
  late final _amount = TextEditingController(text: _plain(widget.payment.amount));
  late final _notes = TextEditingController(text: widget.payment.notes ?? '');
  final _reason = TextEditingController();
  late DateTime _date = widget.payment.date;
  late bool _external = widget.payment.isExternal;
  late int? _walletId = widget.payment.fromWalletId;
  List<Wallet>? _wallets;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final list = await _payingWallets(context, widget.plan.currency);
      if (!mounted) return;
      setState(() {
        _wallets = list;
        _walletId ??= list.firstOrNull?.id;
      });
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    final found = <String, String>{
      'amount': ?amountError(_amount.text),
      if (!_external && _walletId == null) 'fromWalletId': 'اختر المحفظة التي تسدد منها',
      if (_reason.text.trim().isEmpty) 'reason': 'هذا الحقل مطلوب',
    };
    if (found.isNotEmpty) return refuse(found);
    saving(
      () => Repos.of(context).installments.correctLinePayment(widget.line.id, widget.payment.id, reason: _reason.text, fromWalletId: _external ? null : _walletId, date: _date, amount: _amount.text.trim(), notes: _notes.text, requestId: _requestId),
      'تم تصحيح السداد',
    );
  }

  @override
  Widget build(BuildContext context) {
    return FormPage(
      title: context.t('تصحيح السداد'),
      saveLabel: context.t('حفظ التصحيح'),
      phase: phase,
      formError: formError == null ? null : context.t(formError!),
      onSave: _wallets == null ? null : _save,
      children: [
        Text(context.t('يُستبدل السداد القديم بالجديد ويبقى القديم في السجل بالسبب.'), style: TextStyle(fontSize: 12.5, height: 1.5, color: context.palette.textMuted)),
        FormSection(top: 12, child: MoneyField(label: context.t('المبلغ'), controller: _amount, currency: widget.plan.currency, large: true, error: err('amount'))),
        FormSection(child: DateChoice(value: _date, lastDate: DateTime.now(), error: err('date'), onChanged: (d) => setState(() => _date = d))),
        FormSection(
          child: GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: ToggleRow(title: context.t('سداد بدون التأثير على المحفظة'), subtitle: context.t('دُفع من خارج التطبيق: لا يُخصم من أي محفظة'), value: _external, onChanged: (v) => setState(() => _external = v)),
          ),
        ),
        if (!_external && _wallets != null)
          FormSection(
            child: ChoiceGroup(label: context.t('من محفظة'), error: err('fromWalletId'), children: [
              for (final w in _wallets!) ChoicePill(label: w.name, dot: Color(w.color), selected: _walletId == w.id, onTap: () => setState(() => _walletId = w.id)),
            ]),
          ),
        FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLength: 300, error: err('notes'))),
        FormSection(child: MallyTextField(label: context.t('سبب التصحيح'), controller: _reason, maxLength: 300, error: err('reason'))),
      ],
    );
  }
}

// ---------------------------------------------------------------- edit the plan

class _EditPlanForm extends StatefulWidget {
  const _EditPlanForm({required this.plan});

  final InstallmentPlan plan;

  @override
  State<_EditPlanForm> createState() => _EditPlanFormState();
}

class _EditPlanFormState extends State<_EditPlanForm> with _Saving {
  late final _description = TextEditingController(text: widget.plan.description);
  late final _notes = TextEditingController(text: widget.plan.notes ?? '');
  late int? _category = widget.plan.categoryId;
  List<RefOption>? _categories;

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
    _description.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final found = <String, String>{
      if (_description.text.trim().isEmpty) 'description': 'هذا الحقل مطلوب',
      if (_category == null) 'categoryId': 'اختر التصنيف',
    };
    if (found.isNotEmpty) return refuse(found);
    saving(() => Repos.of(context).installments.update(widget.plan.id, description: _description.text, categoryId: _category!, notes: _notes.text), 'تم حفظ التعديلات');
  }

  @override
  Widget build(BuildContext context) {
    return FormPage(
      title: context.t('تعديل بيانات الخطة'),
      saveLabel: context.t('حفظ'),
      phase: phase,
      formError: formError == null ? null : context.t(formError!),
      onSave: _categories == null ? null : _save,
      children: [
        MallyTextField(label: context.t('الوصف'), controller: _description, maxLength: 200, icon: LucideIcons.shoppingBag, error: err('description')),
        if (_categories != null)
          FormSection(
            child: ChoiceGroup(label: context.t('التصنيف'), error: err('categoryId'), children: [
              for (final cat in _categories!) ChoicePill(label: cat.name, dot: cat.color == null ? null : Color(cat.color!), selected: _category == cat.id, onTap: () => setState(() => _category = cat.id)),
            ]),
          ),
        FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLines: 3, maxLength: 500, error: err('notes'))),
      ],
    );
  }
}

// ---------------------------------------------------------------- reschedule

class _RescheduleForm extends StatefulWidget {
  const _RescheduleForm({required this.plan});

  final InstallmentPlan plan;

  @override
  State<_RescheduleForm> createState() => _RescheduleFormState();
}

class _RescheduleFormState extends State<_RescheduleForm> with _Saving {
  late final List<PlanLine> _open = [for (final l in widget.plan.lines) if (!l.superseded && !l.locked && l.kind == 'installment') l];
  late final _count = TextEditingController(text: '${_open.length}');
  late final _rate = TextEditingController(text: widget.plan.rate ?? '');
  final _charge = TextEditingController();
  final _reason = TextEditingController();
  late DateTime _firstDue = _open.firstOrNull?.dueDate ?? _today();
  late String _method = widget.plan.method;
  late String _rateBasis = widget.plan.rateBasis == 'monthly' ? 'monthly' : 'annual_nominal';

  @override
  void dispose() {
    for (final c in [_count, _rate, _charge, _reason]) {
      c.dispose();
    }
    super.dispose();
  }

  Money _sum(Money Function(PlanLine) f) => _open.fold(Money.zero, (a, l) => a + f(l));

  void _save() {
    final count = int.tryParse(_count.text.trim());
    final found = <String, String>{
      if (count == null || count < 1) 'count': 'عدد الأقساط مطلوب',
      if ((_method == 'flat_rate' || _method == 'reducing_balance') && _rate.text.trim().isEmpty) 'rate': 'حدد نسبة الفائدة',
      if (_method == 'fixed_charge') 'financeCharge': ?amountError(_charge.text, allowZero: true),
    };
    if (found.isNotEmpty) return refuse(found);
    final draft = RescheduleDraft(
      count: count!,
      firstDueDate: _firstDue,
      method: _method,
      rate: _rate.text.trim().isEmpty ? null : _rate.text.trim(),
      rateBasis: _rateBasis,
      financeCharge: _charge.text.trim().isEmpty ? null : _charge.text.trim(),
      reason: _reason.text,
    );
    saving(() => Repos.of(context).installments.reschedule(widget.plan.id, draft), 'تمت إعادة الجدولة');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = widget.plan.currency;
    Widget fig(String label, Money v) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.t(label), style: TextStyle(fontSize: 11.5, color: p.textMuted)),
            FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: MoneyText(v, currency: c, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text))),
          ]),
        );
    return FormPage(
      title: context.t('إعادة جدولة الأقساط القادمة'),
      saveLabel: context.t('تأكيد إعادة الجدولة'),
      phase: phase,
      formError: formError == null ? null : context.t(formError!),
      onSave: _open.isEmpty ? null : _save,
      children: [
        Text(context.t('تُعاد جدولة الأقساط التي لم تُفوتر بعد فقط. الأقساط المفوترة أو المدفوعة وكشوف الحساب المغلقة تبقى كما هي، والأقساط القديمة تُحفظ في السجل.'), style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textMuted)),
        FormSection(
          top: 12,
          child: GlassSurface(
            padding: const EdgeInsets.all(14),
            child: _open.isEmpty
                ? Text(context.t('لا توجد أقساط لم تُفوتر لإعادة جدولتها.'), style: TextStyle(fontSize: 13, color: p.textMuted))
                : Row(children: [fig('أصل متبقٍ', _sum((l) => l.principal)), fig('مصاريف متبقية', _sum((l) => l.fees)), fig('فوائد حالية', _sum((l) => l.interest))]),
          ),
        ),
        FormSection(child: MallyTextField(label: context.t('عدد الأقساط الجديدة'), controller: _count, ltr: true, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 3, error: err('count'))),
        FormSection(child: DateChoice(label: context.t('موعد أول قسط جديد'), value: _firstDue, error: err('firstDueDate'), onChanged: (d) => setState(() => _firstDue = d))),
        FormSection(
          child: ChoiceGroup(label: context.t('شروط البنك'), error: err('method'), children: [
            for (final (v, l) in const [('interest_free', 'بدون فوائد'), ('fixed_charge', 'تكلفة تمويل ثابتة'), ('flat_rate', 'نسبة ثابتة'), ('reducing_balance', 'متناقصة')])
              ChoicePill(label: context.t(l), selected: _method == v, onTap: () => setState(() => _method = v)),
          ]),
        ),
        if (_method == 'fixed_charge') FormSection(child: MoneyField(label: context.t('إجمالي تكلفة التمويل'), controller: _charge, currency: c, error: err('financeCharge'))),
        if (_method == 'flat_rate' || _method == 'reducing_balance') ...[
          FormSection(child: MallyTextField(label: context.t('نسبة الفائدة %'), controller: _rate, ltr: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), inputFormatters: const [AmountInputFormatter(decimals: 4, maxWhole: 3)], error: err('rate'))),
          FormSection(
            top: 10,
            child: Segmented<String>(options: [('monthly', context.t('شهرية')), ('annual_nominal', context.t('سنوية'))], value: _rateBasis, onChanged: (v) => setState(() => _rateBasis = v)),
          ),
        ],
        FormSection(child: MallyTextField(label: context.t('سبب التعديل (للسجل)'), controller: _reason, maxLength: 300, error: err('reason'))),
      ],
    );
  }
}

// ---------------------------------------------------------------- pay installments

class _PayPlanForm extends StatefulWidget {
  const _PayPlanForm({required this.plan});

  final InstallmentPlan plan;

  @override
  State<_PayPlanForm> createState() => _PayPlanFormState();
}

class _PayPlanFormState extends State<_PayPlanForm> with _Saving {
  final _requestId = ApiClient.requestId();
  final _amount = TextEditingController();
  late final List<PlanLine> _open = [for (final l in widget.plan.lines) if (!l.superseded && l.remaining.isPositive) l];
  late final Set<int> _chosen = {?_open.firstOrNull?.id};
  bool _byAmount = false;
  DateTime _date = _today();
  int? _walletId;
  List<Wallet>? _wallets;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final list = await _payingWallets(context, widget.plan.currency);
      if (!mounted) return;
      setState(() {
        _wallets = list;
        _walletId = list.firstOrNull?.id;
      });
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Money get _selected => _open.where((l) => _chosen.contains(l.id)).fold(Money.zero, (a, l) => a + l.remaining);

  void _save() {
    final found = <String, String>{
      if (_byAmount) 'amount': ?amountError(_amount.text),
      if (!_byAmount && _chosen.isEmpty) 'lineIds': 'اختر قسطاً واحداً على الأقل',
      if (_walletId == null) 'fromWalletId': 'اختر المحفظة التي تسدد منها',
    };
    if (found.isNotEmpty) return refuse(found);
    saving(
      () => Repos.of(context).installments.pay(widget.plan.id, fromWalletId: _walletId!, date: _date, lineIds: _byAmount ? const [] : [for (final l in _open) if (_chosen.contains(l.id)) l.id], amount: _byAmount ? _amount.text.trim() : null, requestId: _requestId),
      'تم تسجيل السداد',
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = widget.plan.currency;
    return FormPage(
      title: context.t('سداد أقساط'),
      saveLabel: _byAmount || !_selected.isPositive ? context.t('تأكيد السداد') : context.t('تأكيد السداد {0}', [_selected.formatAbs()]),
      phase: phase,
      formError: formError == null ? null : context.t(formError!),
      onSave: _wallets == null ? null : _save,
      children: [
        Text(context.t('سداد للبطاقة من محفظتك (ليس مصروفاً جديداً). مثل أي سداد للبطاقة، يُخصم من الأقدم استحقاقاً عليها أولاً.'), style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textMuted)),
        FormSection(
          top: 12,
          label: context.t('ما الذي تسدده'),
          child: Segmented<bool>(options: [(false, context.t('أقساط محددة')), (true, context.t('مبلغ (سداد جزئي)'))], value: _byAmount, onChanged: (v) => setState(() => _byAmount = v)),
        ),
        if (_byAmount)
          FormSection(child: MoneyField(label: context.t('المبلغ'), controller: _amount, currency: c, large: true, error: err('amount')))
        else
          FormSection(
            label: context.t('الأقساط غير المدفوعة'),
            child: GlassSurface(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _open.isEmpty
                  ? Padding(padding: const EdgeInsets.all(14), child: Text(context.t('كل الأقساط مدفوعة.'), style: TextStyle(color: p.textMuted)))
                  : Column(children: [
                      for (final l in _open)
                        CheckboxListTile(
                          value: _chosen.contains(l.id),
                          onChanged: (v) => setState(() => v == true ? _chosen.add(l.id) : _chosen.remove(l.id)),
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(lineTitle(context, l, widget.plan.count), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.text)),
                          subtitle: Text('${context.t('مستحق')} ${context.shortDate(l.dueDate)}', style: TextStyle(fontSize: 12, color: p.textMuted)),
                          secondary: MoneyText(l.remaining, currency: c, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.textStrong)),
                        ),
                    ]),
            ),
          ),
        if (err('lineIds') != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(err('lineIds')!, style: TextStyle(fontSize: 12, color: p.expense))),
        FormSection(child: DateChoice(label: context.t('تاريخ السداد'), value: _date, lastDate: DateTime.now(), error: err('date'), onChanged: (d) => setState(() => _date = d))),
        if (_wallets != null)
          FormSection(
            child: ChoiceGroup(label: context.t('من محفظة'), error: err('fromWalletId'), children: [
              for (final w in _wallets!) ChoicePill(label: w.name, dot: Color(w.color), selected: _walletId == w.id, onTap: () => setState(() => _walletId = w.id)),
            ]),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- undo the down payment

class _UndoDownPaymentForm extends StatefulWidget {
  const _UndoDownPaymentForm({required this.plan});

  final InstallmentPlan plan;

  @override
  State<_UndoDownPaymentForm> createState() => _UndoDownPaymentFormState();
}

class _UndoDownPaymentFormState extends State<_UndoDownPaymentForm> with _Saving {
  final _reason = TextEditingController();
  Json? _preview;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final v = await Repos.of(context).installments.downPaymentUndoPreview(widget.plan.id);
        if (mounted) setState(() => _preview = v);
      } on WriteFailure catch (e) {
        if (mounted) setState(() => _loadError = e.message);
      }
    });
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    if (_reason.text.trim().isEmpty) return refuse({'reason': 'هذا الحقل مطلوب'});
    saving(() => Repos.of(context).installments.undoDownPayment(widget.plan.id, _reason.text), 'تم التراجع عن تسجيل المقدم');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = widget.plan.currency;
    final v = _preview;
    final canUndo = v?['canUndo'] == true;
    final blockers = [for (final b in (v?['blockers'] as List? ?? const [])) '$b'];
    final reversals = [for (final r in (v?['reversals'] as List? ?? const [])) r as Json];
    Money? m(String k) => v == null || v[k] == null ? null : Money.parse('${v[k]}');
    Widget row(String label, Widget value) => Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [Text(context.t(label), style: TextStyle(fontSize: 13.5, color: p.textMuted)), const Spacer(), DefaultTextStyle.merge(style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.text), child: value)]));
    Widget money(Money? x) => x == null ? const Text('—') : MoneyText(x, currency: c);
    return FormPage(
      title: context.t('التراجع عن تسجيل المقدم'),
      saveLabel: context.t('تأكيد التراجع'),
      danger: true,
      phase: phase,
      formError: formError == null ? null : context.t(formError!),
      onSave: canUndo ? _save : null,
      children: [
        Text(context.t('يعود مبلغ المقدم إلى المبلغ الممول وتحمله الأقساط التي لم تُفوتر بعد بنفس شروط الخطة. مبلغ الشراء والأقساط المفوترة والمدفوعة لا تتغير.'), style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textMuted)),
        FormSection(
          top: 12,
          child: GlassSurface(
            padding: const EdgeInsets.all(14),
            child: v == null
                ? (_loadError == null ? const Shimmer(child: SkeletonBox(height: 110)) : Text(context.t(_loadError!), style: TextStyle(color: p.expense)))
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    row('المقدم', money(m('downPayment'))),
                    row('الأقساط التي تحمله', Text('${v['openInstallments'] ?? 0}')),
                    row('القسط قبل', money(m('regularBefore'))),
                    row('القسط بعد', money(m('regularAfter'))),
                    for (final r in reversals)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${context.t('يُتراجع عن سداد المقدم {0} بتاريخ {1}', [Money.parse('${r['amount']}').formatAbs(), context.shortDate(DateTime.parse('${r['date']}'))])} — ${r['method'] == 'external' ? context.t('بدون محفظة — لا تتأثر أي محفظة') : context.t('يعود إلى {0}', ['${r['fromWalletName'] ?? context.t('المحفظة')}'])}',
                          style: TextStyle(fontSize: 12.5, height: 1.5, color: p.text),
                        ),
                      ),
                  ]),
          ),
        ),
        if (blockers.isNotEmpty) FormSection(child: FormAlert(message: '${context.t('لا يمكن التراجع الآن — لم يتغير شيء')}\n${blockers.map(context.t).join('\n')}')),
        if (canUndo) FormSection(child: MallyTextField(label: context.t('السبب'), controller: _reason, maxLength: 300, error: err('reason'))),
      ],
    );
  }
}
