import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mally/app/mally_app.dart';
import 'package:mally/app/repositories.dart';
import 'package:mally/core/api/cookie_store.dart';
import 'package:mally/core/files/file_actions.dart';
import 'package:mally/ui/widgets/form_controls.dart';
import 'package:material_ui/material_ui.dart';

/// P3 on the phone against the laptop's local API (`adb reverse tcp:4000 tcp:4000`),
/// development account of the local database only: budgets, income planning,
/// payday, calendar & a task (added, completed, deleted), the three reports,
/// and the monthly report's CSV kept and saved to Downloads by Android itself.
///   flutter test integration_test/p3_device_test.dart --flavor direct -d DEVICE_ID
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester tester, [int seconds = 3]) async {
    for (var i = 0; i < seconds * 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> waitFor(WidgetTester tester, Finder f, {int seconds = 10}) async {
    for (var i = 0; i < seconds * 4 && f.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(f, findsWidgets);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester, 2);
  }

  testWidgets('P3 on the real API: planning screens, a task, reports, a CSV saved to Downloads', (tester) async {
    tester.testTextInput.register();
    const persistence = SecureCookiePersistence();
    await persistence.write({});
    final repos = AppRepositories.api(persistence: persistence);
    await tester.pumpWidget(MallyApp(repositories: repos));
    await settle(tester);
    await tester.enterText(find.byType(TextField).at(0), 'flutter.dev@mally.test');
    await tester.enterText(find.byType(TextField).at(1), 'FlutterDev2026');
    await tester.tap(find.byType(PrimaryButton));
    await waitFor(tester, find.text('إجمالي أرصدة المحافظ'));
    await settle(tester, 2);

    Future<void> open(String label) async {
      await tester.tap(find.text('المزيد'));
      await settle(tester, 2);
      await tester.scrollUntilVisible(find.text(label), 200, scrollable: find.byType(Scrollable).last);
      if (find.text(label).hitTestable().evaluate().isEmpty) {
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -260));
        await settle(tester, 1);
      }
      await tester.tap(find.text(label));
      await settle(tester, 3);
    }

    // Budgets: the month's real spending.
    await open('الميزانية الشهرية');
    await waitFor(tester, find.text('إجمالي الميزانية'));
    expect(find.textContaining('أكل'), findsWidgets); // «ضع ميزانية لـ «أكل»»: the category spent on most
    await back(tester);

    // Income planning: twelve months.
    await open('تخطيط الدخل');
    await waitFor(tester, find.textContaining('الدخل المتوقع'));
    await back(tester);

    // Payday: the next payment and the plan.
    await open('يوم القبض');
    await waitFor(tester, find.text('القبض القادم'));
    expect(find.text('خطة القبض'), findsWidgets);
    await back(tester);

    // Calendar & tasks: a task added, completed, deleted.
    await open('التقويم المالي');
    await waitFor(tester, find.text('الدخل المتوقع'));
    await tester.tap(find.descendant(of: find.byType(AppBar), matching: find.text('المهام')));
    await settle(tester, 3);
    await tester.tap(find.byTooltip('مهمة جديدة'));
    await settle(tester, 2);
    final title = 'مهمة جهاز ${DateTime.now().millisecondsSinceEpoch % 100000}';
    await tester.enterText(find.byType(TextField).first, title);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.widgetWithText(PrimaryButton, 'إضافة').last);
    // The row in the list (not the closing form's field): its complete button.
    await waitFor(tester, find.byTooltip('إكمال المهمة'));
    final task = (await repos.calendar.tasks('upcoming')).tasks.firstWhere((t) => t.title == title);
    try {
      await tester.tap(find.byTooltip('إكمال المهمة').first);
      await settle(tester, 3);
      expect((await repos.calendar.task(task.id)).status, 'completed', reason: 'the server recorded it');
    } finally {
      await repos.calendar.deleteTask(task.id);
    }
    repos.changed();
    await settle(tester, 2);
    await back(tester);

    // Reports: monthly (the dashboard's figures), then the CSV kept and saved by Android.
    await open('التقارير');
    await waitFor(tester, find.text('إجمالي الدخل'));
    final report = await repos.reports.monthly(DateTime.now().year, DateTime.now().month);
    final dash = await repos.dashboard.fetchOverview(year: DateTime.now().year, month: DateTime.now().month);
    expect(report.income, dash.monthlyIncome);
    expect(report.expenses, dash.monthlyExpenses);
    await tester.tap(find.text('تصدير CSV / Excel'));
    await waitFor(tester, find.text('الملف جاهز'));
    final file = await repos.reports.monthlyCsv(DateTime.now().year, DateTime.now().month);
    final name = await FileActions.instance.stash(file);
    final where = await FileActions.instance.saveToDownloads(name, file.mimeType);
    expect(where, contains(name));
    // ignore: avoid_print
    print('SAVED: $where');
    await back(tester);
    await tester.tap(find.text('سنوي'));
    await settle(tester, 3);
    await waitFor(tester, find.text('الدخل مقابل المصروفات والصافي'));
    await tester.tap(find.text('مالي دقيق'));
    await settle(tester, 4);
    await waitFor(tester, find.text('تقرير الاستهلاك'));
  });
}
