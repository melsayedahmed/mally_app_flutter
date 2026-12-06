import 'package:flutter_test/flutter_test.dart';
import 'package:mally/core/api/api_client.dart';
import 'package:mally/core/api/json.dart';
import 'package:mally/core/money/money.dart';
import 'package:mally/data/calendar/calendar_repository.dart';
import 'package:mally/data/planning/planning_repository.dart';
import 'package:mally/data/reports/reports_repository.dart';
import 'package:mally/data/salary/salary_repository.dart';
import 'package:mally/features/calendar/calendar_screen.dart';

import 'p3_fakes.dart';

/// The little P3 computes on the phone — the salary schedule's preview (the
/// shared engine's scheduledPayments / adjustForWeekend, ported), the
/// calendar's ranges — and reading every P3 answer exactly (money as Decimal).
void main() {
  String d(DateTime x) => isoDay(x);

  group('salary schedule preview (shared salary/schedule.ts)', () {
    test('day 31 falls on each month\'s last day: Feb 28, Feb 29 in a leap year, Apr 30', () {
      final dates = scheduledPayments(frequency: 'monthly', anchorDate: DateTime(2000), days: [31], from: DateTime(2027, 1, 1), to: DateTime(2027, 4, 30));
      expect(dates.map(d), ['2027-01-31', '2027-02-28', '2027-03-31', '2027-04-30']);
      expect(d(dayOfMonthDate(2028, 2, 31)), '2028-02-29');
    });

    test('twice a month, sorted; nothing before the first expected date', () {
      final dates = scheduledPayments(frequency: 'semi_monthly', anchorDate: DateTime(2027, 1, 10), days: [1, 16], from: DateTime(2027, 1, 1), to: DateTime(2027, 2, 28));
      expect(dates.map(d), ['2027-01-16', '2027-02-01', '2027-02-16']);
    });

    test('weekly and every two weeks repeat from the anchor (the next one on or after "from")', () {
      expect(scheduledPayments(frequency: 'weekly', anchorDate: DateTime(2027, 1, 7), days: [null], from: DateTime(2027, 1, 10), to: DateTime(2027, 1, 31)).map(d), ['2027-01-14', '2027-01-21', '2027-01-28']);
      expect(scheduledPayments(frequency: 'biweekly', anchorDate: DateTime(2027, 1, 7), days: [null], from: DateTime(2027, 1, 8), to: DateTime(2027, 2, 28)).map(d), ['2027-01-21', '2027-02-04', '2027-02-18']);
    });

    test('weekends: Friday and Saturday move to Thursday (previous) or Sunday (next); "none" stays', () {
      final friday = DateTime(2027, 1, 1); // a Friday
      expect(jsWeekday(friday), 5);
      expect(d(adjustForWeekend(friday, 'previous', [5, 6])), '2026-12-31');
      expect(d(adjustForWeekend(friday, 'next', [5, 6])), '2027-01-03');
      expect(d(adjustForWeekend(friday, 'none', [5, 6])), '2027-01-01');
      expect(d(adjustForWeekend(friday, 'next', [0, 1, 2, 3, 4, 5, 6])), '2027-01-01', reason: 'every day a weekend: no move');
    });

    test('the draft sends days only for month-day schedules and amounts only per payment', () {
      final weekly = SalaryScheduleDraft(frequency: 'weekly', anchorDate: DateTime(2027, 1, 7), slots: [(15, '5000.00')], amountSource: 'income_plan', weekendRule: 'none', weekendDays: [5, 6], associationTiming: 'first_payment', incomeSourceId: null, walletId: null).toJson();
      expect(weekly['slots'], [
        {'day': null, 'amount': null},
      ]);
    });
  });

  group('calendar ranges', () {
    test('a month grid is whole weeks from Saturday, within the server\'s 100 days', () {
      for (final anchor in [DateTime(2026, 12, 6), DateTime(2027, 2, 1), DateTime(2027, 5, 31)]) {
        final (from, to) = calendarRange('month', anchor);
        expect(from.weekday, DateTime.saturday);
        expect(to.weekday, DateTime.friday);
        expect(from.isAfter(DateTime(anchor.year, anchor.month, 1)), isFalse);
        expect(to.isBefore(DateTime(anchor.year, anchor.month + 1, 0)), isFalse);
        expect(to.difference(from).inDays, lessThan(calendarMaxDays));
      }
    });

    test('a week is Saturday to Friday; the list is 30 days from the day shown', () {
      final (wf, wt) = calendarRange('week', DateTime(2026, 12, 9)); // a Wednesday
      expect([d(wf), d(wt)], ['2026-12-05', '2026-12-11']);
      final (af, at) = calendarRange('agenda', DateTime(2026, 12, 9));
      expect([d(af), d(at)], ['2026-12-09', '2027-01-07']);
    });
  });

  group('reading the server', () {
    test('a file\'s name from Content-Disposition (UTF-8 first)', () {
      expect(ApiClient.fileNameOf('attachment; filename="a.csv"; filename*=UTF-8\'\'%D8%AA%D9%82%D8%B1%D9%8A%D8%B1.csv'), 'تقرير.csv');
      expect(ApiClient.fileNameOf('attachment; filename="monthly-report-2026-12.csv"'), 'monthly-report-2026-12.csv');
      expect(ApiClient.fileNameOf(null), isNull);
    });

    test('budgets: exact amounts, nulls kept as "no budget", the statuses as sent', () {
      final b = MonthlyBudget.fromJson(budgetJson());
      expect(b.lines.first.remaining, Money.parse('-250.50'));
      expect(b.lines.last.budget, isNull);
      expect(b.lines.last.usagePercent, isNull);
      expect(b.totals.totalActual + b.totals.unbudgetedActual, Money.parse('2200.50'));
      expect(b.otherCurrencies.single.currency, 'USD');
    });

    test('salary plan: unknown amounts stay unknown (never 0); totals as computed by the server', () {
      final p = SalaryPlan.fromJson(salaryPlanJson());
      final variable = p.payments.first.deductions.firstWhere((l) => l.status == 'needs_amount');
      expect(variable.amount, isNull);
      expect(p.payments.first.totals.hasUnknown, isTrue);
      expect(p.payments.first.deductions.first.hasTransaction, isTrue);
      expect(p.next!.daysUntil, 3);
    });

    test('calendar, tasks and reports read every field', () {
      final c = CalendarRange.fromJson(calendarJson(DateTime(2000), DateTime(2100)));
      expect(c.events.where((e) => e.source == 'task').single.amount, isNull);
      expect(c.overdueBefore.single.status, 'overdue');
      final t = CalendarTask.fromJson(taskJson(1, 'x', status: 'in_progress'));
      expect(t.isOpen, isTrue);
      final m = MonthlyReport.fromJson(monthlyReportJson());
      expect(m.m('netFinancialPosition'), m.m('totalAssets') - m.m('totalLiabilities'));
      final f = FinancialReport.fromJson(financialJson());
      expect(f.reconciliationDifference.isZero, isTrue);
      expect(f.headline.of('income') - f.previous!.of('income'), Money.parse('2000.00'));
      final a = AnnualReport.fromJson(annualJson());
      expect(a.months.where((x) => !x.quiet).length, a.activeMonths);
    });
  });
}
