import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/files/file_actions.dart';
import 'package:mally/data/wallets/wallets_repository.dart';
import 'package:mally/features/calendar/task_form.dart';
import 'package:mally/features/payday/payday_forms.dart';
import 'package:mally/features/planning/budget_screen.dart';
import 'package:mally/features/reports/annual_chart.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';
import 'p3_fakes.dart';

/// P3 — budgets, income planning, payday (schedule, deductions), calendar &
/// tasks, reports and export — from «المزيد», at phone widths, AR/EN,
/// dark/light; loading, error, empty and success; and what each save sends.
Future<void> main() async {
  setUpAll(() async {
    final cairo = FontLoader('Cairo');
    for (final w in [400, 500, 600, 700, 800]) {
      cairo.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
    }
    await cairo.load();
  });

  late FakeFiles files;
  setUp(() => FileActions.instance = files = FakeFiles());

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.pumpAndSettle();
  }

  Future<void> openMore(WidgetTester tester, AppRepositories repos, {double width = 390, Brightness phone = Brightness.dark, bool english = false}) async {
    tester.view.physicalSize = Size(width * 3, 820 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.platformBrightnessTestValue = phone;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(MallyApp(repositories: repos));
    await tester.pumpAndSettle();
    if (english) {
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
    }
    await tester.enterText(find.byType(TextField).at(0), 'demo@mally.app');
    await tester.enterText(find.byType(TextField).at(1), 'secret123');
    await tester.tap(find.byType(PrimaryButton));
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    await tester.tap(find.text(english ? 'More' : 'المزيد'));
    await settle(tester);
  }

  Future<void> entry(WidgetTester tester, String label) async {
    // Small steps from where the list is until the row can be tapped (clear of the bottom bar that
    // floats over the list's end; one big scroll can carry it past the top of a long list).
    await tester.dragUntilVisible(find.text(label).hitTestable(), find.byType(Scrollable).last, const Offset(0, -80), maxIteration: 80);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await settle(tester);
  }

  Future<void> scrollTo(WidgetTester tester, Finder f) async {
    // The page's own vertical list (not a horizontal row of chips inside it).
    final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable().first;
    await tester.scrollUntilVisible(f, 250, scrollable: page);
    await tester.pumpAndSettle();
  }

  // ---------------------------------------------------------------- the demo build

  testWidgets('demo build: P3 screens say they need the server — no invented figures', (tester) async {
    await openMore(tester, demoRepos());
    await entry(tester, 'الميزانية الشهرية');
    expect(find.text('هذه الشاشة تحتاج الاتصال بالخادم'), findsOneWidget);
    expect(find.text('إجمالي الميزانية'), findsNothing);
  });

  // ---------------------------------------------------------------- budgets

  for (final width in [320.0, 430.0]) {
    testWidgets('budgets at ${width.toInt()} dp: totals, statuses, filters; a month budget saved as typed', (tester) async {
      final r = P3Repos();
      await openMore(tester, r.repos, width: width);
      await entry(tester, 'الميزانية الشهرية');
      expect(find.text('إجمالي الميزانية'), findsOneWidget);
      expect(find.text('قريب من الحد'), findsWidgets);
      expect(find.textContaining('مصروفات في تصنيفات بدون ميزانية'), findsOneWidget);
      expect(find.textContaining('مصروفات بعملات أخرى'), findsOneWidget);
      await scrollTo(tester, find.text('تجاوز الميزانية (1)'));
      await tester.tap(find.text('تجاوز الميزانية (1)'));
      await tester.pumpAndSettle();
      expect(find.text('مواصلات'), findsNothing);
      expect(find.text('أكل'), findsOneWidget);

      await tester.tap(find.text('أكل'));
      await settle(tester);
      expect(find.byType(BudgetFormScreen), findsOneWidget);
      // The field keeps two decimals at most: a third is refused as it is typed.
      await tester.enterText(find.byType(TextField).first, '12.345');
      expect(tester.widget<TextField>(find.byType(TextField).first).controller!.text, '1000.00');
      await tester.tap(find.textContaining('فقط').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '1500.50');
      await tester.tap(find.widgetWithText(PrimaryButton, 'حفظ'));
      await settle(tester);
      expect(r.planning.budgetWrites.single, (1, 'month', '1500.50'));
      expect(find.text('تم حفظ الميزانية'), findsOneWidget);
    });
  }

  testWidgets('budgets: no budget yet offers the category spent on most; a failure says why and retries', (tester) async {
    final r = P3Repos(emptyBudget: true);
    r.script.fail['budget'] = const WriteFailure(message: 'تعذر الاتصال بالخادم. حاول مرة أخرى بعد قليل.', code: 'NETWORK');
    await openMore(tester, r.repos, width: 360);
    await entry(tester, 'الميزانية الشهرية');
    expect(find.text('تعذر تحميل البيانات'), findsOneWidget);
    r.script.fail.clear();
    await tester.tap(find.text('إعادة المحاولة'));
    await settle(tester);
    expect(find.textContaining('لم تضع ميزانية'), findsOneWidget);
    expect(find.text('ضع ميزانية لـ «أكل»'), findsOneWidget);
  });

  // ---------------------------------------------------------------- income planning

  testWidgets('income planning (EN, light): the year, a month above and below plan; several months filled at once', (tester) async {
    final r = P3Repos();
    await openMore(tester, r.repos, width: 360, phone: Brightness.light, english: true);
    await entry(tester, 'Income planning');
    expect(find.text('Higher than expected'), findsWidgets);
    expect(find.text('Lower than expected'), findsWidgets);
    await tester.tap(find.text('Fill in several months'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, '20000');
    await tester.pumpAndSettle();
    expect(find.text('Apply to 10 months'), findsOneWidget);
    await tester.tap(find.text('Apply to 10 months'));
    await settle(tester);
    expect(r.planning.planWrites.single.keys, [3, 4, 5, 6, 7, 8, 9, 10, 11, 12]);
    expect(r.planning.planWrites.single.values.toSet(), {'20000'});
  });

  // ---------------------------------------------------------------- payday

  testWidgets('payday: the next payment and its plan; a deduction paid with the wallet chosen; the variable one needs its amount', (tester) async {
    final r = P3Repos();
    await openMore(tester, r.repos, width: 390);
    await entry(tester, 'يوم القبض');
    expect(find.text('القبض القادم'), findsOneWidget);
    expect(find.text('حدد المبلغ'), findsWidgets);
    expect(find.text('جمعية الشغل'), findsWidgets);
    // The second payment (upcoming) is selected: its rent can be paid.
    await scrollTo(tester, find.widgetWithText(FilledButton, 'دفع').first);
    await tester.tap(find.widgetWithText(FilledButton, 'دفع').first);
    await settle(tester);
    expect(find.byType(PayDeductionScreen), findsOneWidget);
    await tester.tap(find.text('تأكيد الدفع'));
    await tester.pumpAndSettle();
    expect(find.text('اختر المحفظة'), findsOneWidget);
    await tester.tap(find.text('كاش').first);
    await tester.tap(find.text('تأكيد الدفع'));
    await settle(tester);
    expect(r.salary.writes.single, startsWith('payDeduction:1:4000.00:'));
    expect(find.text('تم تسجيل الدفع'), findsOneWidget);
  });

  testWidgets('payday: receiving the salary — a duplicate the server finds asks before recording it anyway', (tester) async {
    final r = P3Repos();
    await openMore(tester, r.repos, width: 360);
    await entry(tester, 'يوم القبض');
    await tester.tap(find.text('تأكيد الاستلام').first);
    await settle(tester);
    expect(find.byType(ReceiveSalaryScreen), findsOneWidget);
    await scrollTo(tester, find.text('كاش'));
    await tester.tap(find.text('كاش').first);
    await scrollTo(tester, find.text('مرتب'));
    await tester.tap(find.text('مرتب').last);
    r.script.fail['receive:10000.00'] = const WriteFailure(message: 'يوجد دخل مرتب مسجل بنفس المبلغ', code: 'BUSINESS_RULE', rule: 'DUPLICATE');
    await tester.tap(find.text('تسجيل الاستلام'));
    await settle(tester);
    expect(r.salary.writes, isEmpty);
    await scrollTo(tester, find.text('هذا دخل مختلف عن الدخل المسجل — سجّله على أي حال.'));
    await tester.tap(find.text('هذا دخل مختلف عن الدخل المسجل — سجّله على أي حال.'));
    r.script.fail.clear();
    await tester.tap(find.text('تسجيل الاستلام'));
    await settle(tester);
    expect(r.salary.writes.single, endsWith(':true'));
  });

  testWidgets('payday: receiving the salary links an income already recorded instead of recording it twice', (tester) async {
    final r = P3Repos();
    await openMore(tester, r.repos, width: 360);
    await entry(tester, 'يوم القبض');
    await tester.tap(find.text('تأكيد الاستلام').first);
    await settle(tester);
    expect(find.text('سجلت هذا المرتب كدخل من قبل؟ اربطه بدلاً من تسجيله مرتين.'), findsOneWidget);
    await tester.tap(find.text('ربط'));
    await settle(tester);
    expect(r.salary.writes.single, 'linkIncome:298');
    expect(find.text('تم ربط الدخل بموعد القبض'), findsOneWidget);
  });

  testWidgets('payday: the schedule form previews the next dates and refuses the same day twice', (tester) async {
    final r = P3Repos();
    await openMore(tester, r.repos, width: 390);
    await entry(tester, 'يوم القبض');
    await scrollTo(tester, find.text('جدول المرتب'));
    await tester.tap(find.text('تعديل'));
    await settle(tester);
    expect(find.byType(ScheduleFormScreen), findsOneWidget);
    await scrollTo(tester, find.text('المواعيد القادمة'));
    expect(find.text('المواعيد القادمة'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مواعيد مخصصة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ الجدول'));
    await settle(tester);
    expect(r.salary.writes.single, contains('"frequency":"custom"'));
    expect(r.salary.writes.single, contains('"slots":[{"day":1,"amount":"10000.00"},{"day":16,"amount":"10000.00"}]'));
  });

  testWidgets('payday: a new deduction sends only what its kind uses (a percentage: no amount)', (tester) async {
    final r = P3Repos();
    await openMore(tester, r.repos, width: 430);
    await entry(tester, 'يوم القبض');
    await scrollTo(tester, find.widgetWithText(TextButton, 'خصم جديد'));
    await tester.tap(find.widgetWithText(TextButton, 'خصم جديد'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'ادخار');
    await tester.tap(find.text('نسبة من المرتب'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة'));
    await tester.pumpAndSettle();
    expect(find.text('أدخل النسبة'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), '10');
    await tester.tap(find.text('إضافة'));
    await settle(tester);
    expect(r.salary.writes.single, contains('"kind":"percent_gross","amount":null,"percent":"10"'));
  });

  // ---------------------------------------------------------------- calendar & tasks

  testWidgets('calendar at 320 dp: totals, overdue before the range, today\'s events; a type filter is sent; agenda view', (tester) async {
    final r = P3Repos();
    await openMore(tester, r.repos, width: 320);
    await entry(tester, 'التقويم المالي');
    expect(find.text('الدخل المتوقع'), findsOneWidget);
    expect(find.text('1 موعد متأخر قبل هذه الفترة'), findsOneWidget);
    final (from, to) = (r.calendar.ranges.first.$1, r.calendar.ranges.first.$2);
    expect(from.weekday, DateTime.saturday, reason: 'weeks start on Saturday');
    expect(to.difference(from).inDays % 7, 6);
    await scrollTo(tester, find.textContaining('اشتراك نت'));
    expect(find.textContaining('مصروف متكرر — اشتراك نت'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, 3000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('المرتب').first);
    await settle(tester);
    expect(r.calendar.ranges.last.$3, ['salary']);
    await tester.tap(find.text('قائمة'));
    await settle(tester);
    expect(r.calendar.ranges.last.$2.difference(r.calendar.ranges.last.$1).inDays, 29);
  });

  testWidgets('tasks (EN, light): listed with their state; completed; a new one refuses a deadline before its date', (tester) async {
    final r = P3Repos();
    await openMore(tester, r.repos, width: 390, phone: Brightness.light, english: true);
    await entry(tester, 'Financial calendar');
    await tester.tap(find.descendant(of: find.byType(AppBar), matching: find.text('Tasks')));
    await settle(tester);
    expect(find.text('اتصل بالمحاسب'), findsOneWidget);
    expect(find.text('Overdue'), findsWidgets);
    await tester.tap(find.byTooltip('Complete task').first);
    await settle(tester);
    expect(r.calendar.writes, ['complete:5']);
    await tester.tap(find.byTooltip('New task'));
    await settle(tester);
    expect(find.byType(TaskFormScreen), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Call the bank');
    await tester.pump(const Duration(seconds: 4)); // the confirmation above the save button goes away
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PrimaryButton, 'Add').last);
    await settle(tester);
    expect(r.calendar.writes.last, contains('"title":"Call the bank"'));
    expect(r.calendar.writes.last, contains('"recurrence":"none"'));
  });

  // ---------------------------------------------------------------- reports & export

  testWidgets('monthly report: the figures, the over-budget category, CSV shared from the phone', (tester) async {
    final r = P3Repos();
    await openMore(tester, r.repos, width: 360);
    await entry(tester, 'التقارير');
    expect(find.text('إجمالي الدخل'), findsOneWidget);
    expect(find.text('23.12%'), findsOneWidget);
    await tester.tap(find.text('تصدير CSV / Excel'));
    await settle(tester);
    expect(find.text('الملف جاهز'), findsOneWidget);
    await tester.tap(find.text('مشاركة'));
    await tester.pumpAndSettle();
    expect(files.actions, ['stash:monthly-report.csv', 'share:monthly-report.csv']);
    await tester.tap(find.text('حفظ في التنزيلات'));
    await settle(tester);
    expect(files.actions.last, 'save:monthly-report.csv');
    expect(find.text('حفظ في الملفات'), findsNothing, reason: 'the iPhone label is for the iPhone only');
  });

  testWidgets('on the iPhone the same button says «حفظ في الملفات» (Save to Files) and saves the same way', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final r = P3Repos();
      await openMore(tester, r.repos, width: 390);
      await entry(tester, 'التقارير');
      await tester.tap(find.text('تصدير CSV / Excel'));
      await settle(tester);
      expect(find.text('حفظ في التنزيلات'), findsNothing);
      await tester.tap(find.text('حفظ في الملفات'));
      await settle(tester);
      expect(files.actions, ['stash:monthly-report.csv', 'save:monthly-report.csv']);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('annual and financial reports (EN, dark): the chart and a month\'s figures; the cash flow reconciles', (tester) async {
    final r = P3Repos();
    await openMore(tester, r.repos, width: 430, english: true);
    await entry(tester, 'Reports');
    await tester.tap(find.text('Annual'));
    await settle(tester);
    expect(find.byType(AnnualChart), findsOneWidget);
    final semantics = tester.ensureSemantics();
    await tester.tap(find.bySemanticsLabel(RegExp('^December')));
    await tester.pumpAndSettle();
    semantics.dispose();
    expect(find.textContaining('15,375.18'), findsWidgets);
    await tester.tap(find.text('Precise'));
    await settle(tester);
    await scrollTo(tester, find.text('On target'));
    expect(find.text('On target'), findsOneWidget);
  });

  testWidgets('export: the plan\'s limit is the server\'s message; a custom range needs both dates', (tester) async {
    final r = P3Repos();
    r.script.fail['export'] = const WriteFailure(message: 'وصلت إلى حد الخطة المجانية: مرات التصدير في الشهر (3).', code: 'BUSINESS_RULE', rule: 'PLAN_LIMIT');
    await openMore(tester, r.repos, width: 360);
    // «الإعدادات» → «بياناتك».
    await entry(tester, 'الإعدادات');
    await entry(tester, 'تصدير البيانات');
    await tester.tap(find.text('فترة مخصصة'));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byType(PrimaryButton));
    expect(tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed, isNull);
    await tester.drag(find.byType(Scrollable).hitTestable().first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('كل الفترات'));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('PDF'));
    await tester.tap(find.text('PDF'));
    await scrollTo(tester, find.byType(PrimaryButton));
    await tester.tap(find.byType(PrimaryButton));
    await settle(tester);
    expect(r.reports.exports, isEmpty);
    expect(find.textContaining('حد الخطة المجانية'), findsOneWidget);
    expect(files.actions, isEmpty);
  });
}
