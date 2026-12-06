@Tags(['api'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/cookie_store.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/data/auth/auth_repository.dart';
import 'package:mally/data/calendar/calendar_repository.dart';
import 'package:mally/data/salary/salary_repository.dart';
import 'package:mally/data/wallets/wallets_repository.dart';

/// P3 against the real local API (development account, local database only):
/// budgets reflect the month's expenses, income plans vs income recorded, the
/// salary planner (deductions never counted twice), the calendar and tasks,
/// reports that agree with the dashboard, and the exported files.
///   flutter test test/api
final apiBase = Uri.parse(Platform.environment['MALLY_TEST_API'] ?? 'http://127.0.0.1:4000');

Future<bool> apiReachable() async {
  try {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    final res = await (await client.getUrl(apiBase.replace(path: '/api/health'))).close();
    client.close(force: true);
    return res.statusCode == 200;
  } catch (_) {
    return false;
  }
}

Future<AppRepositories> signedIn() async {
  final repos = AppRepositories.api(baseUrl: apiBase, persistence: MemoryCookiePersistence());
  final result = await repos.auth.signIn(email: 'flutter.dev@mally.test', password: 'FlutterDev2026');
  expect(result, isA<SignedIn>());
  return repos;
}

Money sum(Iterable<Money> xs) => xs.fold(Money.zero, (a, b) => a + b);

void main() {
  late bool up;
  setUpAll(() async => up = await apiReachable());
  final now = DateTime.now();

  test('budgets: the month\'s actual spending is the expenses recorded; a month budget is set, evaluated and removed', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final b = await repos.planning.budget(now.year, now.month);
    final report = await repos.reports.monthly(now.year, now.month);
    // Every expense of the month is in one category: budgeted + unbudgeted spending = the month's expenses.
    expect(b.totals.totalActual + b.totals.unbudgetedActual, report.expenses);
    expect(sum(b.lines.map((l) => l.actual)), report.expenses);

    final line = b.lines.firstWhere((l) => l.budget == null && !l.archived && l.actual.isPositive);
    final limit = line.actual + Money.parse('1.00'); // just above: near_limit (≥ 80 %)
    final set = await repos.planning.setBudget(line.categoryId, year: now.year, month: now.month, scope: 'month', amount: limit.toString());
    final after = set.lines.firstWhere((l) => l.categoryId == line.categoryId);
    expect(after.budget, limit);
    expect(after.budgetSource, 'month');
    expect(after.remaining, Money.parse('1.00'));
    expect(after.status, 'near_limit');
    expect(set.totals.totalBudget, sum([for (final l in set.lines) ?l.budget]));
    expect(set.totals.totalActual + set.totals.unbudgetedActual, report.expenses);

    final over = await repos.planning.setBudget(line.categoryId, year: now.year, month: now.month, scope: 'month', amount: '1.00');
    expect(over.lines.firstWhere((l) => l.categoryId == line.categoryId).status, 'over_budget');
    expect(over.totals.overBudgetCount, greaterThanOrEqualTo(1));

    final removed = await repos.planning.setBudget(line.categoryId, year: now.year, month: now.month, scope: 'month', amount: null);
    expect(removed.lines.firstWhere((l) => l.categoryId == line.categoryId).budget, isNull);
    await expectLater(repos.planning.setBudget(line.categoryId, year: now.year, month: now.month, scope: 'month', amount: '-5'), throwsA(isA<WriteFailure>()));
  });

  test('income planning: expected vs the income recorded; a month and several months set, then removed', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final year = now.year + 2; // a year with no income: nothing recorded is touched
    final set = await repos.planning.setIncomePlan(year, 3, '12000.50');
    final march = set.months[2];
    expect(march.expected, Money.parse('12000.50'));
    expect(march.actual, Money.zero);
    expect(march.difference, Money.parse('-12000.50'));
    expect(march.status, 'below');
    final bulk = await repos.planning.setIncomePlans(year, {4: '1000.00', 5: '1000.00'});
    expect(bulk.totals.plannedMonths, 3);
    expect(bulk.totals.expectedTotal, Money.parse('14000.50'));
    for (final m in [3, 4, 5]) {
      await repos.planning.setIncomePlan(year, m, null);
    }
    expect((await repos.planning.incomePlan(year)).totals.plannedMonths, 0);
    // The current year's actual income is the income recorded (the monthly report's figure).
    final thisYear = await repos.planning.incomePlan(now.year);
    expect(thisYear.months[now.month - 1].actual, (await repos.reports.monthly(now.year, now.month)).income);
  });

  test('salary planner: deductions are counted once (a linked recurring one is not added again), paid and undone', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final plan0 = await repos.salary.plan(now.year, now.month);
    // A fixed deduction from every payment, and one linked to a recurring expense.
    final recurring = plan0.recurring.where((r) => r.deductionId == null && r.status == 'active').firstOrNull;
    await repos.salary.createDeduction(DeductionDraft(name: 'اختبار ادخار', kind: 'fixed', amount: '500.00', percent: null, timing: 'every_payment', dayOfMonth: null, intervalMonths: 1, startDate: DateTime(now.year, now.month, 1), endDate: null, active: true, action: 'none', walletId: null, categoryId: null, toWalletId: null, debtId: null, recurringId: null, notes: ''));
    if (recurring != null) {
      await repos.salary.createDeduction(DeductionDraft(name: 'اختبار مرتبط', kind: 'fixed', amount: null, percent: null, timing: 'every_payment', dayOfMonth: null, intervalMonths: 1, startDate: DateTime(now.year, now.month, 1), endDate: null, active: true, action: 'none', walletId: null, categoryId: null, toWalletId: null, debtId: null, recurringId: recurring.id, notes: ''));
    }
    final plan = await repos.salary.plan(now.year, now.month);
    final mine = [for (final d in plan.deductions) if (d.name.startsWith('اختبار ')) d];
    try {
      for (final p in plan.payments) {
        // The totals are the sums of their lines (skipped ones out).
        expect(p.totals.deductions, sum([for (final l in p.deductions) if (l.status != 'skipped') l.paidAmount ?? l.amount ?? Money.zero]));
        expect(p.totals.planned, p.totals.deductions + p.totals.obligations);
        expect(p.deductions.where((l) => l.name == 'اختبار ادخار').single.amount, Money.parse('500.00'));
        if (recurring != null) {
          // The linked recurring expense appears once: as the deduction, never also as an obligation.
          final linked = [...p.deductions, ...p.obligations].where((l) => l.recurringId == recurring.id);
          expect(linked.length, lessThanOrEqualTo(1));
          expect(p.obligations.where((l) => l.recurringId == recurring.id), isEmpty);
        }
      }
      expect(plan.totals.planned, sum(plan.payments.map((p) => p.totals.planned)));

      // Paid (set aside: no transaction), then undone.
      final saving = mine.firstWhere((d) => d.name == 'اختبار ادخار');
      final line = plan.payments.first.deductions.firstWhere((l) => l.deductionId == saving.id);
      await repos.salary.payDeduction(saving.id, dueDate: line.dueDate, date: DateTime(now.year, now.month, now.day), amount: '500.00');
      final paid = (await repos.salary.plan(now.year, now.month)).payments.first.deductions.firstWhere((l) => l.deductionId == saving.id);
      expect(paid.status, 'paid');
      expect(paid.hasTransaction, isFalse);
      await repos.salary.undoDeductionPayment(saving.id, line.dueDate);
      // Refused: no name.
      await expectLater(
        repos.salary.createDeduction(DeductionDraft(name: ' ', kind: 'fixed', amount: '1.00', percent: null, timing: 'every_payment', dayOfMonth: null, intervalMonths: 1, startDate: now, endDate: null, active: true, action: 'none', walletId: null, categoryId: null, toWalletId: null, debtId: null, recurringId: null, notes: '')),
        throwsA(isA<WriteFailure>().having((e) => e.fields.containsKey('name'), 'name field', isTrue)),
      );
    } finally {
      for (final d in mine) {
        await repos.salary.deleteDeduction(d.id);
      }
    }
    expect((await repos.salary.plan(now.year, now.month)).deductions.where((d) => d.name.startsWith('اختبار ')), isEmpty);
  });

  test('salary planner: the schedule preview on the phone gives the server\'s own payment dates', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final plan = await repos.salary.plan(now.year, now.month);
    final s = plan.schedule;
    final first = DateTime(now.year, now.month, 1);
    final last = DateTime(now.year, now.month + 1, 0);
    final preview = scheduledPayments(frequency: s.frequency, anchorDate: s.anchorDate, days: [for (final x in s.slots) x.day], from: first, to: last);
    expect(preview, [for (final p in plan.payments) if (!p.fromEarlierSchedule) p.scheduledDate]);
    for (final p in plan.payments) {
      if (!p.dateOverridden) expect(p.expectedDate, adjustForWeekend(p.scheduledDate, s.weekendRule, s.weekendDays));
    }
  });

  test('salary planner: an income already recorded is linked to a payment instead of recorded twice, then unlinked', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final plan = await repos.salary.plan(now.year, now.month);
    final candidate = plan.incomeCandidates.firstOrNull;
    if (candidate == null || plan.payments.isEmpty) return markTestSkipped('no salary income to link this month');
    final payment = plan.payments.first;
    await repos.salary.linkIncome(payment.scheduledDate, candidate.id);
    final linked = (await repos.salary.plan(now.year, now.month)).payments.first;
    expect(linked.receipts.map((r) => r.incomeTransactionId), contains(candidate.id));
    expect(linked.received, payment.received + candidate.amount);
    await repos.salary.unlinkReceipt(payment.scheduledDate, candidate.id);
    expect((await repos.salary.plan(now.year, now.month)).payments.first.received, payment.received);
  });

  test('calendar: the range\'s events and per-currency totals; filters by type and status; too long a range is refused', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final from = DateTime(now.year, now.month, 1);
    final to = DateTime(now.year, now.month + 1, 0);
    final all = await repos.calendar.range(from, to);
    for (final e in all.events) {
      expect(e.date.isBefore(from) || e.date.isAfter(to), isFalse);
    }
    for (final s in all.summary) {
      Money total(String flow) => sum([for (final e in all.events) if (e.currency == s.currency && e.flow == flow && e.amount != null) e.amount!]);
      expect(s.income, total('income'));
      expect(s.expense, total('expense'));
    }
    final recurring = await repos.calendar.range(from, to, types: ['recurring']);
    expect(recurring.events.every((e) => e.type == 'recurring'), isTrue);
    final done = await repos.calendar.range(from, to, status: 'done');
    expect(done.events.every((e) => e.isDone), isTrue);
    await expectLater(repos.calendar.range(from, DateTime(now.year, now.month + 5, 1)), throwsA(isA<WriteFailure>()));
  });

  test('tasks: created (weekly), in the calendar, edited, started, completed (the next one comes), deleted', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final day = DateTime(now.year, now.month, now.day + 2);
    TaskDraft draft(String title, {String? time}) => TaskDraft(title: title, description: 'وصف', date: day, time: time, deadline: null, category: 'call', priority: 'high', recurrence: 'weekly', recurrenceUntil: null, linkType: null, linkId: null, remind: true);
    final task = await repos.calendar.createTask(draft('اختبار مهمة'));
    final created = <int>{task.id};
    try {
      expect(task.state, 'soon');
      expect((await repos.calendar.tasks('upcoming')).tasks.map((t) => t.id), contains(task.id));
      final events = await repos.calendar.range(day, day, types: ['tasks']);
      expect(events.events.where((e) => e.source == 'task' && e.name == 'اختبار مهمة'), isNotEmpty);
      final edited = await repos.calendar.updateTask(task.id, draft('اختبار مهمة ٢', time: '14:30'));
      expect(edited.time, '14:30');
      expect((await repos.calendar.setInProgress(task.id, true)).status, 'in_progress');
      await repos.calendar.taskAction(task.id, 'complete');
      final upcoming = (await repos.calendar.tasks('upcoming')).tasks.where((t) => t.title == 'اختبار مهمة ٢');
      created.addAll(upcoming.map((t) => t.id));
      expect(upcoming.single.date, DateTime(day.year, day.month, day.day + 7));
      await expectLater(repos.calendar.createTask(TaskDraft(title: 'x', description: '', date: day, time: null, deadline: DateTime(day.year, day.month, day.day - 1), category: 'other', priority: 'low', recurrence: 'none', recurrenceUntil: null, linkType: null, linkId: null, remind: false)), throwsA(isA<WriteFailure>()));
    } finally {
      for (final id in created) {
        await repos.calendar.deleteTask(id);
      }
    }
  });

  test('reports: the monthly report is the dashboard\'s figures; the annual report\'s month is the monthly; the cash flow reconciles', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final dash = await repos.dashboard.fetchOverview(year: now.year, month: now.month);
    final monthly = await repos.reports.monthly(now.year, now.month);
    expect(monthly.income, dash.monthlyIncome);
    expect(monthly.expenses, dash.monthlyExpenses);
    expect(monthly.net, dash.net);
    expect(monthly.m('totalWalletBalance'), dash.totalWalletBalance);
    expect(monthly.m('creditCardDebt'), dash.creditCardDebt);
    expect(monthly.m('netFinancialPosition'), monthly.m('totalAssets') - monthly.m('totalLiabilities'));
    final annual = await repos.reports.annual(now.year);
    expect(annual.months[now.month - 1].income, monthly.income);
    expect(annual.months[now.month - 1].expenses, monthly.expenses);
    expect(annual.totals.income, sum(annual.months.map((m) => m.income)));
    final financial = await repos.reports.financial(now.year, now.month, 'month');
    expect(financial.reconciliationDifference, Money.zero);
    expect(financial.accrualTotal, monthly.expenses);
    expect(financial.headline.income, monthly.income);
    final year = await repos.reports.financial(now.year, now.month, 'year');
    expect(year.accrualTotal, annual.totals.expenses);
  });

  test('export: the monthly report\'s CSV (UTF-8 with BOM, named); an export is a real file or the plan\'s limit, said by the server', () async {
    if (!up) return markTestSkipped('no local API');
    final repos = await signedIn();
    final csv = await repos.reports.monthlyCsv(now.year, now.month);
    expect(csv.name, 'monthly-report-${now.year}-${now.month.toString().padLeft(2, '0')}.csv');
    expect(csv.mimeType, 'text/csv');
    expect(csv.bytes.take(3), [0xEF, 0xBB, 0xBF]);
    try {
      final xlsx = await repos.reports.export(format: 'xlsx', scope: 'transactions', range: 'this_month');
      expect(xlsx.name, endsWith('.xlsx'));
      expect(xlsx.bytes.take(2), [0x50, 0x4B]); // a ZIP container
    } on WriteFailure catch (e) {
      expect(e.rule, 'PLAN_LIMIT', reason: 'the free plan allows 3 exports a month');
      expect(e.message, contains('حد الخطة'));
    }
    await expectLater(repos.reports.export(format: 'xlsx', scope: 'everything', range: 'custom'), throwsA(isA<WriteFailure>()));
  });
}
