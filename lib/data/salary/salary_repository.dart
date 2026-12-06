import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/money/money.dart';
import '../planning/planning_repository.dart';
import '../wallets/wallets_repository.dart';

// ---------------------------------------------------------------- labels (salary/schedule.ts, salary/plan.ts)

const salaryFrequencies = ['monthly', 'semi_monthly', 'weekly', 'biweekly', 'custom'];
const salaryFrequencyLabels = {'monthly': 'مرة في الشهر', 'semi_monthly': 'مرتين في الشهر', 'weekly': 'كل أسبوع', 'biweekly': 'كل أسبوعين', 'custom': 'مواعيد مخصصة'};
const salaryWeekendRuleLabels = {'none': 'في نفس اليوم دائماً', 'previous': 'يوم العمل السابق', 'next': 'يوم العمل التالي'};
const salaryAssociationTimingLabels = {'first_payment': 'كلها من أول قبض في الشهر', 'due_date': 'كل قسط من القبض السابق لاستحقاقه', 'none': 'لا تُحسب في الخطة'};
const deductionKindLabels = {'fixed': 'مبلغ ثابت', 'percent_gross': 'نسبة من المرتب', 'percent_net': 'نسبة من صافي المرتب', 'variable': 'مبلغ متغير كل مرة'};
const deductionTimingLabels = {
  'every_payment': 'من كل قبض',
  'first_payment_of_month': 'من أول قبض في الشهر',
  'second_payment_of_month': 'من ثاني قبض في الشهر',
  'day_of_month': 'في يوم محدد من الشهر',
  'once': 'مرة واحدة',
};
const deductionActionLabels = {'none': 'تخصيص فقط — بدون عملية مالية', 'expense': 'مصروف', 'transfer': 'تحويل إلى محفظة', 'debt_repayment': 'سداد دين'};

/// Sunday first (JavaScript's getUTCDay): 0 = Sunday … 6 = Saturday.
const weekdayNames = ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];

/// 0 = Sunday … 6 = Saturday, as the server counts weekdays.
int jsWeekday(DateTime d) => d.weekday % 7;

bool isMonthDayFrequency(String f) => f == 'monthly' || f == 'semi_monthly' || f == 'custom';

// ---------------------------------------------------------------- schedule

class SalarySlot {
  const SalarySlot({required this.day, required this.amount});

  final int? day;
  final Money? amount;
}

/// The salary schedule (SalaryScheduleView): when the salary comes and how much.
class SalarySchedule {
  const SalarySchedule({
    required this.frequency,
    required this.anchorDate,
    required this.slots,
    required this.amountSource,
    required this.weekendRule,
    required this.weekendDays,
    required this.associationTiming,
    required this.isDefault,
    required this.label,
    required this.incomeSourceId,
    required this.incomeSourceName,
    required this.walletId,
    required this.walletName,
  });

  factory SalarySchedule.fromJson(Json j) => SalarySchedule(
        frequency: j.str('frequency') ?? 'semi_monthly',
        anchorDate: j.day('anchorDate'),
        slots: [for (final s in j.list('slots')) SalarySlot(day: s['day'] as int?, amount: s.moneyOrNull('amount'))],
        amountSource: j.str('amountSource') ?? 'income_plan',
        weekendRule: j.str('weekendRule') ?? 'none',
        weekendDays: [for (final d in (j['weekendDays'] as List? ?? const [5, 6])) d as int],
        associationTiming: j.str('associationTiming') ?? 'first_payment',
        isDefault: j['isDefault'] as bool? ?? false,
        label: j.str('label') ?? '',
        incomeSourceId: j['incomeSourceId'] as int?,
        incomeSourceName: j.str('incomeSourceName'),
        walletId: j['walletId'] as int?,
        walletName: j.str('walletName'),
      );

  final String frequency;
  final DateTime anchorDate;
  final List<SalarySlot> slots;

  /// per_payment · income_plan
  final String amountSource;
  final String weekendRule;
  final List<int> weekendDays;
  final String associationTiming;

  /// No schedule saved yet: the original 1st & 16th plan from Income Planning.
  final bool isDefault;
  final String label;
  final int? incomeSourceId;
  final String? incomeSourceName;
  final int? walletId;
  final String? walletName;
}

/// What the schedule form sends (salaryScheduleSchema).
class SalaryScheduleDraft {
  const SalaryScheduleDraft({
    required this.frequency,
    required this.anchorDate,
    required this.slots,
    required this.amountSource,
    required this.weekendRule,
    required this.weekendDays,
    required this.associationTiming,
    required this.incomeSourceId,
    required this.walletId,
  });

  final String frequency;
  final DateTime anchorDate;

  /// (day, amount) per payment; day null for weekly / biweekly, amount null from the income plan.
  final List<(int?, String?)> slots;
  final String amountSource;
  final String weekendRule;
  final List<int> weekendDays;
  final String associationTiming;
  final int? incomeSourceId;
  final int? walletId;

  Json toJson() => {
        'frequency': frequency,
        'anchorDate': isoDay(anchorDate),
        'amountSource': amountSource,
        'slots': [
          for (final (day, amount) in slots) {'day': isMonthDayFrequency(frequency) ? day : null, 'amount': amountSource == 'per_payment' ? amount : null},
        ],
        'weekendRule': weekendRule,
        'weekendDays': weekendDays,
        'associationTiming': associationTiming,
        'incomeSourceId': incomeSourceId,
        'walletId': walletId,
      };
}

/// The day [day] of a month; a day the month doesn't have is its last day (dayOfMonthDate).
DateTime dayOfMonthDate(int year, int month, int day) {
  final last = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day > last ? last : day);
}

/// Moves a date off the weekend (adjustForWeekend).
DateTime adjustForWeekend(DateTime date, String rule, List<int> weekendDays) {
  if (rule == 'none' || weekendDays.isEmpty || weekendDays.length >= 7) return date;
  var d = date;
  for (var i = 0; i < 7 && weekendDays.contains(jsWeekday(d)); i++) {
    d = DateTime(d.year, d.month, d.day + (rule == 'previous' ? -1 : 1));
  }
  return d;
}

int _daysBetween(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// Scheduled payment dates from [from] to [to] (inclusive), never before the
/// anchor date — the shared engine's scheduledPayments, for the form's preview.
List<DateTime> scheduledPayments({required String frequency, required DateTime anchorDate, required List<int?> days, required DateTime from, required DateTime to}) {
  final start = from.isBefore(anchorDate) ? anchorDate : from;
  if (start.isAfter(to)) return const [];
  final out = <DateTime>[];
  if (isMonthDayFrequency(frequency)) {
    var year = start.year, month = start.month;
    while (year < to.year || (year == to.year && month <= to.month)) {
      for (final day in days) {
        if (day == null) continue;
        final d = dayOfMonthDate(year, month, day);
        if (!d.isBefore(start) && !d.isAfter(to)) out.add(d);
      }
      month++;
      if (month > 12) {
        month = 1;
        year++;
      }
    }
    return out..sort();
  }
  final step = frequency == 'weekly' ? 7 : 14;
  final between = _daysBetween(anchorDate, start);
  final k = between <= 0 ? 0 : (between + step - 1) ~/ step;
  for (var d = DateTime(anchorDate.year, anchorDate.month, anchorDate.day + k * step); !d.isAfter(to); d = DateTime(d.year, d.month, d.day + step)) {
    out.add(d);
  }
  return out;
}

// ---------------------------------------------------------------- deductions

/// A deduction from the salary (SalaryDeductionItem).
class SalaryDeduction {
  const SalaryDeduction({
    required this.id,
    required this.name,
    required this.kind,
    required this.amount,
    required this.percent,
    required this.timing,
    required this.dayOfMonth,
    required this.intervalMonths,
    required this.startDate,
    required this.endDate,
    required this.active,
    required this.action,
    required this.walletId,
    required this.walletName,
    required this.categoryId,
    required this.categoryName,
    required this.toWalletId,
    required this.toWalletName,
    required this.debtId,
    required this.debtName,
    required this.recurringId,
    required this.recurringName,
    required this.recurringAmount,
    required this.notes,
    required this.paidCount,
  });

  factory SalaryDeduction.fromJson(Json j) => SalaryDeduction(
        id: j['id'] as int,
        name: j['name'] as String,
        kind: j.str('kind') ?? 'fixed',
        amount: j.moneyOrNull('amount'),
        percent: j.str('percent'),
        timing: j.str('timing') ?? 'every_payment',
        dayOfMonth: j['dayOfMonth'] as int?,
        intervalMonths: j['intervalMonths'] as int? ?? 1,
        startDate: j.day('startDate'),
        endDate: j.dayOrNull('endDate'),
        active: j['active'] as bool? ?? true,
        action: j.str('action') ?? 'none',
        walletId: j['walletId'] as int?,
        walletName: j.str('walletName'),
        categoryId: j['categoryId'] as int?,
        categoryName: j.str('categoryName'),
        toWalletId: j['toWalletId'] as int?,
        toWalletName: j.str('toWalletName'),
        debtId: j['debtId'] as int?,
        debtName: j.str('debtName'),
        recurringId: j['recurringId'] as int?,
        recurringName: j.str('recurringName'),
        recurringAmount: j.moneyOrNull('recurringAmount'),
        notes: j.str('notes'),
        paidCount: j['paidCount'] as int? ?? 0,
      );

  final int id;
  final String name;

  /// fixed · percent_gross · percent_net · variable
  final String kind;
  final Money? amount;

  /// "10" for 10 %.
  final String? percent;

  /// every_payment · first_payment_of_month · second_payment_of_month · day_of_month · once
  final String timing;
  final int? dayOfMonth;
  final int intervalMonths;
  final DateTime startDate;
  final DateTime? endDate;
  final bool active;

  /// none · expense · transfer · debt_repayment
  final String action;
  final int? walletId;
  final String? walletName;
  final int? categoryId;
  final String? categoryName;
  final int? toWalletId;
  final String? toWalletName;
  final int? debtId;
  final String? debtName;

  /// Linked recurring expense / transfer: the deduction takes its dates and amount (counted once).
  final int? recurringId;
  final String? recurringName;
  final Money? recurringAmount;
  final String? notes;
  final int paidCount;
}

/// What the deduction form sends (salaryDeductionSchema).
class DeductionDraft {
  const DeductionDraft({
    required this.name,
    required this.kind,
    required this.amount,
    required this.percent,
    required this.timing,
    required this.dayOfMonth,
    required this.intervalMonths,
    required this.startDate,
    required this.endDate,
    required this.active,
    required this.action,
    required this.walletId,
    required this.categoryId,
    required this.toWalletId,
    required this.debtId,
    required this.recurringId,
    required this.notes,
  });

  final String name;
  final String kind;
  final String? amount;
  final String? percent;
  final String timing;
  final int? dayOfMonth;
  final int intervalMonths;
  final DateTime startDate;
  final DateTime? endDate;
  final bool active;
  final String action;
  final int? walletId;
  final int? categoryId;
  final int? toWalletId;
  final int? debtId;
  final int? recurringId;
  final String notes;

  Json toJson() => {
        'name': name.trim(),
        'kind': kind,
        'amount': amount,
        'percent': percent,
        'timing': timing,
        'dayOfMonth': dayOfMonth,
        'intervalMonths': intervalMonths,
        'startDate': isoDay(startDate),
        'endDate': endDate == null ? null : isoDay(endDate!),
        'active': active,
        'action': action,
        'walletId': walletId,
        'categoryId': categoryId,
        'toWalletId': toWalletId,
        'debtId': debtId,
        'recurringId': recurringId,
        'notes': notes.trim(),
      };
}

/// A recurring expense / transfer as the planner sees it (SalaryRecurringItem).
class SalaryRecurring {
  const SalaryRecurring({
    required this.id,
    required this.name,
    required this.kind,
    required this.amount,
    required this.frequencyLabel,
    required this.nextDate,
    required this.status,
    required this.included,
    required this.categoryName,
    required this.walletName,
    required this.toWalletName,
    required this.deductionId,
    required this.deductionName,
  });

  factory SalaryRecurring.fromJson(Json j) => SalaryRecurring(
        id: j['id'] as int,
        name: j['name'] as String,
        kind: j.str('kind') ?? 'expense',
        amount: j.money('amount'),
        frequencyLabel: j.str('frequencyLabel') ?? '',
        nextDate: j.dayOrNull('nextDate'),
        status: j.str('status') ?? 'active',
        included: j['included'] as bool? ?? true,
        categoryName: j.str('categoryName'),
        walletName: j.str('walletName') ?? '',
        toWalletName: j.str('toWalletName'),
        deductionId: j['deductionId'] as int?,
        deductionName: j.str('deductionName'),
      );

  final int id;
  final String name;
  final String kind;
  final Money amount;
  final String frequencyLabel;
  final DateTime? nextDate;
  final String status;
  final bool included;
  final String? categoryName;
  final String walletName;
  final String? toWalletName;
  final int? deductionId;
  final String? deductionName;
}

// ---------------------------------------------------------------- the plan

/// planned · paid · awaiting_confirmation · skipped · failed · needs_amount
const salaryLineStatusLabels = {'planned': 'مخطط', 'paid': 'مدفوع', 'awaiting_confirmation': 'ينتظر التأكيد', 'skipped': 'تم تخطيه', 'failed': 'تعذر تسجيله', 'needs_amount': 'حدد المبلغ'};

/// received · partial · overdue · today · upcoming
const salaryPaymentStatusLabels = {'received': 'تم الاستلام', 'partial': 'استلام جزئي', 'overdue': 'لم يُسجَّل', 'today': 'اليوم', 'upcoming': 'متوقع'};

/// A deduction or an obligation of one payment (SalaryPlanLine).
class SalaryPlanLine {
  const SalaryPlanLine({
    required this.key,
    required this.source,
    required this.name,
    required this.detail,
    required this.dueDate,
    required this.onPaymentDate,
    required this.amount,
    required this.paidAmount,
    required this.status,
    required this.overdue,
    required this.deductionId,
    required this.deductionKind,
    required this.percent,
    required this.recurringId,
    required this.recurringKind,
    required this.occurrenceId,
    required this.hasTransaction,
    required this.associationId,
    required this.cardId,
    required this.debtId,
    required this.duplicateOf,
    required this.postponable,
    required this.postponedFrom,
    required this.postponedTo,
  });

  factory SalaryPlanLine.fromJson(Json j) => SalaryPlanLine(
        key: j['key'] as String,
        source: j.str('source') ?? 'deduction',
        name: j['name'] as String,
        detail: j.str('detail'),
        dueDate: j.day('dueDate'),
        onPaymentDate: j['onPaymentDate'] as bool? ?? false,
        amount: j.moneyOrNull('amount'),
        paidAmount: j.moneyOrNull('paidAmount'),
        status: j.str('status') ?? 'planned',
        overdue: j['overdue'] as bool? ?? false,
        deductionId: j['deductionId'] as int?,
        deductionKind: j.str('deductionKind'),
        percent: j.str('percent'),
        recurringId: j['recurringId'] as int?,
        recurringKind: j.str('recurringKind'),
        occurrenceId: j['occurrenceId'] as int?,
        hasTransaction: j['transaction'] != null,
        associationId: j['associationId'] as int?,
        cardId: j['cardId'] as int?,
        debtId: j['debtId'] as int?,
        duplicateOf: j.str('duplicateOf'),
        postponable: j['postponable'] as bool? ?? false,
        postponedFrom: j.dayOrNull('postponedFrom'),
        postponedTo: j.dayOrNull('postponedTo'),
      );

  final String key;

  /// deduction · recurring · association · credit_card · debt
  final String source;
  final String name;
  final String? detail;
  final DateTime dueDate;
  final bool onPaymentDate;

  /// null when unknown (a percentage without a salary amount, a variable amount not entered).
  final Money? amount;
  final Money? paidAmount;
  final String status;
  final bool overdue;
  final int? deductionId;
  final String? deductionKind;
  final String? percent;
  final int? recurringId;
  final String? recurringKind;
  final int? occurrenceId;

  /// Paying it recorded a transaction (undoing it deletes that transaction).
  final bool hasTransaction;
  final int? associationId;
  final int? cardId;
  final int? debtId;

  /// An unlinked deduction this recurring obligation may duplicate.
  final String? duplicateOf;
  final bool postponable;
  final DateTime? postponedFrom;
  final DateTime? postponedTo;
}

class SalaryReceipt {
  const SalaryReceipt({required this.incomeTransactionId, required this.date, required this.amount, required this.walletName});

  final int incomeTransactionId;
  final DateTime date;
  final Money amount;
  final String walletName;
}

class SalaryPaymentTotals {
  const SalaryPaymentTotals({required this.deductions, required this.obligations, required this.planned, required this.remainingPlanned, required this.paid, required this.remainingActual, required this.hasUnknown});

  factory SalaryPaymentTotals.fromJson(Json j) => SalaryPaymentTotals(
        deductions: j.money('deductions'),
        obligations: j.money('obligations'),
        planned: j.money('planned'),
        remainingPlanned: j.moneyOrNull('remainingPlanned'),
        paid: j.money('paid'),
        remainingActual: j.money('remainingActual'),
        hasUnknown: j['hasUnknown'] as bool? ?? false,
      );

  final Money deductions;
  final Money obligations;

  /// deductions + obligations (skipped ones excluded).
  final Money planned;

  /// Expected salary − planned; null without an expected amount. An estimate.
  final Money? remainingPlanned;
  final Money paid;

  /// Received − paid: what is left of the salary actually received.
  final Money remainingActual;
  final bool hasUnknown;
}

/// One payment of the salary and what is planned on it until the next one (SalaryPaymentPlan).
class SalaryPayment {
  const SalaryPayment({
    required this.scheduledDate,
    required this.expectedDate,
    required this.periodEnd,
    required this.expectedAmount,
    required this.amountOverridden,
    required this.dateOverridden,
    required this.fromEarlierSchedule,
    required this.note,
    required this.status,
    required this.received,
    required this.receipts,
    required this.deductions,
    required this.obligations,
    required this.excluded,
    required this.postponed,
    required this.totals,
    this.daysUntil,
  });

  factory SalaryPayment.fromJson(Json j) => SalaryPayment(
        scheduledDate: j.day('scheduledDate'),
        expectedDate: j.day('expectedDate'),
        periodEnd: j.dayOrNull('periodEnd'),
        expectedAmount: j.moneyOrNull('expectedAmount'),
        amountOverridden: j['amountOverridden'] as bool? ?? false,
        dateOverridden: j['dateOverridden'] as bool? ?? false,
        fromEarlierSchedule: j['fromEarlierSchedule'] as bool? ?? false,
        note: j.str('note'),
        status: j.str('status') ?? 'upcoming',
        received: j.money('received'),
        receipts: [
          for (final r in j.list('receipts')) SalaryReceipt(incomeTransactionId: r['incomeTransactionId'] as int, date: r.day('date'), amount: r.money('amount'), walletName: r.str('walletName') ?? ''),
        ],
        deductions: [for (final l in j.list('deductions')) SalaryPlanLine.fromJson(l)],
        obligations: [for (final l in j.list('obligations')) SalaryPlanLine.fromJson(l)],
        excluded: [for (final l in j.list('excluded')) SalaryPlanLine.fromJson(l)],
        postponed: [for (final l in j.list('postponed')) SalaryPlanLine.fromJson(l)],
        totals: SalaryPaymentTotals.fromJson(j.obj('totals')),
        daysUntil: j['daysUntil'] as int?,
      );

  final DateTime scheduledDate;
  final DateTime expectedDate;

  /// Exclusive end of its period: the next payment's expected date.
  final DateTime? periodEnd;
  final Money? expectedAmount;
  final bool amountOverridden;
  final bool dateOverridden;
  final bool fromEarlierSchedule;
  final String? note;
  final String status;
  final Money received;
  final List<SalaryReceipt> receipts;
  final List<SalaryPlanLine> deductions;
  final List<SalaryPlanLine> obligations;
  final List<SalaryPlanLine> excluded;
  final List<SalaryPlanLine> postponed;
  final SalaryPaymentTotals totals;

  /// Only on the next payment.
  final int? daysUntil;
}

class SalaryMonthTotals {
  const SalaryMonthTotals({required this.label, required this.payments, required this.expected, required this.expectedPartial, required this.received, required this.planned, required this.remainingPlanned, required this.paid});

  factory SalaryMonthTotals.fromJson(Json j) => SalaryMonthTotals(
        label: j.str('label') ?? '',
        payments: j['payments'] as int? ?? 0,
        expected: j.moneyOrNull('expected'),
        expectedPartial: j['expectedPartial'] as bool? ?? false,
        received: j.money('received'),
        planned: j.money('planned'),
        remainingPlanned: j.moneyOrNull('remainingPlanned'),
        paid: j.money('paid'),
      );

  final String label;
  final int payments;
  final Money? expected;
  final bool expectedPartial;
  final Money received;
  final Money planned;
  final Money? remainingPlanned;
  final Money paid;
}

class SalaryUpcoming {
  const SalaryUpcoming({required this.expectedDate, required this.expectedAmount, required this.planned, required this.remainingPlanned, required this.items});

  final DateTime expectedDate;
  final Money? expectedAmount;
  final Money planned;
  final Money? remainingPlanned;
  final int items;
}

/// An income that may be a salary already recorded (not linked to any payment).
class SalaryIncomeCandidate {
  const SalaryIncomeCandidate({required this.id, required this.date, required this.amount, required this.walletName, required this.sourceName});

  final int id;
  final DateTime date;
  final Money amount;
  final String walletName;
  final String sourceName;
}

/// GET /salary/plan: the month's payments and everything the planner shows.
class SalaryPlan {
  const SalaryPlan({
    required this.today,
    required this.schedule,
    required this.deductions,
    required this.recurring,
    required this.totals,
    required this.payments,
    required this.next,
    required this.upcoming,
    required this.incomeCandidates,
  });

  factory SalaryPlan.fromJson(Json j) => SalaryPlan(
        today: j.day('today'),
        schedule: SalarySchedule.fromJson(j.obj('schedule')),
        deductions: [for (final d in j.list('deductions')) SalaryDeduction.fromJson(d)],
        recurring: [for (final r in j.list('recurring')) SalaryRecurring.fromJson(r)],
        totals: SalaryMonthTotals.fromJson(j.obj('totals')),
        payments: [for (final p in j.list('payments')) SalaryPayment.fromJson(p)],
        next: j['next'] == null ? null : SalaryPayment.fromJson(j.obj('next')),
        upcoming: [
          for (final u in j.list('upcoming'))
            SalaryUpcoming(expectedDate: u.day('expectedDate'), expectedAmount: u.moneyOrNull('expectedAmount'), planned: u.money('planned'), remainingPlanned: u.moneyOrNull('remainingPlanned'), items: u['items'] as int? ?? 0),
        ],
        incomeCandidates: [
          for (final c in j.list('incomeCandidates')) SalaryIncomeCandidate(id: c['id'] as int, date: c.day('date'), amount: c.money('amount'), walletName: c.str('walletName') ?? '', sourceName: c.str('sourceName') ?? ''),
        ],
      );

  final DateTime today;
  final SalarySchedule schedule;
  final List<SalaryDeduction> deductions;
  final List<SalaryRecurring> recurring;
  final SalaryMonthTotals totals;
  final List<SalaryPayment> payments;
  final SalaryPayment? next;
  final List<SalaryUpcoming> upcoming;
  final List<SalaryIncomeCandidate> incomeCandidates;
}

// ---------------------------------------------------------------- repository

abstract interface class SalaryRepository {
  Future<SalaryPlan> plan(int year, int month);

  Future<void> saveSchedule(SalaryScheduleDraft draft);

  Future<void> createDeduction(DeductionDraft draft);

  Future<void> updateDeduction(int id, DeductionDraft draft);

  Future<void> setDeductionActive(int id, bool active);

  Future<void> deleteDeduction(int id);

  /// A variable deduction's amount for one due date.
  Future<void> setDeductionAmount(int id, DateTime dueDate, String amount);

  /// Records it as paid: an expense, a transfer, a debt repayment — or only marked (set aside).
  Future<void> payDeduction(int id, {required DateTime dueDate, required DateTime date, required String amount, int? walletId, int? categoryId, String notes = ''});

  /// Undo it: the transaction recorded for it is deleted.
  Future<void> undoDeductionPayment(int id, DateTime dueDate);

  /// One payment's expected date / amount (null restores the schedule's).
  Future<void> adjustPayment(DateTime scheduledDate, {DateTime? expectedDate, String? expectedAmount, String note = ''});

  /// Records the salary received as an income; DUPLICATE (rule) when one already matches — [allowDuplicate] records it anyway.
  Future<void> receive(DateTime scheduledDate, {required DateTime date, required String amount, required int walletId, int? incomeSourceId, String notes = '', bool additional = false, bool allowDuplicate = false});

  /// Links an income already recorded to the payment instead of recording it twice.
  Future<void> linkIncome(DateTime scheduledDate, int incomeTransactionId);

  /// The income stays recorded; it no longer counts as this payment's salary.
  Future<void> unlinkReceipt(DateTime scheduledDate, int incomeTransactionId);

  /// Moves an association installment / debt / card payment to the next payday, and back.
  Future<void> postpone(DateTime scheduledDate, String key);

  Future<void> undoPostpone(String key);

  Future<void> setRecurringIncluded(int recurringId, bool included);
}

class ApiSalaryRepository implements SalaryRepository {
  ApiSalaryRepository(this._api);

  final ApiClient _api;

  @override
  Future<SalaryPlan> plan(int year, int month) => guardWrite(() async => SalaryPlan.fromJson(await _api.get('/salary/plan', query: {'year': year, 'month': month}) as Json));

  @override
  Future<void> saveSchedule(SalaryScheduleDraft draft) => guardWrite(() => _api.put('/salary/schedule', draft.toJson()));

  @override
  Future<void> createDeduction(DeductionDraft draft) => guardWrite(() => _api.post('/salary/deductions', draft.toJson()));

  @override
  Future<void> updateDeduction(int id, DeductionDraft draft) => guardWrite(() => _api.put('/salary/deductions/$id', draft.toJson()));

  @override
  Future<void> setDeductionActive(int id, bool active) => guardWrite(() => _api.post('/salary/deductions/$id/status', {'active': active}));

  @override
  Future<void> deleteDeduction(int id) => guardWrite(() => _api.delete('/salary/deductions/$id'));

  @override
  Future<void> setDeductionAmount(int id, DateTime dueDate, String amount) => guardWrite(() => _api.put('/salary/deductions/$id/amounts/${isoDay(dueDate)}', {'amount': amount}));

  @override
  Future<void> payDeduction(int id, {required DateTime dueDate, required DateTime date, required String amount, int? walletId, int? categoryId, String notes = ''}) => guardWrite(
        () => _api.post('/salary/deductions/$id/pay', {'dueDate': isoDay(dueDate), 'date': isoDay(date), 'amount': amount, 'walletId': walletId, 'categoryId': categoryId, 'notes': notes.trim()}),
      );

  @override
  Future<void> undoDeductionPayment(int id, DateTime dueDate) => guardWrite(() => _api.delete('/salary/deductions/$id/payments/${isoDay(dueDate)}'));

  @override
  Future<void> adjustPayment(DateTime scheduledDate, {DateTime? expectedDate, String? expectedAmount, String note = ''}) => guardWrite(
        () => _api.put('/salary/payments/${isoDay(scheduledDate)}', {'expectedDate': expectedDate == null ? null : isoDay(expectedDate), 'expectedAmount': expectedAmount, 'note': note.trim()}),
      );

  @override
  Future<void> receive(DateTime scheduledDate, {required DateTime date, required String amount, required int walletId, int? incomeSourceId, String notes = '', bool additional = false, bool allowDuplicate = false}) => guardWrite(
        () => _api.post('/salary/payments/${isoDay(scheduledDate)}/receive', {
          'mode': 'create',
          'date': isoDay(date),
          'amount': amount,
          'walletId': walletId,
          'incomeSourceId': incomeSourceId,
          'notes': notes.trim(),
          'additional': additional,
          'allowDuplicate': allowDuplicate,
        }),
      );

  @override
  Future<void> linkIncome(DateTime scheduledDate, int incomeTransactionId) =>
      guardWrite(() => _api.post('/salary/payments/${isoDay(scheduledDate)}/receive', {'mode': 'link', 'incomeTransactionId': incomeTransactionId}));

  @override
  Future<void> unlinkReceipt(DateTime scheduledDate, int incomeTransactionId) => guardWrite(() => _api.delete('/salary/payments/${isoDay(scheduledDate)}/receipts/$incomeTransactionId'));

  @override
  Future<void> postpone(DateTime scheduledDate, String key) => guardWrite(() => _api.post('/salary/payments/${isoDay(scheduledDate)}/postpone', {'key': key}));

  @override
  Future<void> undoPostpone(String key) => guardWrite(() => _api.send('DELETE', '/salary/postponements', query: {'key': key}));

  @override
  Future<void> setRecurringIncluded(int recurringId, bool included) => guardWrite(() => _api.put('/salary/recurring/$recurringId', {'included': included}));
}

/// The demo build: the salary planner needs the server.
class UnavailableSalaryRepository implements SalaryRepository {
  const UnavailableSalaryRepository();

  @override
  Future<SalaryPlan> plan(int year, int month) async => throw serverOnly;
  @override
  Future<void> saveSchedule(SalaryScheduleDraft draft) async => throw serverOnly;
  @override
  Future<void> createDeduction(DeductionDraft draft) async => throw serverOnly;
  @override
  Future<void> updateDeduction(int id, DeductionDraft draft) async => throw serverOnly;
  @override
  Future<void> setDeductionActive(int id, bool active) async => throw serverOnly;
  @override
  Future<void> deleteDeduction(int id) async => throw serverOnly;
  @override
  Future<void> setDeductionAmount(int id, DateTime dueDate, String amount) async => throw serverOnly;
  @override
  Future<void> payDeduction(int id, {required DateTime dueDate, required DateTime date, required String amount, int? walletId, int? categoryId, String notes = ''}) async => throw serverOnly;
  @override
  Future<void> undoDeductionPayment(int id, DateTime dueDate) async => throw serverOnly;
  @override
  Future<void> adjustPayment(DateTime scheduledDate, {DateTime? expectedDate, String? expectedAmount, String note = ''}) async => throw serverOnly;
  @override
  Future<void> receive(DateTime scheduledDate, {required DateTime date, required String amount, required int walletId, int? incomeSourceId, String notes = '', bool additional = false, bool allowDuplicate = false}) async => throw serverOnly;
  @override
  Future<void> linkIncome(DateTime scheduledDate, int incomeTransactionId) async => throw serverOnly;
  @override
  Future<void> unlinkReceipt(DateTime scheduledDate, int incomeTransactionId) async => throw serverOnly;
  @override
  Future<void> postpone(DateTime scheduledDate, String key) async => throw serverOnly;
  @override
  Future<void> undoPostpone(String key) async => throw serverOnly;
  @override
  Future<void> setRecurringIncluded(int recurringId, bool included) async => throw serverOnly;
}
