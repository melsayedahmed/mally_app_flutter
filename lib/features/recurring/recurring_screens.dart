import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/recurring/recurring_repository.dart';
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
import '../../ui/widgets/surfaces.dart';

const _statusLabels = {'active': 'نشطة', 'paused': 'متوقفة مؤقتاً', 'ended': 'منتهية'};
const _occurrenceLabels = {'created': 'سُجّلت', 'pending': 'بانتظار التأكيد', 'skipped': 'تم تخطيها', 'failed': 'فشلت'};
const _units = {
  'daily': ['يوم', 'يومين', 'أيام', 'يوماً'],
  'weekly': ['أسبوع', 'أسبوعين', 'أسابيع', 'أسبوعاً'],
  'monthly': ['شهر', 'شهرين', 'أشهر', 'شهراً'],
  'quarterly': ['ربع سنة', 'ربعي سنة', 'أرباع سنة', 'ربع سنة'],
  'yearly': ['سنة', 'سنتين', 'سنوات', 'سنة'],
};

/// «كل شهر» · «كل أسبوعين» · «كل 3 أشهر» (the web's frequencyLabel).
String recurrenceLabel(BuildContext context, String frequency, int interval) {
  final u = _units[frequency] ?? _units['monthly']!;
  if (interval == 1) return context.t('كل {0}', [context.t(u[0])]);
  if (interval == 2) return context.t('كل {0}', [context.t(u[1])]);
  return context.t('كل {0} {1}', [interval, context.t(interval <= 10 ? u[2] : u[3])]);
}

IconData _kindIcon(String kind) => switch (kind) {
      'income' => LucideIcons.trendingUp,
      'transfer' => LucideIcons.arrowLeftRight,
      _ => LucideIcons.receipt,
    };

Future<void> openRecurring(BuildContext context, int id) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RecurringDetailScreen(id: id)));

/// «المعاملات المتكررة» (web RecurringTransactionsPage on a phone): every
/// schedule with its next date; what waits to be confirmed comes first.
class RecurringScreen extends StatefulWidget {
  const RecurringScreen({super.key});

  @override
  State<RecurringScreen> createState() => _RecurringScreenState();
}

class _RecurringScreenState extends State<RecurringScreen> {
  List<Recurring>? _items;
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
      final list = await _repos.recurring.list();
      list.sort((a, b) => (b.pendingCount > 0 ? 1 : 0).compareTo(a.pendingCount > 0 ? 1 : 0));
      if (mounted) setState(() => _items = list);
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _add() async {
    final m = await Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const RecurringFormScreen()));
    if (m != null && mounted) showDone(context, context.t(m));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final items = _items;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        title: Text(context.t('المعاملات المتكررة'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
        actions: [IconButton(tooltip: context.t('إضافة معاملة متكررة'), onPressed: _add, icon: Icon(LucideIcons.plus, color: p.brandText))],
      ),
      body: AmbientBackground(
        child: RefreshIndicator(
          onRefresh: _load,
          color: p.brandText,
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 32 + MediaQuery.paddingOf(context).bottom),
            children: items == null
                ? [
                    if (_error != null)
                      GlassSurface(child: StateMessage(icon: LucideIcons.cloudOff, tone: StateTone.error, title: context.t('تعذر تحميل البيانات'), description: context.t(_error!), actionLabel: context.t('إعادة المحاولة'), onAction: _load))
                    else
                      const Shimmer(child: Column(children: [SkeletonBox(height: 84, radius: 18), SizedBox(height: 10), SkeletonBox(height: 84, radius: 18)])),
                  ]
                : items.isEmpty
                    ? [GlassSurface(child: StateMessage(icon: LucideIcons.repeat, tone: StateTone.brand, title: context.t('لا توجد معاملات متكررة'), description: context.t('سجّل الاشتراكات والفواتير والمرتب مرة واحدة، وتُسجّل في مواعيدها.'), actionLabel: context.t('إضافة معاملة متكررة'), onAction: _add))]
                    : [
                        for (final r in items)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Pressable(
                              onTap: () => openRecurring(context, r.id),
                              scale: 0.985,
                              child: GlassSurface(
                                padding: const EdgeInsets.all(14),
                                child: Row(children: [
                                  IconTile(icon: _kindIcon(r.kind), background: r.kind == 'income' ? p.incomeSoft : (r.kind == 'expense' ? p.expenseSoft : p.neutralSoft), foreground: r.kind == 'income' ? p.income : (r.kind == 'expense' ? p.expense : p.textMuted)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: r.status == 'active' ? p.textStrong : p.textMuted)),
                                      Text(
                                        [recurrenceLabel(context, r.frequency, r.interval), if (r.status != 'active') context.t(_statusLabels[r.status] ?? r.status) else if (r.nextDate != null) '${context.t('التالي')} ${context.shortDate(r.nextDate!)}'].join(' · '),
                                        style: TextStyle(fontSize: 12, color: p.textMuted),
                                      ),
                                      if (r.pendingCount > 0) Padding(padding: const EdgeInsets.only(top: 6), child: DotBadge(label: context.t('{0} بانتظار التأكيد', [r.pendingCount]), background: p.warningSoft, foreground: p.warning)),
                                      if (r.lastError != null) Padding(padding: const EdgeInsets.only(top: 6), child: DotBadge(label: context.t('آخر محاولة فشلت'), background: p.expenseSoft, foreground: p.expense)),
                                    ]),
                                  ),
                                  MoneyText(r.amount, currency: r.currency, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong)),
                                ]),
                              ),
                            ),
                          ),
                      ],
          ),
        ),
      ),
    );
  }
}

/// One schedule: what it records and when next, the coming dates, the history
/// (a waiting or failed one can be recorded now or skipped), and
/// pause / resume / end / skip the next one / edit / delete.
class RecurringDetailScreen extends StatefulWidget {
  const RecurringDetailScreen({super.key, required this.id});

  final int id;

  @override
  State<RecurringDetailScreen> createState() => _RecurringDetailScreenState();
}

class _RecurringDetailScreenState extends State<RecurringDetailScreen> {
  Recurring? _r;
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
      final r = await _repos.recurring.get(widget.id);
      if (mounted) setState(() => _r = r);
    } on WriteFailure catch (e) {
      if (mounted) setState(() => _error = e.code == 'NOT_FOUND' ? 'السجل غير موجود — ربما حُذف' : e.message);
    }
  }

  Future<void> _run(Future<void> Function() call, String done) async {
    try {
      await call();
      _repos.changed();
      if (mounted) showDone(context, context.t(done));
    } on WriteFailure catch (e) {
      if (mounted) showProblem(context, context.t(e.message));
    }
  }

  Future<void> _menu(String v) async {
    final r = _r!;
    switch (v) {
      case 'edit':
        final m = await Navigator.of(context).push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => RecurringFormScreen(recurring: r)));
        if (m != null && mounted) showDone(context, context.t(m));
      case 'pause' || 'resume':
        await _run(() => _repos.recurring.setStatus(r.id, v), v == 'pause' ? 'تم الإيقاف المؤقت' : 'تم الاستئناف');
      case 'end':
        if (await confirmAction(context, title: context.t('إنهاء المعاملة المتكررة'), message: context.t('لن تُسجّل مرات جديدة، ويبقى ما سُجّل.'), confirmLabel: context.t('إنهاء'))) {
          await _run(() => _repos.recurring.setStatus(r.id, 'end'), 'تم الإنهاء');
        }
      case 'skip':
        await _run(() => _repos.recurring.skipNext(r.id), 'تم تخطي المرة القادمة');
      case 'delete':
        if (!await confirmAction(context, title: context.t('حذف المعاملة المتكررة'), message: context.t('يُحذف الجدول؛ العمليات التي سُجّلت منه تبقى كما هي.'), confirmLabel: context.t('حذف'))) return;
        try {
          await _repos.recurring.delete(r.id);
          _repos.changed();
          if (!mounted) return;
          Navigator.of(context).pop();
          showDone(context, context.t('تم الحذف'));
        } on WriteFailure catch (e) {
          if (mounted) showProblem(context, context.t(e.message));
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = _r;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        title: Text(r?.name ?? context.t('معاملة متكررة'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.textStrong)),
        actions: [
          if (r != null)
            PopupMenuButton<String>(
              tooltip: context.t('خيارات'),
              icon: Icon(LucideIcons.ellipsisVertical, color: p.text),
              onSelected: _menu,
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(context.t('تعديل'))),
                if (r.status == 'active') PopupMenuItem(value: 'skip', child: Text(context.t('تخطي المرة القادمة'))),
                if (r.status == 'active') PopupMenuItem(value: 'pause', child: Text(context.t('إيقاف مؤقت'))),
                if (r.status == 'paused') PopupMenuItem(value: 'resume', child: Text(context.t('استئناف'))),
                if (r.status != 'ended') PopupMenuItem(value: 'end', child: Text(context.t('إنهاء'))),
                PopupMenuItem(value: 'delete', child: Text(context.t('حذف'), style: TextStyle(color: p.expense))),
              ],
            ),
        ],
      ),
      body: AmbientBackground(
        child: r == null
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
                          Expanded(child: Text('${context.t(MovementKind.values.firstWhere((k) => k.api == r.kind, orElse: () => MovementKind.unknown).label)} · ${recurrenceLabel(context, r.frequency, r.interval)}', style: TextStyle(fontSize: 13, color: p.textMuted))),
                          DotBadge(label: context.t(_statusLabels[r.status] ?? r.status), background: r.status == 'active' ? p.incomeSoft : p.neutralSoft, foreground: r.status == 'active' ? p.income : p.textMuted),
                        ]),
                        FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: MoneyText(r.amount, currency: r.currency, style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: p.textStrong))),
                        const SizedBox(height: 6),
                        Text(
                          [
                            r.kind == 'transfer' ? '${r.walletName} ← ${r.toWalletName ?? ''}' : r.walletName,
                            ?(r.categoryName ?? r.incomeSourceName),
                            context.t(r.autoCreate ? 'تُسجّل تلقائياً' : 'تنتظر تأكيدك'),
                          ].join(' · '),
                          style: TextStyle(fontSize: 12.5, color: p.textMuted),
                        ),
                        if (r.lastError != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t(r.lastError!), style: TextStyle(fontSize: 12.5, color: p.expense))),
                      ]),
                    ),
                    if (r.upcoming.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Text(context.t('المواعيد القادمة'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, children: [for (final d in r.upcoming) DotBadge(label: context.longDate(d), background: p.neutralSoft, foreground: p.text, height: 30, fontSize: 12.5)]),
                    ],
                    const SizedBox(height: 18),
                    Text(context.t('السجل'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.textStrong)),
                    const SizedBox(height: 8),
                    if (r.occurrences.isEmpty)
                      GlassSurface(child: StateMessage(icon: LucideIcons.history, title: context.t('لم تُسجّل أي مرة بعد')))
                    else
                      GlassSurface(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(children: [
                          for (final o in r.occurrences)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              child: Row(children: [
                                Icon(
                                  switch (o.status) { 'created' => LucideIcons.circleCheck, 'pending' => LucideIcons.clock, 'failed' => LucideIcons.circleX, _ => LucideIcons.circleMinus },
                                  size: 18,
                                  color: switch (o.status) { 'created' => p.income, 'pending' => p.warning, 'failed' => p.expense, _ => p.textFaint },
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(context.longDate(o.date), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
                                    Text(o.error == null ? context.t(_occurrenceLabels[o.status] ?? o.status) : context.t(o.error!), style: TextStyle(fontSize: 12, color: o.status == 'failed' ? p.expense : p.textMuted)),
                                  ]),
                                ),
                                if (o.status == 'pending' || o.status == 'failed') ...[
                                  TextButton(onPressed: () => _run(() => _repos.recurring.skip(o.id), 'تم التخطي'), child: Text(context.t('تخطي'))),
                                  FilledButton(style: FilledButton.styleFrom(backgroundColor: MallyColors.brand600), onPressed: () => _run(() => _repos.recurring.confirm(o.id), 'تم التسجيل'), child: Text(context.t('سجّل'))),
                                ],
                              ]),
                            ),
                        ]),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// A schedule (web RecurringForm): what to record, from/to which wallet, how
/// often, from when, until when (a date or a number of times), and whether it
/// is recorded automatically or waits for you to confirm it.
class RecurringFormScreen extends StatefulWidget {
  const RecurringFormScreen({super.key, this.recurring, this.prefill});

  final Recurring? recurring;

  /// A new schedule filled in from a detected pattern (P5 «اقتراحات التكرار»): nothing is saved until you save it.
  final RecurringDraft? prefill;

  @override
  State<RecurringFormScreen> createState() => _RecurringFormScreenState();
}

class _RecurringFormScreenState extends State<RecurringFormScreen> {
  late final Recurring? _r = widget.recurring;
  late final RecurringDraft? _p = _r == null ? widget.prefill : null;
  late String _kind = _r?.kind ?? _p?.kind ?? 'expense';
  late final _name = TextEditingController(text: _r?.name ?? _p?.name ?? '');
  late final _amount = TextEditingController(text: _r?.amount.formatAbs().replaceAll(',', '') ?? _p?.amount ?? '');
  late final _notes = TextEditingController(text: _r?.notes ?? '');
  late final _interval = TextEditingController(text: '${_r?.interval ?? _p?.interval ?? 1}');
  late final _count = TextEditingController(text: '${_r?.maxOccurrences ?? ''}');
  late String _frequency = _r?.frequency ?? _p?.frequency ?? 'monthly';
  late DateTime _start = _r?.startDate ?? _p?.startDate ?? DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  late String _end = _r?.endDate != null ? 'date' : (_r?.maxOccurrences != null ? 'count' : 'never');
  late DateTime _endDate = _r?.endDate ?? DateTime(_start.year + 1, _start.month, _start.day);
  late bool _auto = _r?.autoCreate ?? true;
  late int? _walletId = _r?.walletId ?? _p?.walletId;
  late int? _toWalletId = _r?.toWalletId;
  late int? _refId = _r?.categoryId ?? _r?.incomeSourceId ?? _p?.refId;
  List<Wallet>? _wallets;
  FilterOptions? _options;
  Map<String, String> _errors = const {};
  String? _formError;
  ButtonPhase _phase = ButtonPhase.idle;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final repos = Repos.of(context);
      final results = await Future.wait<Object>([repos.wallets.list(), repos.transactions.fetchFilterOptions()]);
      if (!mounted) return;
      setState(() {
        _wallets = [for (final w in results[0] as List<Wallet>) if (w.isActive && !w.isCreditCard) w];
        _options = results[1] as FilterOptions;
        _walletId ??= _wallets!.firstOrNull?.id;
      });
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _amount, _notes, _interval, _count]) {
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
    final interval = int.tryParse(_interval.text.trim());
    final errors = <String, String>{
      if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب',
      'amount': ?amountError(_amount.text),
      if (_walletId == null) 'walletId': 'اختر المحفظة',
      if (_kind == 'transfer' && (_toWalletId == null || _toWalletId == _walletId)) 'toWalletId': 'لا يمكن التحويل إلى نفس المحفظة',
      if (_kind != 'transfer' && _refId == null) (_kind == 'income' ? 'incomeSourceId' : 'categoryId'): _kind == 'income' ? 'اختر مصدر الدخل' : 'اختر التصنيف',
      if (interval == null || interval < 1 || interval > 12) 'interval': 'أدخل رقماً من 1 إلى 12',
      if (_end == 'count' && (int.tryParse(_count.text.trim()) ?? 0) < 1) 'maxOccurrences': 'أقل قيمة 1',
      if (_end == 'date' && _endDate.isBefore(_start)) 'endDate': 'تاريخ الانتهاء يجب أن يكون بعد تاريخ البداية',
    };
    if (errors.isNotEmpty) {
      HapticFeedback.mediumImpact();
      return setState(() => _errors = errors);
    }
    setState(() => _phase = ButtonPhase.loading);
    final draft = RecurringDraft(
      kind: _kind,
      name: _name.text,
      amount: _amount.text.trim(),
      walletId: _walletId!,
      toWalletId: _toWalletId,
      refId: _refId,
      frequency: _frequency,
      interval: interval!,
      startDate: _start,
      endDate: _end == 'date' ? _endDate : null,
      maxOccurrences: _end == 'count' ? int.tryParse(_count.text.trim()) : null,
      autoCreate: _auto,
      notes: _notes.text,
    );
    final repos = Repos.of(context);
    try {
      final existing = _r;
      if (existing == null) {
        await repos.recurring.create(draft);
      } else {
        await repos.recurring.update(existing.id, draft);
      }
      repos.changed();
      if (!mounted) return;
      setState(() => _phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted) Navigator.of(context).pop(_r == null ? 'تمت إضافة المعاملة المتكررة' : 'تم حفظ التعديلات');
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
    final wallets = _wallets;
    final refs = _kind == 'income' ? _options?.incomeSources : _options?.categories;
    return FormPage(
      title: context.t(_r == null ? 'إضافة معاملة متكررة' : 'تعديل المعاملة المتكررة'),
      saveLabel: context.t(_r == null ? 'حفظ' : 'حفظ التعديلات'),
      phase: _phase,
      dirty: _dirty,
      formError: _formError == null ? null : context.t(_formError!),
      onSave: wallets == null ? null : _save,
      header: _r != null
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Segmented<String>(options: [('expense', context.t('مصروف')), ('income', context.t('دخل')), ('transfer', context.t('تحويل'))], value: _kind, onChanged: (k) {
                setState(() {
                  _kind = k;
                  _refId = null;
                });
                _touch();
              }),
            ),
      children: [
        MallyTextField(label: context.t('الاسم'), controller: _name, maxLength: 100, hint: context.t('مثل: اشتراك الإنترنت'), error: _err('name'), onChanged: (_) => _touch()),
        FormSection(child: MoneyField(label: context.t('المبلغ'), controller: _amount, large: true, error: _err('amount'), onChanged: (_) => _touch())),
        if (refs != null && _kind != 'transfer')
          FormSection(
            child: ChoiceGroup(label: context.t(_kind == 'income' ? 'مصدر الدخل' : 'التصنيف'), error: _err(_kind == 'income' ? 'incomeSourceId' : 'categoryId'), children: [
              for (final r in refs) ChoicePill(label: r.name, dot: r.color == null ? null : Color(r.color!), selected: _refId == r.id, onTap: () {
                setState(() => _refId = r.id);
                _touch();
              }),
            ]),
          ),
        if (wallets != null) ...[
          FormSection(
            child: ChoiceGroup(label: context.t(_kind == 'transfer' ? 'من محفظة' : 'المحفظة'), error: _err('walletId'), children: [
              for (final w in wallets) ChoicePill(label: w.name, dot: Color(w.color), selected: _walletId == w.id, onTap: () => setState(() => _walletId = w.id)),
            ]),
          ),
          if (_kind == 'transfer')
            FormSection(
              child: ChoiceGroup(label: context.t('إلى محفظة'), error: _err('toWalletId'), children: [
                for (final w in wallets)
                  if (w.id != _walletId) ChoicePill(label: w.name, dot: Color(w.color), selected: _toWalletId == w.id, onTap: () => setState(() => _toWalletId = w.id)),
              ]),
            ),
        ],
        FormSection(
          child: ChoiceGroup(label: context.t('التكرار'), children: [
            for (final (v, l) in const [('daily', 'يومي'), ('weekly', 'أسبوعي'), ('monthly', 'شهري'), ('quarterly', 'ربع سنوي'), ('yearly', 'سنوي')]) ChoicePill(label: context.t(l), selected: _frequency == v, onTap: () {
              setState(() => _frequency = v);
              _touch();
            }),
          ]),
        ),
        FormSection(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 110, child: MallyTextField(label: context.t('كل'), controller: _interval, ltr: true, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 2, error: _err('interval'), onChanged: (_) => _touch())),
            const SizedBox(width: 12),
            Expanded(child: Padding(padding: const EdgeInsets.only(top: 34), child: Text(recurrenceLabel(context, _frequency, int.tryParse(_interval.text.trim()) ?? 1), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.palette.brandText)))),
          ]),
        ),
        FormSection(child: DateChoice(label: context.t('تاريخ البداية'), value: _start, error: _err('startDate'), onChanged: (d) {
          setState(() => _start = d);
          _touch();
        })),
        FormSection(
          child: ChoiceGroup(label: context.t('ينتهي'), children: [
            ChoicePill(label: context.t('لا ينتهي'), selected: _end == 'never', onTap: () => setState(() => _end = 'never')),
            ChoicePill(label: context.t('في تاريخ'), selected: _end == 'date', onTap: () => setState(() => _end = 'date')),
            ChoicePill(label: context.t('بعد عدد مرات'), selected: _end == 'count', onTap: () => setState(() => _end = 'count')),
          ]),
        ),
        if (_end == 'date') FormSection(top: 10, child: DateChoice(label: context.t('تاريخ الانتهاء'), value: _endDate, firstDate: _start, error: _err('endDate'), onChanged: (d) => setState(() => _endDate = d))),
        if (_end == 'count') FormSection(top: 10, child: MallyTextField(label: context.t('عدد المرات'), controller: _count, ltr: true, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 4, error: _err('maxOccurrences'))),
        FormSection(
          child: GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: ToggleRow(icon: LucideIcons.zap, title: context.t('تسجيل تلقائي'), subtitle: context.t(_auto ? 'تُسجّل العملية في موعدها دون تدخل' : 'تظهر في موعدها لتؤكدها أو تتخطاها'), value: _auto, onChanged: (v) => setState(() => _auto = v)),
          ),
        ),
        FormSection(child: MallyTextField(label: context.t('ملاحظات (اختياري)'), controller: _notes, maxLines: 2)),
      ],
    );
  }
}
