import 'dart:convert';
import 'dart:typed_data';

import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/api_client.dart';
import 'package:mally/core/api/json.dart';
import 'package:mally/core/files/file_actions.dart';
import 'package:mally/data/calendar/calendar_repository.dart';
import 'package:mally/data/planning/planning_repository.dart';
import 'package:mally/data/reports/reports_repository.dart';
import 'package:mally/data/salary/salary_repository.dart';
import 'package:mally/data/wallets/wallets_repository.dart';

import 'helpers.dart';

/// Test doubles for P3: server answers in the API's exact shape (read through
/// the app's own fromJson), and a record of every write the screens send.
/// Test fixtures only — the app never shows invented planning figures.
String iso(DateTime d) => isoDay(d);
final _now = DateTime.now();
DateTime _d(int day, [int monthOffset = 0]) => DateTime(_now.year, _now.month + monthOffset, day);

Json budgetJson({bool empty = false}) => {
      'period': {'year': _now.year, 'month': _now.month},
      'label': 'الشهر',
      'currency': 'EGP',
      'lines': [
        {'categoryId': 1, 'name': 'أكل', 'color': '#16a34a', 'categoryStatus': 'active', 'budgetSource': empty ? null : 'default', 'defaultBudget': empty ? null : '1000.00', 'count': 3, 'budget': empty ? null : '1000.00', 'actual': '1250.50', 'remaining': empty ? null : '-250.50', 'usagePercent': empty ? null : '125.05', 'status': empty ? 'unbudgeted' : 'over_budget'},
        {'categoryId': 2, 'name': 'مواصلات', 'color': '#0891b2', 'categoryStatus': 'active', 'budgetSource': empty ? null : 'month', 'defaultBudget': null, 'count': 2, 'budget': empty ? null : '500.00', 'actual': '450.00', 'remaining': empty ? null : '50.00', 'usagePercent': empty ? null : '90.00', 'status': empty ? 'unbudgeted' : 'near_limit'},
        {'categoryId': 3, 'name': 'فواتير', 'color': '#ea580c', 'categoryStatus': 'active', 'budgetSource': empty ? null : 'default', 'defaultBudget': empty ? null : '800.00', 'count': 1, 'budget': empty ? null : '800.00', 'actual': '200.00', 'remaining': empty ? null : '600.00', 'usagePercent': empty ? null : '25.00', 'status': empty ? 'unbudgeted' : 'normal'},
        {'categoryId': 4, 'name': 'هدايا', 'color': '#9333ea', 'categoryStatus': 'active', 'budgetSource': null, 'defaultBudget': null, 'count': 1, 'budget': null, 'actual': '300.00', 'remaining': null, 'usagePercent': null, 'status': 'unbudgeted'},
      ],
      'totals': empty
          ? {'totalBudget': '0.00', 'totalActual': '0.00', 'totalRemaining': '0.00', 'overallUsagePercent': null, 'overallStatus': 'unbudgeted', 'budgetedCount': 0, 'overBudgetCount': 0, 'nearLimitCount': 0, 'unbudgetedActual': '2200.50'}
          : {'totalBudget': '2300.00', 'totalActual': '1900.50', 'totalRemaining': '399.50', 'overallUsagePercent': '82.63', 'overallStatus': 'near_limit', 'budgetedCount': 3, 'overBudgetCount': 1, 'nearLimitCount': 1, 'unbudgetedActual': '300.00'},
      'otherCurrencies': [
        {'currency': 'USD', 'amount': '40.00', 'count': 1},
      ],
    };

Json incomePlanJson() => {
      'year': _now.year,
      'months': [
        for (var m = 1; m <= 12; m++)
          m == 1
              ? {'month': 1, 'label': 'يناير', 'expected': '20000.00', 'actual': '21000.00', 'difference': '1000.00', 'achievedPercent': '105.00', 'status': 'above'}
              : m == 2
                  ? {'month': 2, 'label': 'فبراير', 'expected': '20000.00', 'actual': '15000.00', 'difference': '-5000.00', 'achievedPercent': '75.00', 'status': 'below'}
                  : {'month': m, 'label': 'شهر', 'expected': null, 'actual': '0.00', 'difference': null, 'achievedPercent': null, 'status': 'no_plan'},
      ],
      'totals': {'expectedTotal': '40000.00', 'actualTotal': '36000.00', 'difference': '-4000.00', 'status': 'below', 'plannedMonths': 2, 'actualInPlannedMonths': '36000.00', 'differenceInPlannedMonths': '-4000.00', 'achievedPercent': '90.00'},
    };

Json _line(String key, String name, {String source = 'deduction', int? deductionId, String status = 'planned', String? amount = '1000.00', bool postponable = false, int? associationId, bool overdue = false}) => {
      'key': key,
      'source': source,
      'name': name,
      'detail': null,
      'dueDate': iso(_d(1)),
      'onPaymentDate': true,
      'amount': amount,
      'paidAmount': status == 'paid' ? amount : null,
      'status': status,
      'overdue': overdue,
      'deductionId': deductionId,
      'deductionKind': deductionId == null ? null : 'fixed',
      'percent': null,
      'action': deductionId == null ? null : 'expense',
      'recurringId': null,
      'recurringKind': null,
      'occurrenceId': null,
      'autoCreate': null,
      'transaction': status == 'paid' ? {'type': 'expense', 'id': 9} : null,
      'associationId': associationId,
      'installmentNumber': null,
      'cardId': null,
      'debtId': null,
      'duplicateOf': null,
      'postponable': postponable,
      'postponedFrom': null,
      'postponedTo': null,
    };

Json _payment(int day, {String status = 'upcoming', String? expected = '10000.00', int? daysUntil}) => {
      'scheduledDate': iso(_d(day)),
      'expectedDate': iso(_d(day)),
      'periodEnd': iso(day == 1 ? _d(16) : _d(1, 1)),
      'slot': day == 1 ? 0 : 1,
      'ordinalInMonth': day == 1 ? 1 : 2,
      'expectedAmount': expected,
      'amountOverridden': false,
      'dateOverridden': false,
      'fromEarlierSchedule': false,
      'note': null,
      'status': status,
      'received': status == 'received' ? '10000.00' : '0.00',
      'receipts': status == 'received'
          ? [
              {'scheduledDate': iso(_d(day)), 'incomeTransactionId': 77, 'date': iso(_d(day)), 'amount': '10000.00', 'walletName': 'البنك'},
            ]
          : [],
      'deductions': [
        _line('d:1:$day', 'الإيجار', deductionId: 1, status: status == 'received' ? 'paid' : 'planned', amount: '4000.00'),
        _line('d:2:$day', 'خصم متغير', deductionId: 2, amount: null, status: 'needs_amount'),
      ],
      'obligations': [
        _line('a:5:$day', 'جمعية الشغل', source: 'association', associationId: 5, amount: '1500.00', postponable: true),
      ],
      'excluded': [],
      'postponed': [],
      'totals': {
        'deductions': '4000.00',
        'obligations': '1500.00',
        'planned': '5500.00',
        'remainingPlanned': expected == null ? null : '4500.00',
        'paid': status == 'received' ? '4000.00' : '0.00',
        'remainingActual': status == 'received' ? '6000.00' : '0.00',
        'hasUnknown': true,
      },
      'daysUntil': ?daysUntil,
    };

Json salaryPlanJson() {
  Json deduction(int id, String name, String kind, {String? amount, String action = 'expense'}) => {
        'id': id,
        'name': name,
        'kind': kind,
        'amount': amount,
        'percent': null,
        'timing': 'every_payment',
        'dayOfMonth': null,
        'intervalMonths': 1,
        'startDate': iso(_d(1, -2)),
        'endDate': null,
        'active': true,
        'action': action,
        'walletId': null,
        'walletName': null,
        'categoryId': 1,
        'categoryName': 'أكل',
        'toWalletId': null,
        'toWalletName': null,
        'debtId': null,
        'debtName': null,
        'recurringId': null,
        'recurringName': null,
        'recurringAmount': null,
        'notes': null,
        'paidCount': 0,
        'createdAt': '2026-01-01T00:00:00Z',
        'updatedAt': '2026-01-01T00:00:00Z',
      };
  return {
    'today': iso(_d(_now.day)),
    'schedule': {
      'frequency': 'semi_monthly',
      'anchorDate': '2000-01-01',
      'slots': [
        {'day': 1, 'amount': '10000.00'},
        {'day': 16, 'amount': '10000.00'},
      ],
      'amountSource': 'per_payment',
      'weekendRule': 'none',
      'weekendDays': [5, 6],
      'associationTiming': 'first_payment',
      'isDefault': false,
      'label': 'أيام 1 و 16 من كل شهر',
      'incomeSourceId': null,
      'incomeSourceName': null,
      'walletId': null,
      'walletName': null,
      'updatedAt': null,
    },
    'deductions': [deduction(1, 'الإيجار', 'fixed', amount: '4000.00'), deduction(2, 'خصم متغير', 'variable', action: 'none')],
    'recurring': [
      {'id': 67, 'name': 'اشتراك نت', 'kind': 'expense', 'amount': '450.00', 'frequencyLabel': 'كل شهر', 'nextDate': iso(_d(20)), 'status': 'active', 'included': true, 'categoryName': 'فواتير', 'walletName': 'كاش', 'toWalletName': null, 'deductionId': null, 'deductionName': null},
    ],
    'totals': {'period': {'year': _now.year, 'month': _now.month}, 'label': 'الشهر', 'payments': 2, 'expected': '20000.00', 'expectedPartial': false, 'received': '10000.00', 'deductions': '8000.00', 'obligations': '3000.00', 'planned': '11000.00', 'remainingPlanned': '9000.00', 'paid': '4000.00'},
    'payments': [_payment(1, status: 'received'), _payment(16)],
    'next': _payment(16, daysUntil: 3),
    'upcoming': [
      {'scheduledDate': iso(_d(1, 1)), 'expectedDate': iso(_d(1, 1)), 'expectedAmount': '10000.00', 'planned': '5500.00', 'remainingPlanned': '4500.00', 'items': 3, 'status': 'upcoming'},
    ],
    'incomeCandidates': [
      {'id': 298, 'date': iso(_d(16)), 'amount': '10000.00', 'walletName': 'كاش', 'sourceName': 'مرتب', 'description': null},
    ],
  };
}

Json calendarJson(DateTime from, DateTime to) {
  Json event(String key, String type, String source, String flow, DateTime date, String name, String? amount, String status, String url) => {
        'key': key,
        'type': type,
        'source': source,
        'flow': flow,
        'date': iso(date),
        'name': name,
        'number': null,
        'count': null,
        'amount': amount,
        'total': null,
        'currency': 'EGP',
        'walletId': 1,
        'walletName': 'كاش',
        'status': status,
        'url': url,
      };
  final today = _d(_now.day);
  final events = [
    event('salary:1:${iso(today)}', 'salary', 'salary', 'income', today, '', '10000.00', 'today', '/payday'),
    event('recurring_expense:67:${iso(today)}', 'recurring', 'recurring_expense', 'expense', today, 'اشتراك نت', '450.00', 'today', '/recurring-transactions?id=67'),
    event('task:5:${iso(today)}', 'tasks', 'task', 'neutral', today, 'اتصل بالمحاسب', null, 'today', '/calendar?task=5'),
  ];
  return {
    'today': iso(today),
    'from': iso(from),
    'to': iso(to),
    'events': [for (final e in events) if (!DateTime.parse(e['date'] as String).isBefore(from) && !DateTime.parse(e['date'] as String).isAfter(to)) e],
    'summary': [
      {'currency': 'EGP', 'income': '10000.00', 'expense': '450.00', 'incomeLeft': '10000.00', 'expenseLeft': '450.00', 'overdue': 1},
    ],
    'overdueBefore': [event('association_payment:5:1', 'associations', 'association_payment', 'expense', DateTime(from.year, from.month, from.day - 3), 'جمعية الشغل', '1500.00', 'overdue', '/associations?association=5')],
  };
}

Json taskJson(int id, String title, {String status = 'not_started', String state = 'today', String recurrence = 'none'}) => {
      'id': id,
      'title': title,
      'description': null,
      'date': iso(_d(_now.day)),
      'time': '10:00',
      'deadline': null,
      'category': 'call',
      'priority': 'high',
      'status': status,
      'state': state,
      'recurrence': recurrence,
      'recurrenceUntil': null,
      'seriesId': id,
      'link': null,
      'remind': true,
      'completedAt': null,
      'cancelledAt': null,
      'createdAt': '2026-01-01T00:00:00Z',
      'updatedAt': '2026-01-01T00:00:00Z',
    };

Json monthlyReportJson() => {
      'period': {'year': _now.year, 'month': _now.month},
      'label': 'الشهر',
      'range': {'start': iso(_d(1)), 'end': iso(_d(0, 1))},
      'summary': {'totalIncome': '20000.00', 'totalExpenses': '15375.18', 'net': '4624.82', 'savingsRatePercent': '23.12'},
      'money': {
        'totalWalletBalance': '23024.82',
        'creditCardDebt': '13000.00',
        'creditCardCredit': '0.00',
        'availableLiquidity': '4024.82',
        'investmentValue': '0.00',
        'goldValue': '0.00',
        'silverValue': '0.00',
        'preciousMetalsValue': '0.00',
        'certificatesValue': '0.00',
        'stocksValue': '0.00',
        'cloudsValue': '0.00',
        'assetsValue': '0.00',
        'totalAssets': '23624.82',
        'assetInstallments': '0.00',
        'totalLiabilities': '19000.00',
        'netFinancialPosition': '4624.82',
      },
      'budget': {
        'totalBudget': '1000.00',
        'totalActual': '1250.50',
        'totalRemaining': '-250.50',
        'overallUsagePercent': '125.05',
        'overallStatus': 'over_budget',
        'budgetedCount': 1,
        'overBudgetCount': 1,
        'nearLimitCount': 0,
        'unbudgetedActual': '14124.68',
        'overBudgetCategories': [
          {'categoryId': 1, 'name': 'أكل', 'budget': '1000.00', 'actual': '1250.50', 'usagePercent': '125.05'},
        ],
      },
      'loans': {'outstanding': '600.00'},
      'debts': {'outstanding': '6000.00'},
      'associations': {'remaining': '12000.00'},
      'statistics': {'highestSpendingCategory': {'id': 1, 'name': 'أكل', 'amount': '13850.50', 'sharePercent': '90.08'}, 'averageDailySpending': '495.97', 'totalTransactions': 7, 'incomeTransactions': 1, 'expenseTransactions': 6, 'daysInMonth': 31},
      'view': {'currency': 'EGP', 'rates': null, 'currencies': ['EGP'], 'account': 'EGP'},
    };

Json annualJson({bool empty = false}) => {
      'year': _now.year,
      'months': [
        for (var m = 1; m <= 12; m++)
          (!empty && (m == 11 || m == 12))
              ? {'month': m, 'label': '', 'totalIncome': '20000.00', 'totalExpenses': m == 12 ? '15375.18' : '22000.00', 'net': m == 12 ? '4624.82' : '-2000.00', 'savingsRatePercent': m == 12 ? '23.12' : '-10.00'}
              : {'month': m, 'label': '', 'totalIncome': '0.00', 'totalExpenses': '0.00', 'net': '0.00', 'savingsRatePercent': null},
      ],
      'totals': empty ? {'totalIncome': '0.00', 'totalExpenses': '0.00', 'net': '0.00', 'savingsRatePercent': null} : {'totalIncome': '40000.00', 'totalExpenses': '37375.18', 'net': '2624.82', 'savingsRatePercent': '6.56'},
      'activeMonths': empty ? 0 : 2,
      'averageMonthlyIncome': empty ? null : '20000.00',
      'averageMonthlyExpenses': empty ? null : '18687.59',
    };

Json financialJson() {
  Json kind(String k, String a, int c) => {'kind': k, 'amount': a, 'count': c};
  Json ac(String a, int c) => {'amount': a, 'count': c};
  final headline = {'income': '20000.00', 'consumption': '13875.18', 'obligations': '2000.00', 'investingNet': '0.00', 'cashNet': '23024.82', 'correctedSavingsPercent': '30.62'};
  return {
    'headline': headline,
    'previous': {...headline, 'income': '18000.00'},
    'range': {'start': iso(_d(1)), 'end': iso(_d(0, 1))},
    'consumption': {
      'consumption': '1875.18',
      'installmentPrincipal': '12000.00',
      'total': '13875.18',
      'byCategory': [
        {'categoryId': 1, 'name': 'أكل', 'consumption': '1850.50', 'installmentPrincipal': '12000.00', 'total': '13850.50'},
      ],
      'excluded': [kind('association_contribution', '1500.00', 1)],
    },
    'accrual': {'kinds': [kind('consumption', '1875.18', 4), kind('installment_purchase', '12000.00', 1), kind('association_contribution', '1500.00', 1)], 'total': '15375.18', 'unknown': ac('0.00', 0)},
    'cashFlow': {
      'lines': [
        {'line': 'income', 'section': 'operating', 'inflow': '20000.00', 'outflow': '0.00', 'count': 1},
      ],
      'sections': [
        {'section': 'operating', 'inflow': '20000.00', 'outflow': '375.18', 'net': '19624.82'},
        {'section': 'investing', 'inflow': '0.00', 'outflow': '0.00', 'net': '0.00'},
        {'section': 'financing', 'inflow': '6200.00', 'outflow': '2800.00', 'net': '3400.00'},
        {'section': 'unclassified', 'inflow': '0.00', 'outflow': '0.00', 'net': '0.00'},
      ],
      'net': '23024.82',
      'internalTransfers': ac('0.00', 0),
      'cardLedger': ac('12000.00', 1),
      'externalCardPayments': ac('0.00', 0),
      'reconciliation': {'walletMovementsNet': '23024.82', 'reportNet': '23024.82', 'difference': '0.00'},
    },
    'savingsRate': {'income': '20000.00', 'currentExpenses': '15375.18', 'currentPercent': '23.12', 'correctedIncome': '20000.00', 'correctedExpenses': '13875.18', 'correctedPercent': '30.62', 'incomplete': false},
    'financingCosts': {'kinds': [kind('debt_interest', '0.00', 0)], 'total': '0.00'},
  };
}

/// When a fake fails or waits: per method name.
class Script {
  final calls = <String>[];
  final fail = <String, WriteFailure>{};
  Duration delay = const Duration(milliseconds: 80);

  Future<T> run<T>(String name, T Function() answer) async {
    calls.add(name);
    await Future<void>.delayed(delay);
    // A failure for the method, or for one call of it (`name:first-argument`).
    final f = fail[name] ?? fail.entries.where((e) => e.key.contains(':') && name.startsWith(e.key)).firstOrNull?.value;
    if (f != null) throw f;
    return answer();
  }
}

class FakePlanning implements PlanningRepository {
  FakePlanning(this.s, {this.empty = false});

  final Script s;
  bool empty;
  final budgetWrites = <(int, String, String?)>[];
  final planWrites = <Map<int, String>>[];

  @override
  Future<MonthlyBudget> budget(int year, int month) => s.run('budget', () => MonthlyBudget.fromJson(budgetJson(empty: empty)));

  @override
  Future<MonthlyBudget> setBudget(int categoryId, {required int year, required int month, required String scope, required String? amount}) => s.run('setBudget', () {
        budgetWrites.add((categoryId, scope, amount));
        return MonthlyBudget.fromJson(budgetJson());
      });

  @override
  Future<IncomePlanYear> incomePlan(int year) => s.run('incomePlan', () => IncomePlanYear.fromJson(incomePlanJson()));

  @override
  Future<IncomePlanYear> setIncomePlan(int year, int month, String? expectedAmount) => s.run('setIncomePlan', () {
        planWrites.add({month: expectedAmount ?? ''});
        return IncomePlanYear.fromJson(incomePlanJson());
      });

  @override
  Future<IncomePlanYear> setIncomePlans(int year, Map<int, String> amounts) => s.run('setIncomePlans', () {
        planWrites.add(amounts);
        return IncomePlanYear.fromJson(incomePlanJson());
      });
}

class FakeSalary implements SalaryRepository {
  FakeSalary(this.s);

  final Script s;
  final writes = <String>[];

  Future<void> _w(String name) => s.run(name, () => writes.add(name));

  @override
  Future<SalaryPlan> plan(int year, int month) => s.run('plan', () => SalaryPlan.fromJson(salaryPlanJson()));
  @override
  Future<void> saveSchedule(SalaryScheduleDraft draft) => _w('saveSchedule:${jsonEncode(draft.toJson())}');
  @override
  Future<void> createDeduction(DeductionDraft draft) => _w('createDeduction:${jsonEncode(draft.toJson())}');
  @override
  Future<void> updateDeduction(int id, DeductionDraft draft) => _w('updateDeduction:$id');
  @override
  Future<void> setDeductionActive(int id, bool active) => _w('setDeductionActive:$id:$active');
  @override
  Future<void> deleteDeduction(int id) => _w('deleteDeduction:$id');
  @override
  Future<void> setDeductionAmount(int id, DateTime dueDate, String amount) => _w('setDeductionAmount:$id:$amount');
  @override
  Future<void> payDeduction(int id, {required DateTime dueDate, required DateTime date, required String amount, int? walletId, int? categoryId, String notes = ''}) => _w('payDeduction:$id:$amount:$walletId:$categoryId');
  @override
  Future<void> undoDeductionPayment(int id, DateTime dueDate) => _w('undoDeductionPayment:$id');
  @override
  Future<void> adjustPayment(DateTime scheduledDate, {DateTime? expectedDate, String? expectedAmount, String note = ''}) => _w('adjustPayment:$expectedAmount');
  @override
  Future<void> receive(DateTime scheduledDate, {required DateTime date, required String amount, required int walletId, int? incomeSourceId, String notes = '', bool additional = false, bool allowDuplicate = false}) => _w('receive:$amount:$walletId:$allowDuplicate');
  @override
  Future<void> linkIncome(DateTime scheduledDate, int incomeTransactionId) => _w('linkIncome:$incomeTransactionId');
  @override
  Future<void> unlinkReceipt(DateTime scheduledDate, int incomeTransactionId) => _w('unlinkReceipt:$incomeTransactionId');
  @override
  Future<void> postpone(DateTime scheduledDate, String key) => _w('postpone:$key');
  @override
  Future<void> undoPostpone(String key) => _w('undoPostpone:$key');
  @override
  Future<void> setRecurringIncluded(int recurringId, bool included) => _w('setRecurringIncluded:$recurringId:$included');
}

class FakeCalendar implements CalendarRepository {
  FakeCalendar(this.s);

  final Script s;
  final ranges = <(DateTime, DateTime, List<String>, String)>[];
  final writes = <String>[];
  var tasksList = [taskJson(5, 'اتصل بالمحاسب'), taskJson(6, 'متابعة المشروع', status: 'in_progress', state: 'overdue', recurrence: 'weekly')];

  @override
  Future<CalendarRange> range(DateTime from, DateTime to, {List<String> types = const [], int? walletId, String status = 'all'}) => s.run('range', () {
        ranges.add((from, to, types, status));
        return CalendarRange.fromJson(calendarJson(from, to));
      });

  @override
  Future<TaskList> tasks(String view) => s.run('tasks', () => TaskList(tasks: [for (final t in tasksList) CalendarTask.fromJson(t)], upcoming: 1, overdue: 1, completed: 0));

  @override
  Future<CalendarTask> task(int id) => s.run('task', () => CalendarTask.fromJson(tasksList.firstWhere((t) => t['id'] == id)));

  @override
  Future<List<(int, String)>> linkOptions(String type) => s.run('linkOptions', () => [(5, 'جمعية الشغل')]);

  @override
  Future<CalendarTask> createTask(TaskDraft draft) => s.run('createTask', () {
        writes.add('create:${jsonEncode(draft.toJson())}');
        return CalendarTask.fromJson(taskJson(9, draft.title));
      });

  @override
  Future<CalendarTask> updateTask(int id, TaskDraft draft) => s.run('updateTask', () {
        writes.add('update:$id');
        return CalendarTask.fromJson(taskJson(id, draft.title));
      });

  @override
  Future<CalendarTask> setInProgress(int id, bool inProgress) => s.run('setInProgress', () {
        writes.add('progress:$id');
        return CalendarTask.fromJson(taskJson(id, 'x', status: 'in_progress'));
      });

  @override
  Future<void> taskAction(int id, String action) => s.run('taskAction', () => writes.add('$action:$id'));

  @override
  Future<void> deleteTask(int id) => s.run('deleteTask', () => writes.add('delete:$id'));
}

class FakeReports implements ReportsRepository {
  FakeReports(this.s, {this.emptyYear = false});

  final Script s;
  bool emptyYear;
  final exports = <String>[];
  final reviewed = <String>[];

  static DownloadedFile file(String name, String mime) => DownloadedFile(name: name, mimeType: mime, bytes: Uint8List.fromList(utf8.encode('﻿القسم,البند,القيمة\n')));

  @override
  Future<MonthlyReport> monthly(int year, int month) => s.run('monthly', () => MonthlyReport.fromJson(monthlyReportJson()));
  @override
  Future<AnnualReport> annual(int year) => s.run('annual', () => AnnualReport.fromJson(annualJson(empty: emptyYear)));
  @override
  Future<FinancialReport> financial(int year, int month, String scope) => s.run('financial', () => FinancialReport.fromJson(financialJson()));
  @override
  Future<DownloadedFile> monthlyCsv(int year, int month) => s.run('monthlyCsv', () => file('monthly-report.csv', 'text/csv'));
  @override
  Future<DownloadedFile> export({required String format, required String scope, required String range, DateTime? from, DateTime? to}) => s.run('export', () {
        exports.add('$format:$scope:$range');
        return file('finance-$scope.$format', format == 'pdf' ? 'application/pdf' : 'application/octet-stream');
      });
  @override
  Future<List<String>> reviewedMonths() => s.run('reviewedMonths', () => reviewed);
  @override
  Future<void> completeReview(int year, int month) => s.run('completeReview', () => reviewed.add('$year-${month.toString().padLeft(2, '0')}'));
}

class FakeFiles implements FileActions {
  final actions = <String>[];

  @override
  Future<String> stash(DownloadedFile file) async {
    actions.add('stash:${file.name}');
    return file.name;
  }

  @override
  Future<void> share(String name, String mimeType, {required String title}) async => actions.add('share:$name');

  @override
  Future<bool> open(String name, String mimeType) async {
    actions.add('open:$name');
    return false;
  }

  @override
  Future<String> saveToDownloads(String name, String mimeType) async {
    actions.add('save:$name');
    return 'Download/$name';
  }

  /// The file the next pick returns (null = the user cancels).
  PickedFile? nextPick;

  @override
  Future<PickedFile?> pick({List<String> types = const ['*/*'], int? maxSide, int? maxBytes}) async {
    actions.add('pick:${types.join(',')}');
    return nextPick;
  }

  @override
  Future<bool> openUrl(String url) async {
    actions.add('url:$url');
    return true;
  }

  @override
  Future<void> shareText(String text, {required String title}) async => actions.add('shareText:$text');
}

/// The demo app (sign-in, wallets, categories) with P3 answered by the fakes above.
class P3Repos {
  P3Repos({bool emptyBudget = false}) {
    final d = demoRepos();
    planning = FakePlanning(script, empty: emptyBudget);
    salary = FakeSalary(script);
    calendar = FakeCalendar(script);
    reports = FakeReports(script);
    repos = AppRepositories(
      auth: d.auth,
      dashboard: d.dashboard,
      transactions: d.transactions,
      onboarding: d.onboarding,
      notifications: d.notifications,
      wallets: d.wallets,
      writes: d.writes,
      search: d.search,
      settlements: d.settlements,
      cards: d.cards,
      installments: d.installments,
      associations: d.associations,
      recurring: d.recurring,
      planning: planning,
      salary: salary,
      calendar: calendar,
      reports: reports,
    );
  }

  final script = Script();
  late final FakePlanning planning;
  late final FakeSalary salary;
  late final FakeCalendar calendar;
  late final FakeReports reports;
  late final AppRepositories repos;
}
