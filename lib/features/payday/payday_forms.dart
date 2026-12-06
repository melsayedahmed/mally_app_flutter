import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/mally_app.dart';
import '../../core/i18n/strings.dart';
import '../../core/money/money.dart';
import '../../core/theme/palette.dart';
import '../../data/salary/salary_repository.dart';
import '../../data/settlements/settlements_repository.dart';
import '../../data/transactions/transaction_models.dart';
import '../../data/wallets/wallets_repository.dart';
import '../../ui/widgets/choices.dart';
import '../../ui/widgets/form_controls.dart';
import '../../ui/widgets/form_page.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/money_field.dart';
import '../../ui/widgets/money_text.dart';
import '../planning/budget_screen.dart' show plainAmount;
import '../planning/common.dart';

DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

/// Today, or the expected date when it is still ahead (web defaultDate).
DateTime _defaultDate(DateTime expected) => expected.isAfter(_today()) ? expected : _today();

/// The wallets money can move in (active, not credit cards), and the master data, loaded once per form.
class _Refs {
  const _Refs(this.wallets, this.options);

  final List<Wallet> wallets;
  final FilterOptions options;

  static Future<_Refs> load(BuildContext context) async {
    final repos = Repos.of(context);
    final r = await Future.wait<Object>([repos.wallets.list(), repos.transactions.fetchFilterOptions()]);
    return _Refs([for (final w in r[0] as List<Wallet>) if (w.isActive && !w.isCreditCard) w], r[1] as FilterOptions);
  }
}

/// The state every form here shares: errors, the save button's phase, leaving with unsaved changes.
mixin _FormState<T extends StatefulWidget> on State<T> {
  Map<String, String> errors = const {};
  String? formError;
  ButtonPhase phase = ButtonPhase.idle;
  bool dirty = false;

  void touch() => setState(() {
        dirty = true;
        errors = const {};
        formError = null;
      });

  String? err(String k) => errors[k] == null ? null : context.t(errors[k]!);

  bool invalid(Map<String, String> found) {
    if (found.isEmpty) return false;
    HapticFeedback.mediumImpact();
    setState(() => errors = found);
    return true;
  }

  /// Saves through [call]; on success refreshes every screen and closes with [done] (already translated).
  Future<void> submit(Future<void> Function() call, String done, {bool Function(WriteFailure e)? onFailure}) async {
    if (phase != ButtonPhase.idle) return;
    setState(() => phase = ButtonPhase.loading);
    final repos = Repos.of(context);
    try {
      await call();
      repos.changed();
      if (!mounted) return;
      setState(() => phase = ButtonPhase.success);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (mounted) Navigator.of(context).pop(done);
    } on WriteFailure catch (e) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      final handled = onFailure?.call(e) ?? false;
      setState(() {
        phase = ButtonPhase.idle;
        errors = e.fields;
        formError = handled || e.fields.isNotEmpty ? null : e.message;
      });
    }
  }
}

/// A date that may be left empty (an end date, a deadline): the date, or «بدون».
class OptionalDateChoice extends StatelessWidget {
  const OptionalDateChoice({super.key, required this.label, required this.value, required this.onChanged, this.firstDate, this.error});

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime? firstDate;
  final String? error;

  @override
  Widget build(BuildContext context) => ChoiceGroup(label: label, error: error, children: [
        ChoicePill(label: context.t('بدون'), selected: value == null, onTap: () => onChanged(null)),
        ChoicePill(
          label: value == null ? context.t('اختر تاريخاً') : context.longDate(value!),
          icon: LucideIcons.calendarDays,
          selected: value != null,
          onTap: () async {
            final now = DateTime.now();
            final picked = await showDatePicker(context: context, initialDate: value ?? firstDate ?? now, firstDate: firstDate ?? DateTime(2000), lastDate: DateTime(now.year + 10, 12, 31));
            if (picked != null) onChanged(DateTime(picked.year, picked.month, picked.day));
          },
        ),
      ]);
}

/// Any date (the picker only): a schedule's first date, a payment's new date.
class PickDate extends StatelessWidget {
  const PickDate({super.key, required this.label, required this.value, required this.onChanged, this.error});

  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final String? error;

  @override
  Widget build(BuildContext context) => ChoiceGroup(label: label, error: error, children: [
        ChoicePill(
          label: '${context.weekday(value)} ${context.longDate(value)}',
          icon: LucideIcons.calendarDays,
          selected: true,
          onTap: () async {
            final now = DateTime.now();
            final picked = await showDatePicker(context: context, initialDate: value, firstDate: DateTime(2000), lastDate: DateTime(now.year + 10, 12, 31));
            if (picked != null) onChanged(DateTime(picked.year, picked.month, picked.day));
          },
        ),
      ]);
}

Widget _wallets(BuildContext context, {required String label, required List<Wallet> wallets, required int? selected, required ValueChanged<int?> onTap, String? error, int? exclude, bool allowNone = false, String noneLabel = ''}) =>
    ChoiceGroup(label: label, error: error, children: [
      if (allowNone) ChoicePill(label: noneLabel, selected: selected == null, onTap: () => onTap(null)),
      for (final w in wallets)
        if (w.id != exclude) ChoicePill(label: w.name, dot: Color(w.color), selected: selected == w.id, onTap: () => onTap(w.id)),
    ]);

// ---------------------------------------------------------------- schedule

/// The salary schedule (web ScheduleFormModal): how often, which days, how
/// much (per payment or from the income plan), weekends, where it arrives,
/// and how association installments enter the plan. A preview shows the next
/// dates as the server will compute them. Saving never changes a salary or a
/// transaction already recorded.
class ScheduleFormScreen extends StatefulWidget {
  const ScheduleFormScreen({super.key, required this.schedule});

  final SalarySchedule schedule;

  @override
  State<ScheduleFormScreen> createState() => _ScheduleFormScreenState();
}

const _slotCount = {'monthly': 1, 'semi_monthly': 2, 'weekly': 1, 'biweekly': 1, 'custom': 2};

class _ScheduleFormScreenState extends State<ScheduleFormScreen> with _FormState {
  late final SalarySchedule _s = widget.schedule;
  late String _frequency = _s.isDefault ? 'semi_monthly' : _s.frequency;
  late DateTime _anchor = _s.isDefault ? _today() : _s.anchorDate;
  late int _weekday = jsWeekday(_anchor);
  late final List<int?> _days = [for (final x in _s.slots) x.day];
  late final List<TextEditingController> _amounts = [for (final x in _s.slots) TextEditingController(text: x.amount == null ? '' : plainAmount(x.amount!))];
  late String _amountSource = _s.isDefault ? 'per_payment' : _s.amountSource;
  late String _weekendRule = _s.weekendRule;
  late final Set<int> _weekendDays = {..._s.weekendDays};
  late String _association = _s.associationTiming;
  late int? _incomeSourceId = _s.incomeSourceId;
  late int? _walletId = _s.walletId;
  _Refs? _refs;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final refs = await _Refs.load(context);
      if (mounted) setState(() => _refs = refs);
    });
  }

  @override
  void dispose() {
    for (final c in _amounts) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _monthDays => isMonthDayFrequency(_frequency);

  /// Weekly: the first chosen weekday on or after the date picked.
  DateTime get _effectiveAnchor => _frequency == 'weekly' ? DateTime(_anchor.year, _anchor.month, _anchor.day + (_weekday - jsWeekday(_anchor) + 7) % 7) : _anchor;

  void _setFrequency(String f) {
    final n = _slotCount[f]!;
    while (_days.length > n) {
      _days.removeLast();
      _amounts.removeLast().dispose();
    }
    while (_days.length < n) {
      _days.add(null);
      _amounts.add(TextEditingController(text: _amounts.firstOrNull?.text ?? ''));
    }
    _frequency = f;
    touch();
  }

  Map<String, String> _validate() {
    final e = <String, String>{};
    final perPayment = _amountSource == 'per_payment';
    if (_monthDays) {
      for (var i = 0; i < _days.length; i++) {
        if (_days[i] == null) e['slots.$i.day'] = 'اختر يوماً';
      }
      final days = [for (final d in _days) ?d];
      if (days.toSet().length != days.length) {
        e['slots'] = 'لا يمكن تكرار نفس اليوم';
      } else if (days.where((d) => d > 28).length > 1) {
        e['slots'] = 'يوم واحد فقط يمكن أن يكون بعد يوم 28 (حتى لا يتطابق موعدان في الشهور القصيرة)';
      }
    }
    if (perPayment) {
      for (var i = 0; i < _amounts.length; i++) {
        final a = amountError(_amounts[i].text);
        if (a != null) e['slots.$i.amount'] = _amounts[i].text.trim().isEmpty ? 'أدخل المبلغ المتوقع' : a;
      }
    }
    if (_weekendDays.length >= 7) e['weekendDays'] = 'لا يمكن أن تكون كل الأيام عطلة';
    return e;
  }

  Future<void> _save() async {
    if (invalid(_validate())) return;
    final repos = Repos.of(context);
    final draft = SalaryScheduleDraft(
      frequency: _frequency,
      anchorDate: _effectiveAnchor,
      slots: [for (var i = 0; i < _days.length; i++) (_days[i], _amountSource == 'per_payment' ? _amounts[i].text.trim() : null)],
      amountSource: _amountSource,
      weekendRule: _weekendRule,
      weekendDays: (_weekendDays.toList()..sort()),
      associationTiming: _association,
      incomeSourceId: _incomeSourceId,
      walletId: _walletId,
    );
    await submit(() => repos.salary.saveSchedule(draft), context.t('تم حفظ جدول المرتب'));
  }

  Widget _dayPicker(int i) => ChoiceGroup(
        label: _days.length > 1 ? context.t('اليوم {0}', [i + 1]) : context.t('يوم القبض'),
        error: err('slots.$i.day'),
        children: [
          ChoicePill(
            label: _days[i] == null ? context.t('اليوم…') : '${_days[i]}',
            icon: LucideIcons.calendarDays,
            selected: _days[i] != null,
            onTap: () async {
              final d = await showModalBottomSheet<int>(
                context: context,
                showDragHandle: true,
                builder: (sheet) => SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      for (var d = 1; d <= 31; d++)
                        SizedBox(width: 44, height: 44, child: OutlinedButton(style: OutlinedButton.styleFrom(padding: EdgeInsets.zero), onPressed: () => Navigator.of(sheet).pop(d), child: Text('$d'))),
                    ]),
                  ),
                ),
              );
              if (d != null) {
                setState(() => _days[i] = d);
                touch();
              }
            },
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final refs = _refs;
    final perPayment = _amountSource == 'per_payment';
    final valid = _validate().isEmpty;
    final today = _today();
    final anchor = _effectiveAnchor;
    final preview = valid
        ? [
            for (final d in scheduledPayments(frequency: _frequency, anchorDate: anchor, days: _days, from: today.isAfter(anchor) ? today : anchor, to: DateTime(today.year, today.month, today.day + 120)).take(4))
              adjustForWeekend(d, _weekendRule, _weekendDays.toList()),
          ]
        : const <DateTime>[];
    return FormPage(
      title: context.t('جدول المرتب'),
      saveLabel: context.t('حفظ الجدول'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: _save,
      children: [
        Text(context.t('متى يصلك المرتب وكم يصلك في كل مرة. تغيير الجدول لا يغيّر أي مرتب أو عملية سُجّلت من قبل.'), style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textMuted)),
        FormSection(
          label: context.t('كم مرة يصلك المرتب؟'),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final f in salaryFrequencies) ChoicePill(label: context.t(salaryFrequencyLabels[f]!), selected: _frequency == f, onTap: () => setState(() => _setFrequency(f))),
          ]),
        ),
        FormSection(
          label: context.t('مصدر المبلغ المتوقع'),
          child: Segmented<String>(
            options: [('per_payment', context.t('مبلغ محدد لكل قبض')), ('income_plan', context.t('من تخطيط الدخل'))],
            value: _amountSource,
            onChanged: (v) {
              setState(() => _amountSource = v);
              touch();
            },
          ),
        ),
        if (!perPayment) Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.t('يُقسم الدخل المتوقع لكل شهر (من صفحة تخطيط الدخل) بالتساوي على مرات القبض في ذلك الشهر.'), style: TextStyle(fontSize: 12, color: p.textMuted))),
        if (_frequency == 'semi_monthly')
          FormSection(
            label: context.t('اختيارات سريعة'),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final pair in const [(1, 16), (1, 15), (15, 30)])
                ChoicePill(
                  label: context.t('يوم {0}', ['${pair.$1} و ${pair.$2}']),
                  selected: _days.length == 2 && _days[0] == pair.$1 && _days[1] == pair.$2,
                  onTap: () {
                    setState(() {
                      _days[0] = pair.$1;
                      _days[1] = pair.$2;
                    });
                    touch();
                  },
                ),
            ]),
          ),
        if (_monthDays) ...[
          if (_frequency != 'semi_monthly') const SizedBox(height: 4),
          for (var i = 0; i < _days.length; i++)
            FormSection(
              top: 14,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: _dayPicker(i)),
                  if (_frequency == 'custom' && _days.length > 1)
                    IconButton(
                      tooltip: context.t('حذف الموعد {0}', [i + 1]),
                      onPressed: () {
                        setState(() {
                          _days.removeAt(i);
                          _amounts.removeAt(i).dispose();
                        });
                        touch();
                      },
                      icon: Icon(LucideIcons.trash2, color: p.expense, size: 19),
                    ),
                ]),
                if (perPayment) ...[const SizedBox(height: 10), MoneyField(label: context.t('المبلغ المتوقع'), controller: _amounts[i], error: err('slots.$i.amount'), onChanged: (_) => touch())],
              ]),
            ),
          if (_frequency == 'custom' && _days.length < 4)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _days.add(null);
                      _amounts.add(TextEditingController());
                    });
                    touch();
                  },
                  icon: const Icon(LucideIcons.plus, size: 16),
                  label: Text(context.t('إضافة موعد')),
                ),
              ),
            ),
          FormSection(child: PickDate(label: context.t('أول موعد قبض متوقع'), value: _anchor, error: err('anchorDate'), onChanged: (d) => setState(() => _anchor = d))),
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('لا يُتوقع أي مرتب قبل هذا التاريخ.'), style: TextStyle(fontSize: 12, color: p.textMuted))),
        ] else ...[
          if (_frequency == 'weekly')
            FormSection(
              label: context.t('يوم القبض'),
              child: Wrap(spacing: 8, runSpacing: 8, children: [for (var d = 0; d < 7; d++) ChoicePill(label: context.t(weekdayNames[d]), selected: _weekday == d, onTap: () => setState(() => _weekday = d))]),
            ),
          FormSection(child: PickDate(label: context.t(_frequency == 'weekly' ? 'بدءاً من' : 'أول موعد قبض متوقع'), value: _anchor, onChanged: (d) => setState(() => _anchor = d))),
          if (_frequency == 'biweekly') Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('كل أسبوعين يوم {0}', [context.weekday(_anchor)]), style: TextStyle(fontSize: 12, color: p.textMuted))),
          if (perPayment) FormSection(child: MoneyField(label: context.t('المبلغ المتوقع كل مرة'), controller: _amounts.first, error: err('slots.0.amount'), onChanged: (_) => touch())),
        ],
        if (err('slots') != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err('slots')!, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.expense))),
        if (preview.isNotEmpty)
          FormSection(
            child: GlassSurface(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t('المواعيد القادمة'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.textMuted)),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [for (final d in preview) ToneBadge(label: '${context.weekday(d)} ${context.longDate(d)}', tone: Tone.neutral)]),
              ]),
            ),
          ),
        FormSection(
          label: context.t('موعد القبض في العطلة'),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final r in const ['none', 'previous', 'next']) ChoicePill(label: context.t(salaryWeekendRuleLabels[r]!), selected: _weekendRule == r, onTap: () => setState(() => _weekendRule = r)),
          ]),
        ),
        if (_weekendRule != 'none')
          FormSection(
            label: context.t('أيام العطلة'),
            child: ChoiceGroup(label: '', error: err('weekendDays'), children: [
              for (var d = 0; d < 7; d++)
                ChoicePill(
                  label: context.t(weekdayNames[d]),
                  selected: _weekendDays.contains(d),
                  onTap: () => setState(() => _weekendDays.contains(d) ? _weekendDays.remove(d) : _weekendDays.add(d)),
                ),
            ]),
          ),
        if (refs != null) ...[
          FormSection(
            child: ChoiceGroup(label: context.t('مصدر الدخل'), children: [
              for (final s in refs.options.incomeSources) ChoicePill(label: s.name, dot: s.color == null ? null : Color(s.color!), selected: _incomeSourceId == s.id, onTap: () => setState(() => _incomeSourceId = _incomeSourceId == s.id ? null : s.id)),
            ]),
          ),
          FormSection(child: _wallets(context, label: context.t('المحفظة التي يصلها المرتب'), wallets: refs.wallets, selected: _walletId, onTap: (id) => setState(() => _walletId = id), allowNone: true, noneLabel: context.t('تُحدد عند الاستلام'))),
        ],
        FormSection(
          label: context.t('أقساط الجمعيات'),
          child: Column(children: [
            for (final a in const ['first_payment', 'due_date', 'none'])
              Padding(padding: const EdgeInsets.only(bottom: 8), child: SelectTile(icon: LucideIcons.users, title: context.t(salaryAssociationTimingLabels[a]!), selected: _association == a, multi: false, onTap: () => setState(() => _association = a))),
          ]),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- deductions

/// A deduction from the salary (web DeductionFormModal): linked to a
/// recurring transaction (it then follows it and is counted once) or its own
/// amount, timing and what paying it records.
class DeductionFormScreen extends StatefulWidget {
  const DeductionFormScreen({super.key, this.item, required this.recurring});

  final SalaryDeduction? item;
  final List<SalaryRecurring> recurring;

  @override
  State<DeductionFormScreen> createState() => _DeductionFormScreenState();
}

class _DeductionFormScreenState extends State<DeductionFormScreen> with _FormState {
  late final SalaryDeduction? _d = widget.item;
  late final _name = TextEditingController(text: _d?.name ?? '');
  late final _amount = TextEditingController(text: _d?.amount == null ? '' : plainAmount(_d!.amount!));
  late final _percent = TextEditingController(text: _d?.percent == null ? '' : Money.parse(_d!.percent!).value.toString());
  late final _notes = TextEditingController(text: _d?.notes ?? '');
  late int? _recurringId = _d?.recurringId;
  late String _kind = _d?.kind ?? 'fixed';
  late String _timing = _d?.timing ?? 'every_payment';
  late int? _day = _d?.dayOfMonth;
  late int _interval = _d?.intervalMonths ?? 1;
  late DateTime _start = _d?.startDate ?? _today();
  late DateTime? _end = _d?.endDate;
  late bool _active = _d?.active ?? true;
  late String _action = _d?.action ?? 'none';
  late int? _walletId = _d?.walletId;
  late int? _categoryId = _d?.categoryId;
  late int? _toWalletId = _d?.toWalletId;
  late int? _debtId = _d?.debtId;
  _Refs? _refs;
  List<Settlement>? _debts;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final repos = Repos.of(context);
      final refs = await _Refs.load(context);
      List<Settlement> debts;
      try {
        debts = (await repos.settlements.list(SettlementKind.debt, status: 'open')).items;
      } on WriteFailure {
        debts = const [];
      }
      if (mounted) {
        setState(() {
          _refs = refs;
          _debts = debts;
        });
      }
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _amount, _percent, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _linked => _recurringId != null;

  Future<void> _save() async {
    final e = <String, String>{
      if (_name.text.trim().isEmpty) 'name': 'هذا الحقل مطلوب',
      if (_end != null && _end!.isBefore(_start) && _timing != 'once') 'endDate': 'تاريخ الانتهاء يجب أن يكون بعد تاريخ البداية',
      if (!_linked) ...{
        if (_kind == 'fixed') 'amount': ?amountError(_amount.text),
        if (_kind == 'variable') 'amount': ?amountError(_amount.text, required: false),
        if ((_kind == 'percent_gross' || _kind == 'percent_net') && !RegExp(r'^\d{1,3}(\.\d{1,4})?$').hasMatch(_percent.text.trim())) 'percent': 'أدخل النسبة',
        if (_timing == 'day_of_month' && _day == null) 'dayOfMonth': 'اختر اليوم',
        if (_action == 'expense' && _categoryId == null) 'categoryId': 'اختر تصنيف المصروف',
        if (_action == 'transfer' && _toWalletId == null) 'toWalletId': 'اختر المحفظة المحوَّل إليها',
        if (_action == 'transfer' && _toWalletId != null && _toWalletId == _walletId) 'toWalletId': 'لا يمكن التحويل إلى نفس المحفظة',
        if (_action == 'debt_repayment' && _debtId == null) 'debtId': 'اختر الدين',
      },
    };
    if (invalid(e)) return;
    final percentKind = _kind == 'percent_gross' || _kind == 'percent_net';
    final draft = DeductionDraft(
      name: _name.text,
      kind: _linked ? 'fixed' : _kind,
      amount: _linked || percentKind || _amount.text.trim().isEmpty ? null : _amount.text.trim(),
      percent: !_linked && percentKind ? _percent.text.trim() : null,
      timing: _linked ? 'every_payment' : _timing,
      dayOfMonth: !_linked && _timing == 'day_of_month' ? _day : null,
      intervalMonths: !_linked && _timing == 'day_of_month' ? _interval : 1,
      startDate: _start,
      endDate: _timing == 'once' ? null : _end,
      active: _active,
      action: _linked ? 'none' : _action,
      walletId: _linked || _action == 'none' ? null : _walletId,
      categoryId: !_linked && _action == 'expense' ? _categoryId : null,
      toWalletId: !_linked && _action == 'transfer' ? _toWalletId : null,
      debtId: !_linked && _action == 'debt_repayment' ? _debtId : null,
      recurringId: _recurringId,
      notes: _notes.text,
    );
    final repos = Repos.of(context);
    final existing = _d;
    await submit(() => existing == null ? repos.salary.createDeduction(draft) : repos.salary.updateDeduction(existing.id, draft), context.t(existing == null ? 'تمت إضافة الخصم' : 'تم حفظ الخصم'));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final refs = _refs;
    final linkable = [for (final r in widget.recurring) if (r.deductionId == null || r.deductionId == _d?.id) r];
    final chosen = widget.recurring.where((r) => r.id == _recurringId).firstOrNull;
    return FormPage(
      title: context.t(_d == null ? 'خصم جديد من القبض' : 'تعديل الخصم'),
      saveLabel: context.t(_d == null ? 'إضافة' : 'حفظ'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: refs == null ? null : _save,
      children: [
        Text(context.t('مبلغ تخطط لخصمه من المرتب. لا يُسجَّل أي شيء ولا يتغير رصيد إلا عندما تؤكد الدفع.'), style: TextStyle(fontSize: 12.5, height: 1.5, color: p.textMuted)),
        FormSection(child: MallyTextField(label: context.t('الاسم'), controller: _name, maxLength: 100, hint: context.t('مثال: الإيجار، الادخار'), error: err('name'), onChanged: (_) => touch())),
        if (linkable.isNotEmpty || _linked)
          FormSection(
            child: ChoiceGroup(label: context.t('ربط بمعاملة متكررة (اختياري)'), error: err('recurringId'), children: [
              ChoicePill(label: context.t('بدون ربط'), selected: _recurringId == null, onTap: () => setState(() => _recurringId = null)),
              for (final r in linkable) ChoicePill(label: '${r.name} — ${r.frequencyLabel}', selected: _recurringId == r.id, onTap: () => setState(() => _recurringId = r.id)),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            context.t(_linked ? 'يتبع مواعيد المعاملة المتكررة ومبلغها، ويُحسب مرة واحدة فقط في الخطة. يُسجَّل الدفع من خلالها.' : 'اربطه لو كان له معاملة متكررة، حتى لا يُحسب مرتين.'),
            style: TextStyle(fontSize: 12, color: p.textMuted),
          ),
        ),
        if (chosen != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Notice(
              icon: LucideIcons.link2,
              text: chosen.kind == 'transfer' ? context.t('تحويل {0} ← {1}', [chosen.walletName, chosen.toWalletName ?? '']) : context.t('مصروف {0} من {1}', [chosen.categoryName ?? '', chosen.walletName]),
            ),
          ),
        if (!_linked) ...[
          FormSection(
            label: context.t('نوع المبلغ'),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final k in const ['fixed', 'percent_gross', 'percent_net', 'variable']) ChoicePill(label: context.t(deductionKindLabels[k]!), selected: _kind == k, onTap: () => setState(() => _kind = k)),
            ]),
          ),
          if (_kind == 'fixed' || _kind == 'variable')
            FormSection(child: MoneyField(label: context.t(_kind == 'variable' ? 'المبلغ التقريبي (اختياري)' : 'المبلغ'), controller: _amount, error: err('amount'), onChanged: (_) => touch()))
          else
            FormSection(
              child: MallyTextField(
                label: context.t('النسبة %'),
                controller: _percent,
                ltr: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: const [AmountInputFormatter(decimals: 4, maxWhole: 3)],
                error: err('percent'),
                onChanged: (_) => touch(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              context.t(switch (_kind) {
                'variable' => 'تحدد المبلغ الفعلي لكل قبض من الخطة.',
                'percent_net' => 'من المرتب بعد باقي خصومات نفس القبض.',
                'percent_gross' => 'من مبلغ المرتب (الفعلي بعد استلامه، والمتوقع قبله).',
                _ => 'مبلغ ثابت',
              }),
              style: TextStyle(fontSize: 12, color: p.textMuted),
            ),
          ),
          FormSection(
            label: context.t('متى يُخصم؟'),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final t in const ['every_payment', 'first_payment_of_month', 'second_payment_of_month', 'day_of_month', 'once']) ChoicePill(label: context.t(deductionTimingLabels[t]!), selected: _timing == t, onTap: () => setState(() => _timing = t)),
            ]),
          ),
          if (_timing == 'day_of_month') ...[
            FormSection(
              child: ChoiceGroup(label: context.t('اليوم'), error: err('dayOfMonth'), children: [
                for (final d in const [1, 5, 10, 15, 20, 25, 28]) ChoicePill(label: '$d', selected: _day == d, onTap: () => setState(() => _day = d)),
                ChoicePill(
                  label: _day != null && !const [1, 5, 10, 15, 20, 25, 28].contains(_day) ? '$_day' : context.t('يوم آخر'),
                  icon: LucideIcons.calendarDays,
                  selected: _day != null && !const [1, 5, 10, 15, 20, 25, 28].contains(_day),
                  onTap: () async {
                    final d = await showModalBottomSheet<int>(
                      context: context,
                      showDragHandle: true,
                      builder: (sheet) => SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: Wrap(spacing: 8, runSpacing: 8, children: [
                            for (var d = 1; d <= 31; d++) SizedBox(width: 44, height: 44, child: OutlinedButton(style: OutlinedButton.styleFrom(padding: EdgeInsets.zero), onPressed: () => Navigator.of(sheet).pop(d), child: Text('$d'))),
                          ]),
                        ),
                      ),
                    );
                    if (d != null) setState(() => _day = d);
                  },
                ),
              ]),
            ),
            Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('يُخصم من القبض السابق لهذا اليوم.'), style: TextStyle(fontSize: 12, color: p.textMuted))),
            FormSection(
              label: context.t('التكرار'),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final n in const [1, 2, 3, 6, 12])
                  ChoicePill(label: n == 1 ? context.t('كل شهر') : n == 2 ? context.t('كل شهرين') : n == 12 ? context.t('كل سنة') : context.t('كل {0} أشهر', [n]), selected: _interval == n, onTap: () => setState(() => _interval = n)),
              ]),
            ),
          ],
        ],
        FormSection(child: DateChoice(label: context.t(_timing == 'once' && !_linked ? 'التاريخ' : 'يبدأ من'), value: _start, onChanged: (d) => setState(() => _start = d))),
        if (_timing != 'once' || _linked) FormSection(child: OptionalDateChoice(label: context.t('ينتهي في (اختياري)'), value: _end, firstDate: _start, error: err('endDate'), onChanged: (d) => setState(() => _end = d))),
        if (!_linked && refs != null) ...[
          FormSection(
            label: context.t('عند الدفع'),
            child: Column(children: [
              for (final a in const ['none', 'expense', 'transfer', 'debt_repayment'])
                Padding(padding: const EdgeInsets.only(bottom: 8), child: SelectTile(icon: LucideIcons.circleDollarSign, title: context.t(deductionActionLabels[a]!), selected: _action == a, multi: false, onTap: () => setState(() => _action = a))),
            ]),
          ),
          if (_action != 'none')
            FormSection(
              child: _wallets(
                context,
                label: context.t(_action == 'transfer' ? 'من محفظة' : 'المحفظة'),
                wallets: refs.wallets,
                selected: _walletId,
                onTap: (id) => setState(() => _walletId = id),
                allowNone: true,
                noneLabel: context.t('تُحدد عند الدفع'),
              ),
            ),
          if (_action == 'expense')
            FormSection(
              child: ChoiceGroup(label: context.t('التصنيف'), error: err('categoryId'), children: [
                for (final c in refs.options.categories) ChoicePill(label: c.name, dot: c.color == null ? null : Color(c.color!), selected: _categoryId == c.id, onTap: () => setState(() => _categoryId = c.id)),
              ]),
            ),
          if (_action == 'transfer') FormSection(child: _wallets(context, label: context.t('إلى محفظة'), wallets: refs.wallets, selected: _toWalletId, exclude: _walletId, error: err('toWalletId'), onTap: (id) => setState(() => _toWalletId = id))),
          if (_action == 'debt_repayment')
            FormSection(
              child: ChoiceGroup(label: context.t('الدين'), error: err('debtId'), children: [
                for (final d in _debts ?? const <Settlement>[]) ChoicePill(label: d.personName, selected: _debtId == d.id, onTap: () => setState(() => _debtId = d.id)),
                if (_d?.debtId != null && !(_debts ?? const <Settlement>[]).any((x) => x.id == _d!.debtId)) ChoicePill(label: _d!.debtName ?? '#${_d.debtId}', selected: _debtId == _d.debtId, onTap: () => setState(() => _debtId = _d.debtId)),
              ]),
            ),
        ],
        FormSection(
          child: GlassSurface(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: ToggleRow(icon: LucideIcons.power, title: context.t('مفعّل — يظهر في الخطة'), value: _active, onChanged: (v) => setState(() => _active = v)),
          ),
        ),
        FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLines: 2, maxLength: 500)),
      ],
    );
  }
}

// ---------------------------------------------------------------- salary received

/// Records the salary received for a payment (an ordinary income in the wallet
/// chosen), or links an income already recorded so it is not counted twice.
class ReceiveSalaryScreen extends StatefulWidget {
  const ReceiveSalaryScreen({super.key, required this.payment, required this.schedule, required this.candidates});

  final SalaryPayment payment;
  final SalarySchedule schedule;
  final List<SalaryIncomeCandidate> candidates;

  @override
  State<ReceiveSalaryScreen> createState() => _ReceiveSalaryScreenState();
}

class _ReceiveSalaryScreenState extends State<ReceiveSalaryScreen> with _FormState {
  late final SalaryPayment _p = widget.payment;
  late final bool _partial = _p.receipts.isNotEmpty;
  late final _amount = TextEditingController(text: _initialAmount());
  final _notes = TextEditingController();
  late DateTime _date = _defaultDate(_p.expectedDate);
  late int? _walletId = widget.schedule.walletId;
  late int? _sourceId = widget.schedule.incomeSourceId;
  bool _duplicate = false;
  bool _allowDuplicate = false;
  _Refs? _refs;

  String _initialAmount() {
    final expected = _p.expectedAmount;
    if (expected == null) return '';
    if (!_partial) return plainAmount(expected);
    final left = expected - _p.received;
    return left.isPositive ? plainAmount(left) : '';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final refs = await _Refs.load(context);
      if (mounted) setState(() => _refs = refs);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final e = <String, String>{'amount': ?amountError(_amount.text), if (_walletId == null) 'walletId': 'اختر المحفظة', if (_sourceId == null) 'incomeSourceId': 'اختر المصدر'};
    if (invalid(e)) return;
    final repos = Repos.of(context);
    await submit(
      () => repos.salary.receive(_p.scheduledDate, date: _date, amount: _amount.text.trim(), walletId: _walletId!, incomeSourceId: _sourceId, notes: _notes.text, additional: _partial, allowDuplicate: _allowDuplicate),
      context.t('تم تسجيل استلام المرتب'),
      onFailure: (f) {
        if (f.rule != 'DUPLICATE') return false;
        setState(() {
          _duplicate = true;
          formError = f.message;
        });
        return false;
      },
    );
  }

  Future<void> _link(SalaryIncomeCandidate c) async {
    final repos = Repos.of(context);
    await submit(() => repos.salary.linkIncome(_p.scheduledDate, c.id), context.t('تم ربط الدخل بموعد القبض'));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final refs = _refs;
    final end = _p.periodEnd ?? DateTime(_p.expectedDate.year, _p.expectedDate.month, _p.expectedDate.day + 31);
    final from = DateTime(_p.expectedDate.year, _p.expectedDate.month, _p.expectedDate.day - 10);
    final nearby = [for (final c in widget.candidates) if (!c.date.isBefore(from) && c.date.isBefore(end)) c];
    return FormPage(
      title: context.t(_partial ? 'تسجيل جزء آخر من المرتب' : 'تأكيد استلام المرتب'),
      saveLabel: context.t('تسجيل الاستلام'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: refs == null ? null : _save,
      children: [
        Text(context.t('قبض {0} — يُسجَّل كدخل عادي في المحفظة التي تختارها.', [context.longDate(_p.expectedDate)]), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
        if (nearby.isNotEmpty)
          FormSection(
            child: GlassSurface(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(context.t('سجلت هذا المرتب كدخل من قبل؟ اربطه بدلاً من تسجيله مرتين.'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.brandText)),
                for (final c in nearby)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          MoneyText(c.amount, style: TextStyle(fontWeight: FontWeight.w800, color: p.textStrong)),
                          Text('${context.shortDate(c.date)} · ${c.walletName} · ${c.sourceName}', style: TextStyle(fontSize: 12, color: p.textMuted)),
                        ]),
                      ),
                      OutlinedButton(onPressed: phase == ButtonPhase.idle ? () => _link(c) : null, child: Text(context.t('ربط'))),
                    ]),
                  ),
              ]),
            ),
          ),
        FormSection(child: MoneyField(label: context.t('المبلغ المستلم'), controller: _amount, large: true, error: err('amount'), onChanged: (_) => touch())),
        if (_p.expectedAmount != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('المتوقع {0}', [_p.expectedAmount!.formatAbs()]), style: TextStyle(fontSize: 12, color: p.textMuted))),
        FormSection(child: DateChoice(label: context.t('تاريخ الاستلام'), value: _date, error: err('date'), onChanged: (d) => setState(() => _date = d))),
        if (refs != null) ...[
          FormSection(child: _wallets(context, label: context.t('إلى محفظة'), wallets: refs.wallets, selected: _walletId, error: err('walletId'), onTap: (id) => setState(() => _walletId = id))),
          FormSection(
            child: ChoiceGroup(label: context.t('مصدر الدخل'), error: err('incomeSourceId'), children: [
              for (final s in refs.options.incomeSources) ChoicePill(label: s.name, dot: s.color == null ? null : Color(s.color!), selected: _sourceId == s.id, onTap: () => setState(() => _sourceId = s.id)),
            ]),
          ),
        ],
        FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLines: 2)),
        if (_duplicate)
          FormSection(
            child: GlassSurface(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: ToggleRow(icon: LucideIcons.copyPlus, title: context.t('هذا دخل مختلف عن الدخل المسجل — سجّله على أي حال.'), value: _allowDuplicate, onChanged: (v) => setState(() => _allowDuplicate = v)),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- deduction paid

const _payEffect = {
  'none': 'يُعلَّم كمدفوع فقط (مبلغ مُجنَّب) — لا تُسجَّل عملية ولا يتغير أي رصيد.',
  'expense': 'يُسجَّل مصروف من المحفظة المختارة.',
  'transfer': 'يُسجَّل تحويل بين المحفظتين (مع رسوم التحويل إن وُجدت).',
  'debt_repayment': 'يُسجَّل سداد على الدين من المحفظة المختارة.',
};

class PayDeductionScreen extends StatefulWidget {
  const PayDeductionScreen({super.key, required this.line, required this.deduction});

  final SalaryPlanLine line;
  final SalaryDeduction deduction;

  @override
  State<PayDeductionScreen> createState() => _PayDeductionScreenState();
}

class _PayDeductionScreenState extends State<PayDeductionScreen> with _FormState {
  late final SalaryDeduction _d = widget.deduction;
  late final _amount = TextEditingController(text: widget.line.amount == null ? '' : plainAmount(widget.line.amount!));
  final _notes = TextEditingController();
  late DateTime _date = _defaultDate(widget.line.dueDate);
  late int? _walletId = _d.walletId;
  late int? _categoryId = _d.categoryId;
  _Refs? _refs;

  bool get _needsWallet => _d.action != 'none';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final refs = await _Refs.load(context);
      if (mounted) setState(() => _refs = refs);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final e = <String, String>{
      'amount': ?amountError(_amount.text),
      if (_needsWallet && _walletId == null) 'walletId': 'اختر المحفظة',
      if (_d.action == 'expense' && _categoryId == null) 'categoryId': 'اختر التصنيف',
    };
    if (invalid(e)) return;
    final repos = Repos.of(context);
    await submit(
      () => repos.salary.payDeduction(_d.id, dueDate: widget.line.dueDate, date: _date, amount: _amount.text.trim(), walletId: _needsWallet ? _walletId : null, categoryId: _d.action == 'expense' ? _categoryId : null, notes: _notes.text),
      context.t('تم تسجيل الدفع'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final refs = _refs;
    return FormPage(
      title: context.t('دفع «{0}»', [_d.name]),
      saveLabel: context.t('تأكيد الدفع'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: refs == null && _needsWallet ? null : _save,
      children: [
        Text(context.t('مستحق {0} · {1}', [context.longDate(widget.line.dueDate), context.t(deductionActionLabels[_d.action] ?? _d.action)]), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
        const SizedBox(height: 10),
        Notice(text: '${context.t(_payEffect[_d.action]!)}${_d.action == 'transfer' && _d.toWalletName != null ? context.t(' (إلى {0})', [_d.toWalletName!]) : ''}'),
        FormSection(child: MoneyField(label: context.t('المبلغ المدفوع'), controller: _amount, large: true, error: err('amount'), onChanged: (_) => touch())),
        FormSection(child: DateChoice(label: context.t('تاريخ الدفع'), value: _date, onChanged: (d) => setState(() => _date = d))),
        if (_needsWallet && refs != null) ...[
          FormSection(child: _wallets(context, label: context.t('من محفظة'), wallets: refs.wallets, selected: _walletId, exclude: _d.toWalletId, error: err('walletId'), onTap: (id) => setState(() => _walletId = id))),
          if (_d.action == 'expense')
            FormSection(
              child: ChoiceGroup(label: context.t('التصنيف'), error: err('categoryId'), children: [
                for (final c in refs.options.categories) ChoicePill(label: c.name, dot: c.color == null ? null : Color(c.color!), selected: _categoryId == c.id, onTap: () => setState(() => _categoryId = c.id)),
              ]),
            ),
        ],
        FormSection(child: MallyTextField(label: context.t('ملاحظات'), controller: _notes, maxLines: 2)),
      ],
    );
  }
}

// ---------------------------------------------------------------- one payment's date / amount

class AdjustPaymentScreen extends StatefulWidget {
  const AdjustPaymentScreen({super.key, required this.payment});

  final SalaryPayment payment;

  @override
  State<AdjustPaymentScreen> createState() => _AdjustPaymentScreenState();
}

class _AdjustPaymentScreenState extends State<AdjustPaymentScreen> with _FormState {
  late final SalaryPayment _p = widget.payment;
  late DateTime? _date = _p.dateOverridden ? _p.expectedDate : null;
  late final _amount = TextEditingController(text: _p.amountOverridden && _p.expectedAmount != null ? plainAmount(_p.expectedAmount!) : '');
  late final _note = TextEditingController(text: _p.note ?? '');

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save({bool restore = false}) async {
    if (!restore && invalid({'expectedAmount': ?amountError(_amount.text, required: false, allowZero: true)})) return;
    final repos = Repos.of(context);
    await submit(
      () => repos.salary.adjustPayment(_p.scheduledDate, expectedDate: restore ? null : _date, expectedAmount: restore || _amount.text.trim().isEmpty ? null : _amount.text.trim(), note: _note.text),
      context.t('تم حفظ موعد القبض'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return FormPage(
      title: context.t('تعديل هذا القبض فقط'),
      saveLabel: context.t('حفظ'),
      phase: phase,
      dirty: dirty,
      formError: formError == null ? null : context.t(formError!),
      onSave: _save,
      actions: [if (_p.dateOverridden || _p.amountOverridden) TextButton(onPressed: phase == ButtonPhase.idle ? () => _save(restore: true) : null, child: Text(context.t('استعادة الجدول')))],
      children: [
        Text(context.t('موعده في الجدول {0}. باقي المواعيد لا تتغير.', [context.longDate(_p.scheduledDate)]), style: TextStyle(fontSize: 12.5, color: p.textMuted)),
        FormSection(child: OptionalDateChoice(label: context.t('الموعد المتوقع'), value: _date, error: err('expectedDate'), onChanged: (d) => setState(() => _date = d))),
        Padding(padding: const EdgeInsets.only(top: 6), child: Text(context.t('مثلاً لو وافق عطلة رسمية.'), style: TextStyle(fontSize: 12, color: p.textMuted))),
        FormSection(
          child: MoneyField(
            label: context.t('المبلغ المتوقع'),
            controller: _amount,
            hint: _p.amountOverridden ? '0.00' : (_p.expectedAmount == null ? '0.00' : plainAmount(_p.expectedAmount!)),
            error: err('expectedAmount'),
            onChanged: (_) => touch(),
          ),
        ),
        FormSection(child: MallyTextField(label: context.t('ملاحظة'), controller: _note, maxLength: 300, onChanged: (_) => touch())),
      ],
    );
  }
}

// ---------------------------------------------------------------- a variable deduction's amount

class VariableAmountScreen extends StatefulWidget {
  const VariableAmountScreen({super.key, required this.line});

  final SalaryPlanLine line;

  @override
  State<VariableAmountScreen> createState() => _VariableAmountScreenState();
}

class _VariableAmountScreenState extends State<VariableAmountScreen> with _FormState {
  late final _amount = TextEditingController(text: widget.line.amount == null ? '' : plainAmount(widget.line.amount!));

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (invalid({'amount': ?amountError(_amount.text, allowZero: true)})) return;
    final repos = Repos.of(context);
    await submit(() => repos.salary.setDeductionAmount(widget.line.deductionId!, widget.line.dueDate, _amount.text.trim()), context.t('تم حفظ المبلغ'));
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: context.t('مبلغ «{0}»', [widget.line.name]),
        saveLabel: context.t('حفظ'),
        phase: phase,
        dirty: dirty,
        formError: formError == null ? null : context.t(formError!),
        onSave: _save,
        children: [
          Text(context.t('لقبض {0} فقط.', [context.longDate(widget.line.dueDate)]), style: TextStyle(fontSize: 12.5, color: context.palette.textMuted)),
          FormSection(child: MoneyField(label: context.t('المبلغ'), controller: _amount, large: true, error: err('amount'), onChanged: (_) => touch())),
        ],
      );
}
